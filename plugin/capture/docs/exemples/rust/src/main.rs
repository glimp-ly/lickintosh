use std::env;
use std::fs::File;
use std::os::fd::{AsFd, AsRawFd, FromRawFd, OwnedFd};
use std::process::exit;

use memmap2::{MmapMut, MmapOptions};
use wayland_client::globals::{registry_queue_init, GlobalListContents};
use wayland_client::protocol::{
    wl_buffer, wl_compositor, wl_registry, wl_shm, wl_shm_pool, wl_surface,
};
use wayland_client::{delegate_noop, Connection, Dispatch, QueueHandle};
use wayland_protocols_wlr::layer_shell::v1::client::{
    zwlr_layer_shell_v1, zwlr_layer_surface_v1,
};

mod capture {
    use wayland_client;

    pub mod __interfaces {
        wayland_scanner::generate_interfaces!("lickintosh-capture-v1.xml");
    }
    use self::__interfaces::*;

    wayland_scanner::generate_client_code!("lickintosh-capture-v1.xml");
}

use capture::lickintosh_capture_manager_v1::{self, LickintoshCaptureManagerV1};
use capture::lickintosh_capture_scene_v1::{self, LickintoshCaptureSceneV1};

const DMA_BUF_IOCTL_SYNC: libc::c_ulong = 0x4008_6200;
const DMA_BUF_SYNC_READ: u64 = 1;
const DMA_BUF_SYNC_START: u64 = 0;
const DMA_BUF_SYNC_END: u64 = 4;

struct SceneBuffer {
    fd: OwnedFd,
    width: u32,
    height: u32,
    stride: u32,
    offset: u32,
}

struct State {
    x: i32,
    y: i32,
    width: i32,
    height: i32,
    surface: wl_surface::WlSurface,
    window_buffer: wl_buffer::WlBuffer,
    window_pixels: MmapMut,
    scene_buffers: [Option<SceneBuffer>; 4],
    configured: bool,
    committed: bool,
    running: bool,
}

fn dma_buf_sync(fd: i32, flags: u64) {
    loop {
        let rc = unsafe { libc::ioctl(fd, DMA_BUF_IOCTL_SYNC, &flags as *const u64) };
        if rc == 0 {
            break;
        }
        match std::io::Error::last_os_error().raw_os_error() {
            Some(libc::EINTR) | Some(libc::EAGAIN) => continue,
            _ => break,
        }
    }
}

impl State {
    fn show(&mut self, index: usize) {
        if !self.configured {
            return;
        }
        let Some(buffer) = self.scene_buffers.get(index).and_then(Option::as_ref) else {
            return;
        };
        if buffer.width == 0 || buffer.height == 0 {
            return;
        }
        let Some(min_stride) = (buffer.width as usize).checked_mul(4) else {
            return;
        };
        if (buffer.stride as usize) < min_stride {
            return;
        }
        let Some(span) = (buffer.stride as usize).checked_mul(buffer.height as usize) else {
            return;
        };
        let Some(len) = (buffer.offset as usize).checked_add(span) else {
            return;
        };

        let dup_fd = unsafe { libc::dup(buffer.fd.as_raw_fd()) };
        if dup_fd < 0 {
            return;
        }
        let file = unsafe { File::from_raw_fd(dup_fd) };
        let Ok(map) = (unsafe { MmapOptions::new().len(len).map(&file) }) else {
            return;
        };

        dma_buf_sync(buffer.fd.as_raw_fd(), DMA_BUF_SYNC_START | DMA_BUF_SYNC_READ);

        let mut changed = false;
        for row in 0..self.height {
            for column in 0..self.width {
                let sx = self.x + column;
                let sy = self.y + row;
                let mut value = 0u32;
                if sx >= 0 && sy >= 0 && (sx as u32) < buffer.width && (sy as u32) < buffer.height {
                    if let Some(at) = (sy as usize)
                        .checked_mul(buffer.stride as usize)
                        .and_then(|o| o.checked_add(buffer.offset as usize))
                        .and_then(|o| (sx as usize).checked_mul(4).and_then(|x| o.checked_add(x)))
                    {
                        if let Some(bytes) = map.get(at..at + 4) {
                            let source = u32::from_le_bytes(bytes.try_into().unwrap());
                            value = source ^ 0x00ff_ffff;
                        }
                    }
                }
                let at = (row as usize * self.width as usize + column as usize) * 4;
                let bytes = value.to_le_bytes();
                if self.window_pixels[at..at + 4] != bytes {
                    self.window_pixels[at..at + 4].copy_from_slice(&bytes);
                    changed = true;
                }
            }
        }

        dma_buf_sync(buffer.fd.as_raw_fd(), DMA_BUF_SYNC_END | DMA_BUF_SYNC_READ);

        if changed || !self.committed {
            self.committed = true;
            self.surface.attach(Some(&self.window_buffer), 0, 0);
            self.surface.damage_buffer(0, 0, self.width, self.height);
            self.surface.commit();
        }
    }
}

