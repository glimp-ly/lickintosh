#define _GNU_SOURCE
#include <errno.h>
#include <limits.h>
#include <linux/dma-buf.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>

#include "lickintosh-capture-v1-client.h"
#include "wlr-layer-shell-unstable-v1-client.h"

struct buf {
    int      fd;
    uint32_t width, height, stride, offset;
};

static struct wl_compositor*              compositor;
static struct wl_shm*                     shm;
static struct zwlr_layer_shell_v1*        layer_shell;
static struct lickintosh_capture_manager_v1* manager;
static struct lickintosh_capture_scene_v1*   scene;
static struct wl_surface*                 surface;
static struct wl_buffer*                  window_buffer;
static uint32_t*                          window_pixels;
static int32_t                            win_x, win_y, win_w, win_h;
static struct buf                         bufs[4];
static int                                configured;
static int                                committed;
static int                                running = 1;

static int dma_buf_sync(int fd, uint64_t flags) {
    struct dma_buf_sync sync = {.flags = flags};
    int                 r;
    do {
        r = ioctl(fd, DMA_BUF_IOCTL_SYNC, &sync);
    } while (r < 0 && (errno == EINTR || errno == EAGAIN));
    return r;
}

static int make_window_buffer(void) {
    if (win_w <= 0 || win_h <= 0 || (size_t)win_w > SIZE_MAX / 4 || (size_t)win_h > SIZE_MAX / ((size_t)win_w * 4))
        return -1;
    size_t size = (size_t)win_w * win_h * 4;
    if (size > INT32_MAX)
        return -1;
    int fd = memfd_create("window", 0);
    if (fd < 0)
        return -1;
    if (ftruncate(fd, (off_t)size) < 0) {
        close(fd);
        return -1;
    }
    window_pixels = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (window_pixels == MAP_FAILED) {
        window_pixels = NULL;
        close(fd);
        return -1;
    }
    memset(window_pixels, 0, size);
    struct wl_shm_pool* pool = wl_shm_create_pool(shm, fd, (int32_t)size);
    if (!pool) {
        munmap(window_pixels, size);
        window_pixels = NULL;
        close(fd);
        return -1;
    }
    window_buffer = wl_shm_pool_create_buffer(pool, 0, win_w, win_h, win_w * 4, WL_SHM_FORMAT_XRGB8888);
    wl_shm_pool_destroy(pool);
    close(fd);
    return window_buffer ? 0 : -1;
}

static void show(const struct buf* b) {
    if (!configured || b->fd < 0 || b->width == 0 || b->height == 0)
        return;
    if ((uint64_t)b->stride < (uint64_t)b->width * 4)
        return;
    if ((size_t)b->height > SIZE_MAX / b->stride)
        return;
    size_t span = (size_t)b->stride * b->height;
    if ((size_t)b->offset > SIZE_MAX - span)
        return;
    size_t len = (size_t)b->offset + span;
    void*  map = mmap(NULL, len, PROT_READ, MAP_SHARED, b->fd, 0);
    if (map == MAP_FAILED)
        return;

    dma_buf_sync(b->fd, DMA_BUF_SYNC_START | DMA_BUF_SYNC_READ);

    int changed = 0;
    for (int32_t y = 0; y < win_h; y++) {
        for (int32_t x = 0; x < win_w; x++) {
            int32_t  sx = win_x + x, sy = win_y + y;
            uint32_t value = 0;
            if (sx >= 0 && sy >= 0 && (uint32_t)sx < b->width && (uint32_t)sy < b->height) {
                const uint32_t* row = (const uint32_t*)((const uint8_t*)map + b->offset + (size_t)sy * b->stride);
                value               = row[sx] ^ 0x00ffffff;
            }
            uint32_t* dst = &window_pixels[(size_t)y * win_w + x];
            if (*dst != value) {
                *dst    = value;
                changed = 1;
            }
        }
    }

    dma_buf_sync(b->fd, DMA_BUF_SYNC_END | DMA_BUF_SYNC_READ);
    munmap(map, len);

    if (changed || !committed) {
        committed = 1;
        wl_surface_attach(surface, window_buffer, 0, 0);
        wl_surface_damage_buffer(surface, 0, 0, win_w, win_h);
        wl_surface_commit(surface);
    }
}

static void on_reset(void* d, struct lickintosh_capture_scene_v1* s) {
    for (int i = 0; i < 4; i++) {
        if (bufs[i].fd >= 0)
            close(bufs[i].fd);
        bufs[i].fd = -1;
    }
}

