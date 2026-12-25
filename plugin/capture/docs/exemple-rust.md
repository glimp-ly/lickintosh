# Exemple : un rectangle qui montre en direct ce qu'il y a derrière lui, en Rust

Voici l'exemple d'un programme en Rust qui fait la même chose que l'exemple en C (`exemple.md`) : un
rectangle layer-shell dont la position est connue, qui montre en négatif, en direct, ce qui se trouve derrière
lui. Il utilise les crates `wayland-client` (implémentation Rust pure : aucune bibliothèque Wayland à
installer), `wayland-scanner` pour générer le code du protocole du plugin, et `wayland-protocols-wlr` pour le
layer-shell.

## Étape 0 : prérequis

- Le plugin est compilé et chargé (voir `CONFIGURATION.md`) : `hyprctl plugin list` doit le montrer.
- Rust et Cargo (`rustup` ou le paquet de ta distribution).
- Le nom de ton moniteur : `hyprctl monitors` (la ligne `Monitor eDP-1 …`).

## Étape 1 : créer le projet

```fish
mkdir -p ~/exemple-rust/src
cd ~/exemple-rust
cp ~/lickintosh/plugin/capture/protocol/lickintosh-capture-v1.xml .
```

Le fichier XML décrit le protocole du plugin : `wayland-scanner` le lit à la compilation et génère le code Rust
correspondant. Adapte `~/lickintosh` si ton dépôt est ailleurs.

## Étape 2 : créer `Cargo.toml`

Crée le fichier `Cargo.toml` et colle ceci :

```toml
[package]
name = "capture"
version = "0.1.0"
edition = "2021"

[dependencies]
bitflags = "2"
libc = "0.2"
memmap2 = "0.9"
wayland-backend = "0.3"
wayland-client = "0.31"
wayland-protocols-wlr = { version = "0.3", features = ["client"] }
wayland-scanner = "0.31"
```

## Étape 3 : créer `src/main.rs`

Crée le fichier `src/main.rs` et colle ceci. Le même fichier est dans le dépôt :
`plugin/capture/docs/exemples/rust/src/main.rs`.

```rust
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
    unsafe {
        libc::ioctl(fd, DMA_BUF_IOCTL_SYNC, &flags as *const u64);
    }
}

impl State {
    fn show(&mut self, index: usize) {
        if !self.configured {
            return;
        }
        let Some(buffer) = self.scene_buffers[index].as_ref() else {
            return;
        };

        let len = buffer.offset as usize + buffer.stride as usize * buffer.height as usize;
        let Ok(map) = (unsafe { MmapOptions::new().len(len).map(&File::from_raw_fd(libc::dup(buffer.fd.as_raw_fd()))) }) else {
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
                    let at = buffer.offset as usize + sy as usize * buffer.stride as usize + sx as usize * 4;
                    let source = u32::from_le_bytes(map[at..at + 4].try_into().unwrap());
                    value = source ^ 0x00ff_ffff;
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

    let size = (width * height * 4) as usize;
    let memory = unsafe {
        let fd = libc::memfd_create(c"window".as_ptr(), 0);
        libc::ftruncate(fd, size as libc::off_t);
        File::from_raw_fd(fd)
    };
    let window_pixels = unsafe { MmapOptions::new().len(size).map_mut(&memory).expect("mmap") };
    let pool = shm.create_pool(memory.as_fd(), size as i32, &qh, ());
    let window_buffer = pool.create_buffer(0, width, height, width * 4, wl_shm::Format::Xrgb8888, &qh, ());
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
```

## Étape 4 : ce que fait chaque partie

- Le module `blur` génère, à partir du XML, les types du protocole : `LickintoshCaptureManagerV1`,
  `LickintoshCaptureSceneV1` et leurs événements.
- `State` regroupe l'état : position et taille du rectangle, buffer de sa surface, buffers reçus du plugin.
- `State::show` lit un buffer du plugin : il le mappe en mémoire, entoure la lecture de `DMA_BUF_IOCTL_SYNC`
  (pour attendre la fin de l'écriture du GPU), copie la zone du rectangle en inversant les couleurs
  (`^ 0x00ff_ffff`) et valide la surface si l'image a changé.
- L'implémentation de `Dispatch` pour `LickintoshCaptureSceneV1` traite les quatre événements : `Buffer`
  mémorise un buffer, `Frame` l'affiche puis appelle `release`, `Reset` oublie les buffers, `Failed` quitte.
- L'implémentation pour `ZwlrLayerSurfaceV1` confirme la configuration de la surface et quitte si elle est
  fermée.
- `main` lie les objets Wayland, crée la surface layer-shell ancrée en haut à gauche avec les marges `x` et
  `y`, puis appelle `get_scene` au niveau `Top` et traite les événements.

## Étape 5 : compiler

```fish
cargo build --release
```

## Étape 6 : lancer

Le plugin n'accepte par défaut que les processus nommés `quickshell` : on copie le binaire sous ce nom.

```fish
cp target/release/capture /tmp/quickshell
/tmp/quickshell eDP-1 200 100 400 300
```

Arguments : moniteur, position x et y du coin haut gauche, largeur et hauteur, en pixels. Un rectangle de
400×300 apparaît en (200, 100) et montre le négatif de ce qu'il y a derrière. Ouvre ou déplace une fenêtre
dessous : l'image se met à jour. Ctrl+C pour quitter.

## Pour aller plus loin

- Changer d'effet : remplace `^ 0x00ff_ffff` dans `State::show`.
- Changer de niveau : le deuxième argument de `get_scene` est `Level::Bottom`, `Level::Top` ou `Level::Overlay`.
- Autoriser un autre nom de programme : `CONFIGURATION.md`.