impl Dispatch<LickintoshCaptureSceneV1, ()> for State {
    fn event(
        state: &mut Self,
        scene: &LickintoshCaptureSceneV1,
        event: lickintosh_capture_scene_v1::Event,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        match event {
            lickintosh_capture_scene_v1::Event::Reset => {
                state.scene_buffers = Default::default();
            }
            lickintosh_capture_scene_v1::Event::Buffer { index, fd, width, height, stride, offset, .. } => {
                if (index as usize) < state.scene_buffers.len() {
                    state.scene_buffers[index as usize] = Some(SceneBuffer { fd, width, height, stride, offset });
                }
            }
            lickintosh_capture_scene_v1::Event::Frame { index, .. } => {
                state.show(index as usize);
                scene.release(index);
            }
            lickintosh_capture_scene_v1::Event::Failed { reason } => {
                eprintln!("scene failed: {:?}", reason);
                state.running = false;
            }
        }
    }
}

impl Dispatch<zwlr_layer_surface_v1::ZwlrLayerSurfaceV1, ()> for State {
    fn event(
        state: &mut Self,
        layer: &zwlr_layer_surface_v1::ZwlrLayerSurfaceV1,
        event: zwlr_layer_surface_v1::Event,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        match event {
            zwlr_layer_surface_v1::Event::Configure { serial, .. } => {
                layer.ack_configure(serial);
                state.configured = true;
            }
            zwlr_layer_surface_v1::Event::Closed => state.running = false,
            _ => {}
        }
    }
}

impl Dispatch<wl_registry::WlRegistry, GlobalListContents> for State {
    fn event(
        _: &mut Self,
        _: &wl_registry::WlRegistry,
        _: wl_registry::Event,
        _: &GlobalListContents,
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
    }
}

delegate_noop!(State: ignore wl_compositor::WlCompositor);
delegate_noop!(State: ignore wl_shm::WlShm);
delegate_noop!(State: ignore wl_shm_pool::WlShmPool);
delegate_noop!(State: ignore wl_surface::WlSurface);
delegate_noop!(State: ignore wl_buffer::WlBuffer);
delegate_noop!(State: ignore zwlr_layer_shell_v1::ZwlrLayerShellV1);
delegate_noop!(State: ignore LickintoshCaptureManagerV1);

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() != 6 {
        eprintln!("usage: {} <output> <x> <y> <width> <height>", args[0]);
        exit(1);
    }
    let output = args[1].clone();
    let x: i32 = args[2].parse().expect("x");
    let y: i32 = args[3].parse().expect("y");
    let width: i32 = args[4].parse().expect("width");
    let height: i32 = args[5].parse().expect("height");
    if width <= 0 || height <= 0 {
        eprintln!("invalid size: {}x{}", width, height);
        exit(1);
    }

    let connection = Connection::connect_to_env().expect("no wayland display");
    let (globals, mut queue) = registry_queue_init::<State>(&connection).expect("registry");
    let qh = queue.handle();

    let manager: LickintoshCaptureManagerV1 = globals.bind(&qh, 1..=1, ()).unwrap_or_else(|_| {
        eprintln!("plugin not loaded");
        exit(1);
    });
    let compositor: wl_compositor::WlCompositor = globals.bind(&qh, 4..=4, ()).expect("wl_compositor");
    let shm: wl_shm::WlShm = globals.bind(&qh, 1..=1, ()).expect("wl_shm");
    let layer_shell: zwlr_layer_shell_v1::ZwlrLayerShellV1 = globals.bind(&qh, 1..=1, ()).expect("zwlr_layer_shell_v1");

    let stride = width.checked_mul(4).expect("stride overflow");
    let size = (stride as usize).checked_mul(height as usize).expect("size overflow");
    let memory = unsafe {
        let fd = libc::memfd_create(c"window".as_ptr(), 0);
        if fd < 0 {
            eprintln!("memfd_create failed");
            exit(1);
        }
        let file = File::from_raw_fd(fd);
        if libc::ftruncate(file.as_raw_fd(), size as libc::off_t) != 0 {
            eprintln!("ftruncate failed");
            exit(1);
        }
        file
    };
    let window_pixels = unsafe { MmapOptions::new().len(size).map_mut(&memory).expect("mmap") };
    let pool = shm.create_pool(memory.as_fd(), i32::try_from(size).expect("size"), &qh, ());
    let window_buffer = pool.create_buffer(0, width, height, stride, wl_shm::Format::Xrgb8888, &qh, ());
    pool.destroy();

    let surface = compositor.create_surface(&qh, ());
    let layer = layer_shell.get_layer_surface(
        &surface,
        None,
        zwlr_layer_shell_v1::Layer::Top,
        "scene".to_string(),
        &qh,
        (),
    );
    layer.set_size(width as u32, height as u32);
    layer.set_anchor(zwlr_layer_surface_v1::Anchor::Top | zwlr_layer_surface_v1::Anchor::Left);
    layer.set_margin(y, 0, 0, x);
    layer.set_exclusive_zone(-1);
    surface.commit();

    let mut state = State {
        x,
        y,
        width,
        height,
        surface,
        window_buffer,
        window_pixels,
        scene_buffers: Default::default(),
        configured: false,
        committed: false,
        running: true,
    };
    queue.roundtrip(&mut state).expect("roundtrip");

    let _scene = manager.get_scene(output, lickintosh_capture_manager_v1::Level::Top, &qh, ());

    while state.running {
        if queue.blocking_dispatch(&mut state).is_err() {
            break;
        }
    }
}