static void on_buffer(void* d, struct lickintosh_capture_scene_v1* s, uint32_t index, int32_t fd, uint32_t width,
                      uint32_t height, uint32_t stride, uint32_t offset, uint32_t format, uint32_t mod_hi,
                      uint32_t mod_lo, uint32_t flags) {
    if (index >= 4) {
        if (fd >= 0)
            close(fd);
        return;
    }
    if (bufs[index].fd >= 0)
        close(bufs[index].fd);
    bufs[index] = (struct buf){fd, width, height, stride, offset};
}

static void on_frame(void* d, struct lickintosh_capture_scene_v1* s, uint32_t index, uint32_t serial,
                     uint32_t sec_hi, uint32_t sec_lo, uint32_t nsec) {
    if (index >= 4)
        return;
    show(&bufs[index]);
    lickintosh_capture_scene_v1_release(s, index);
}

static void on_failed(void* d, struct lickintosh_capture_scene_v1* s, uint32_t reason) {
    fprintf(stderr, "scene failed: %u\n", reason);
    running = 0;
}

static const struct lickintosh_capture_scene_v1_listener scene_listener = {on_reset, on_buffer, on_frame, on_failed};

static void on_layer_configure(void* d, struct zwlr_layer_surface_v1* ls, uint32_t serial, uint32_t w, uint32_t h) {
    zwlr_layer_surface_v1_ack_configure(ls, serial);
    configured = 1;
}

static void on_layer_closed(void* d, struct zwlr_layer_surface_v1* ls) {
    running = 0;
}

static const struct zwlr_layer_surface_v1_listener layer_listener = {on_layer_configure, on_layer_closed};

static void on_global(void* d, struct wl_registry* r, uint32_t name, const char* iface, uint32_t version) {
    if (!strcmp(iface, wl_compositor_interface.name))
        compositor = wl_registry_bind(r, name, &wl_compositor_interface, 4);
    else if (!strcmp(iface, wl_shm_interface.name))
        shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
    else if (!strcmp(iface, zwlr_layer_shell_v1_interface.name))
        layer_shell = wl_registry_bind(r, name, &zwlr_layer_shell_v1_interface, 1);
    else if (!strcmp(iface, lickintosh_capture_manager_v1_interface.name))
        manager = wl_registry_bind(r, name, &lickintosh_capture_manager_v1_interface, 1);
}

static void on_global_remove(void* d, struct wl_registry* r, uint32_t name) {}

static const struct wl_registry_listener registry_listener = {on_global, on_global_remove};

int main(int argc, char** argv) {
    if (argc != 6) {
        fprintf(stderr, "usage: %s <output> <x> <y> <width> <height>\n", argv[0]);
        return 1;
    }
    win_x = atoi(argv[2]);
    win_y = atoi(argv[3]);
    win_w = atoi(argv[4]);
    win_h = atoi(argv[5]);
    if (win_w <= 0 || win_h <= 0) {
        fprintf(stderr, "invalid size: %dx%d\n", win_w, win_h);
        return 1;
    }
    memset(bufs, 0, sizeof(bufs));
    for (int i = 0; i < 4; i++)
        bufs[i].fd = -1;

    struct wl_display* display = wl_display_connect(NULL);
    if (!display) {
        fprintf(stderr, "no wayland display\n");
        return 1;
    }
    struct wl_registry* registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_listener, NULL);
    wl_display_roundtrip(display);
    if (!manager) {
        fprintf(stderr, "plugin not loaded\n");
        return 1;
    }
    if (!compositor || !shm || !layer_shell) {
        fprintf(stderr, "compositor lacks wl_compositor, wl_shm or zwlr_layer_shell_v1\n");
        return 1;
    }

    if (make_window_buffer() < 0) {
        fprintf(stderr, "failed to create window buffer\n");
        return 1;
    }
    surface = wl_compositor_create_surface(compositor);
    struct zwlr_layer_surface_v1* layer =
        zwlr_layer_shell_v1_get_layer_surface(layer_shell, surface, NULL, ZWLR_LAYER_SHELL_V1_LAYER_TOP, "scene");
    zwlr_layer_surface_v1_add_listener(layer, &layer_listener, NULL);
    zwlr_layer_surface_v1_set_size(layer, win_w, win_h);
    zwlr_layer_surface_v1_set_anchor(layer, ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP | ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT);
    zwlr_layer_surface_v1_set_margin(layer, win_y, 0, 0, win_x);
    zwlr_layer_surface_v1_set_exclusive_zone(layer, -1);
    wl_surface_commit(surface);
    wl_display_roundtrip(display);

    scene = lickintosh_capture_manager_v1_get_scene(manager, argv[1], LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_TOP);
    lickintosh_capture_scene_v1_add_listener(scene, &scene_listener, NULL);

    while (running && wl_display_dispatch(display) != -1)
        ;
    return 0;
}
