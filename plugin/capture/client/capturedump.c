// capturedump : client de test du protocole lickintosh_capture_v1.
// Reçoit N images d'un moniteur/niveau, importe le dmabuf via EGL, lit les pixels,
// affiche des statistiques et écrit des PNG.
//
// Codes de sortie : 0 ok | 1 erreur d'usage/connexion | 2 refusé par le compositeur (non autorisé)
//                   3 flux terminé (failed) | 4 image noire/vide | 5 délai dépassé
#define _GNU_SOURCE
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <GLES2/gl2ext.h>
#include <drm_fourcc.h>
#include <errno.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>

#include "lickintosh-capture-v1-client.h"

#ifndef DRM_FORMAT_MOD_INVALID
#define DRM_FORMAT_MOD_INVALID 0x00ffffffffffffffULL
#endif

struct buf {
    int         fd;
    uint32_t    w, h, stride, offset, format, mod_hi, mod_lo, flags;
    int         valid;
    EGLImageKHR img;
    GLuint      tex, fbo;
};

static struct wl_display*               g_dpy;
static struct lickintosh_capture_manager_v1* g_mgr;
static struct lickintosh_capture_scene_v1*   g_scene;
#define MAX_BUFS 4
static struct buf                       g_bufs[MAX_BUFS];
static int                              g_failed = -1;
static int                              g_got = 0, g_want = 1;
static const char*                      g_prefix = NULL;
static int                              g_exit = 0;
static uint32_t                         g_nonblack_frames = 0;

static EGLDisplay                       g_egl;
static PFNEGLCREATEIMAGEKHRPROC         p_createImage;
static PFNEGLDESTROYIMAGEKHRPROC        p_destroyImage;
static PFNGLEGLIMAGETARGETTEXTURE2DOESPROC p_imageTarget;

// ------------------------------------------------------------------ PNG minimal (sans zlib)
static uint32_t crc_table[256];
static void     crc_init(void) {
    for (uint32_t n = 0; n < 256; n++) {
        uint32_t c = n;
        for (int k = 0; k < 8; k++)
            c = c & 1 ? 0xedb88320u ^ (c >> 1) : c >> 1;
        crc_table[n] = c;
    }
}
static uint32_t crc_update(uint32_t crc, const uint8_t* b, size_t n) {
    crc = ~crc;
    for (size_t i = 0; i < n; i++)
        crc = crc_table[(crc ^ b[i]) & 0xff] ^ (crc >> 8);
    return ~crc;
}
static void be32(uint8_t* p, uint32_t v) {
    p[0] = v >> 24; p[1] = v >> 16; p[2] = v >> 8; p[3] = v;
}
static void chunk(FILE* f, const char* type, const uint8_t* data, uint32_t len) {
    uint8_t h[8];
    be32(h, len);
    memcpy(h + 4, type, 4);
    fwrite(h, 1, 8, f);
    uint32_t crc = crc_update(0, (const uint8_t*)type, 4);
    if (len) {
        fwrite(data, 1, len, f);
        crc = crc_update(crc, data, len);
    }
    uint8_t c[4];
    be32(c, crc);
    fwrite(c, 1, 4, f);
}
// rgba : w*h*4, lignes dans l'ordre d'affichage (haut en premier)
static int write_png(const char* path, const uint8_t* rgba, uint32_t w, uint32_t h) {
    size_t rowlen = 0, raw = 0, overhead = 0, total_z = 0;
    if (w == 0 || h == 0 || __builtin_mul_overflow((size_t)w, (size_t)4, &rowlen) || __builtin_add_overflow(rowlen, (size_t)1, &rowlen) ||
        __builtin_mul_overflow(rowlen, (size_t)h, &raw))
        return -1;
    overhead = (raw / 65535 + 2) * 5 + 16;
    if (__builtin_add_overflow(raw, overhead, &total_z))
        return -1;

    uint8_t* z = malloc(total_z);
    if (!z)
        return -1;
    // flux deflate en blocs « stored » de 65535 octets
    uint8_t* all = malloc(raw);
    if (!all) {
        free(z);
        return -1;
    }

    FILE* f = fopen(path, "wb");
    if (!f) {
        free(z);
        free(all);
        return -1;
    }
    static const uint8_t sig[8] = {0x89, 'P', 'N', 'G', 0x0d, 0x0a, 0x1a, 0x0a};
    fwrite(sig, 1, 8, f);
    uint8_t ihdr[13];
    be32(ihdr, w); be32(ihdr + 4, h);
    ihdr[8] = 8; ihdr[9] = 6; ihdr[10] = ihdr[11] = ihdr[12] = 0;
    chunk(f, "IHDR", ihdr, 13);

    size_t   zp     = 0;
    z[zp++] = 0x78; z[zp++] = 0x01;
    uint32_t a = 1, b = 0;
    size_t   done = 0;
    for (uint32_t y = 0; y < h; y++) {
        all[y * rowlen] = 0;
        memcpy(all + y * rowlen + 1, rgba + (size_t)y * w * 4, (size_t)w * 4);
    }
    while (done < raw) {
        size_t n = raw - done > 65535 ? 65535 : raw - done;
        z[zp++] = (done + n == raw) ? 1 : 0;
        z[zp++] = n & 0xff; z[zp++] = n >> 8;
        z[zp++] = ~n & 0xff; z[zp++] = (~n >> 8) & 0xff;
        memcpy(z + zp, all + done, n);
        zp += n;
        done += n;
    }
    for (size_t i = 0; i < raw; i++) {
        a = (a + all[i]) % 65521;
        b = (b + a) % 65521;
    }
    uint32_t ad = (b << 16) | a;
    be32(z + zp, ad);
    zp += 4;
    chunk(f, "IDAT", z, (uint32_t)zp);
    chunk(f, "IEND", NULL, 0);
    fclose(f);
    free(z); free(all);
    return 0;
}

// ------------------------------------------------------------------ import dmabuf
static void buf_release_gl(struct buf* b) {
    if (b->fbo) glDeleteFramebuffers(1, &b->fbo);
    if (b->tex) glDeleteTextures(1, &b->tex);
    if (b->img) p_destroyImage(g_egl, b->img);
    if (b->fd >= 0) close(b->fd);
    memset(b, 0, sizeof(*b));
    b->fd = -1;
}

static int buf_import(struct buf* b) {
    EGLint attrs[32];
    int    n = 0;
    attrs[n++] = EGL_WIDTH;  attrs[n++] = (EGLint)b->w;
    attrs[n++] = EGL_HEIGHT; attrs[n++] = (EGLint)b->h;
    attrs[n++] = EGL_LINUX_DRM_FOURCC_EXT; attrs[n++] = (EGLint)b->format;
    attrs[n++] = EGL_DMA_BUF_PLANE0_FD_EXT;     attrs[n++] = b->fd;
    attrs[n++] = EGL_DMA_BUF_PLANE0_OFFSET_EXT; attrs[n++] = (EGLint)b->offset;
    attrs[n++] = EGL_DMA_BUF_PLANE0_PITCH_EXT;  attrs[n++] = (EGLint)b->stride;
    uint64_t mod = ((uint64_t)b->mod_hi << 32) | b->mod_lo;
    if (mod != DRM_FORMAT_MOD_INVALID) {
        attrs[n++] = EGL_DMA_BUF_PLANE0_MODIFIER_LO_EXT; attrs[n++] = (EGLint)b->mod_lo;
        attrs[n++] = EGL_DMA_BUF_PLANE0_MODIFIER_HI_EXT; attrs[n++] = (EGLint)b->mod_hi;
    }
    attrs[n++] = EGL_NONE;
    b->img = p_createImage(g_egl, EGL_NO_CONTEXT, EGL_LINUX_DMA_BUF_EXT, NULL, attrs);
    if (b->img == EGL_NO_IMAGE_KHR) {
        fprintf(stderr, "import dmabuf impossible (EGL 0x%x)\n", eglGetError());
        return -1;
    }
    glGenTextures(1, &b->tex);
    glBindTexture(GL_TEXTURE_2D, b->tex);
    p_imageTarget(GL_TEXTURE_2D, (GLeglImageOES)b->img);
    glGenFramebuffers(1, &b->fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, b->fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, b->tex, 0);
    if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) {
        fprintf(stderr, "framebuffer d'import incomplet\n");
        return -1;
    }
    b->valid = 1;
    return 0;
}

// ------------------------------------------------------------------ événements
static void on_reset(void* d, struct lickintosh_capture_scene_v1* s) {
    for (int i = 0; i < MAX_BUFS; i++)
        buf_release_gl(&g_bufs[i]);
    fprintf(stderr, "reset : buffers invalidés\n");
}

static void on_buffer(void* d, struct lickintosh_capture_scene_v1* s, uint32_t index, int32_t fd, uint32_t w, uint32_t h, uint32_t stride, uint32_t offset,
                      uint32_t format, uint32_t mod_hi, uint32_t mod_lo, uint32_t flags) {
    if (index >= MAX_BUFS) { close(fd); return; }
    buf_release_gl(&g_bufs[index]);
    struct buf* b = &g_bufs[index];
    b->fd = fd; b->w = w; b->h = h; b->stride = stride; b->offset = offset;
    b->format = format; b->mod_hi = mod_hi; b->mod_lo = mod_lo; b->flags = flags;
    printf("buffer idx=%u %ux%u stride=%u fmt=%.4s mod=0x%08x%08x flags=%u\n", index, w, h, stride, (const char*)&format, mod_hi, mod_lo, flags);
    if (buf_import(b) < 0)
        g_exit = 1;
}

static void on_frame(void* d, struct lickintosh_capture_scene_v1* s, uint32_t index, uint32_t serial, uint32_t sec_hi, uint32_t sec_lo, uint32_t nsec) {
    if (index >= MAX_BUFS || !g_bufs[index].valid) {
        fprintf(stderr, "frame pour un buffer inconnu (%u)\n", index);
        g_exit = 1;
        return;
    }
    struct buf* b = &g_bufs[index];
    size_t n = 0;
    if (b->w == 0 || b->h == 0 || __builtin_mul_overflow((size_t)b->w, (size_t)4, &n) || __builtin_mul_overflow(n, (size_t)b->h, &n)) {
        fprintf(stderr, "dimensions de buffer invalides (%ux%u)\n", b->w, b->h);
        g_exit = 1;
        lickintosh_capture_scene_v1_release(s, index);
        return;
    }
    uint8_t* px = malloc(n);
    if (!px) {
        fprintf(stderr, "allocation mémoire impossible (%zu octets)\n", n);
        g_exit = 1;
        lickintosh_capture_scene_v1_release(s, index);
        return;
    }
    glBindFramebuffer(GL_FRAMEBUFFER, b->fbo);
    glPixelStorei(GL_PACK_ALIGNMENT, 1);
    glReadPixels(0, 0, b->w, b->h, GL_RGBA, GL_UNSIGNED_BYTE, px);

    uint64_t nonzero = 0, sum[3] = {0, 0, 0}, hash = 1469598103934665603ULL;
    for (size_t i = 0; i < n; i += 4) {
        if (px[i] | px[i + 1] | px[i + 2])
            nonzero++;
        sum[0] += px[i]; sum[1] += px[i + 1]; sum[2] += px[i + 2];
        hash = (hash ^ px[i]) * 1099511628211ULL;
        hash = (hash ^ px[i + 1]) * 1099511628211ULL;
        hash = (hash ^ px[i + 2]) * 1099511628211ULL;
    }
    double   pix = (double)b->w * b->h;
    uint64_t sec = ((uint64_t)sec_hi << 32) | sec_lo;
    printf("frame idx=%u serial=%u t=%llu.%09u nonblack=%.4f avg=(%.1f,%.1f,%.1f) hash=%016llx\n", index, serial, (unsigned long long)sec, nsec, nonzero / pix,
           sum[0] / pix, sum[1] / pix, sum[2] / pix, (unsigned long long)hash);
    if (nonzero / pix > 0.001)
        g_nonblack_frames++;

    if (g_prefix) {
        // la lecture donne l'ordre mémoire ; si y_inverted, retourner pour un PNG à l'endroit
        if (b->flags & LICKINTOSH_CAPTURE_SCENE_V1_FLAGS_Y_INVERTED) {
            size_t   rl = (size_t)b->w * 4;
            uint8_t* tmp = malloc(rl);
            if (!tmp) {
                fprintf(stderr, "allocation mémoire impossible (%zu octets)\n", rl);
                free(px);
                g_exit = 1;
                lickintosh_capture_scene_v1_release(s, index);
                return;
            }
            for (uint32_t y = 0; y < b->h / 2; y++) {
                memcpy(tmp, px + y * rl, rl);
                memcpy(px + y * rl, px + (size_t)(b->h - 1 - y) * rl, rl);
                memcpy(px + (size_t)(b->h - 1 - y) * rl, tmp, rl);
            }
            free(tmp);
        }
        char path[512];
        int  pn = snprintf(path, sizeof(path), "%s-%03d.ppm", g_prefix, g_got);
        if (pn < 0 || (size_t)pn >= sizeof(path)) {
            fprintf(stderr, "chemin trop long : %s\n", g_prefix);
        } else {
            FILE* pf = fopen(path, "wb");
            if (pf) {
                fprintf(pf, "P6\n%u %u\n255\n", b->w, b->h);
                for (size_t i = 0; i < n; i += 4)
                    fwrite(px + i, 1, 3, pf);
                fclose(pf);
                printf("ppm %s\n", path);
            }
        }
        pn = snprintf(path, sizeof(path), "%s-%03d.png", g_prefix, g_got);
        if (pn < 0 || (size_t)pn >= sizeof(path)) {
            fprintf(stderr, "chemin trop long : %s\n", g_prefix);
        } else if (write_png(path, px, b->w, b->h) == 0)
            printf("png %s\n", path);
        else
            fprintf(stderr, "écriture PNG impossible : %s\n", path);
    }
    free(px);
    lickintosh_capture_scene_v1_release(s, index);
    g_got++;
}

static void on_failed(void* d, struct lickintosh_capture_scene_v1* s, uint32_t reason) {
    fprintf(stderr, "flux terminé par le compositeur, raison=%u\n", reason);
    g_failed = (int)reason;
}

static const struct lickintosh_capture_scene_v1_listener SCENE_L = {on_reset, on_buffer, on_frame, on_failed};

static void on_global(void* d, struct wl_registry* r, uint32_t name, const char* iface, uint32_t ver) {
    if (!strcmp(iface, lickintosh_capture_manager_v1_interface.name))
        g_mgr = wl_registry_bind(r, name, &lickintosh_capture_manager_v1_interface, 1);
}
static void on_global_remove(void* d, struct wl_registry* r, uint32_t name) {}
static const struct wl_registry_listener REG_L = {on_global, on_global_remove};

static int init_egl(void) {
    p_createImage  = (PFNEGLCREATEIMAGEKHRPROC)eglGetProcAddress("eglCreateImageKHR");
    p_destroyImage = (PFNEGLDESTROYIMAGEKHRPROC)eglGetProcAddress("eglDestroyImageKHR");
    p_imageTarget  = (PFNGLEGLIMAGETARGETTEXTURE2DOESPROC)eglGetProcAddress("glEGLImageTargetTexture2DOES");
    PFNEGLGETPLATFORMDISPLAYEXTPROC getpd = (PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress("eglGetPlatformDisplayEXT");
    g_egl = getpd ? getpd(EGL_PLATFORM_WAYLAND_KHR, g_dpy, NULL) : eglGetDisplay((EGLNativeDisplayType)g_dpy);
    if (g_egl == EGL_NO_DISPLAY || !eglInitialize(g_egl, NULL, NULL)) {
        fprintf(stderr, "EGL indisponible\n");
        return -1;
    }
    eglBindAPI(EGL_OPENGL_ES_API);
    const EGLint cfgattr[] = {EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT, EGL_SURFACE_TYPE, 0, EGL_NONE};
    EGLConfig    cfg;
    EGLint       nc = 0;
    if (!eglChooseConfig(g_egl, cfgattr, &cfg, 1, &nc) || nc < 1) {
        // certains pilotes exigent un type de surface
        const EGLint cfg2[] = {EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT, EGL_NONE};
        if (!eglChooseConfig(g_egl, cfg2, &cfg, 1, &nc) || nc < 1) { fprintf(stderr, "pas de config EGL\n"); return -1; }
    }
    const EGLint ctxattr[] = {EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE};
    EGLContext   ctx       = eglCreateContext(g_egl, cfg, EGL_NO_CONTEXT, ctxattr);
    if (ctx == EGL_NO_CONTEXT || !eglMakeCurrent(g_egl, EGL_NO_SURFACE, EGL_NO_SURFACE, ctx)) {
        fprintf(stderr, "contexte EGL sans surface impossible (0x%x)\n", eglGetError());
        return -1;
    }
    if (!p_createImage || !p_destroyImage || !p_imageTarget) { fprintf(stderr, "extensions EGL/GL manquantes\n"); return -1; }
    return 0;
}

static int parse_int(const char* s, int* out) {
    char* end = NULL;
    errno     = 0;
    long v    = strtol(s, &end, 10);
    if (errno || end == s || *end != '\0' || v < 0 || v > INT32_MAX)
        return -1;
    *out = (int)v;
    return 0;
}

static void usage(void) {
    fprintf(stderr, "usage : capturedump --output NOM [--level bottom|top|overlay] [--frames N] [--out PREFIXE] [--timeout-ms MS]\n");
}

int main(int argc, char** argv) {
    const char* output = NULL;
    uint32_t    level  = LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_TOP;
    int         timeout_ms = 5000;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--output") && i + 1 < argc) output = argv[++i];
        else if (!strcmp(argv[i], "--level") && i + 1 < argc) {
            const char* l = argv[++i];
            if (!strcmp(l, "bottom")) level = LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_BOTTOM;
            else if (!strcmp(l, "top")) level = LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_TOP;
            else if (!strcmp(l, "overlay")) level = LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_OVERLAY;
            else { usage(); return 1; }
        } else if (!strcmp(argv[i], "--frames") && i + 1 < argc) {
            if (parse_int(argv[++i], &g_want) < 0) { usage(); return 1; }
        } else if (!strcmp(argv[i], "--out") && i + 1 < argc) g_prefix = argv[++i];
        else if (!strcmp(argv[i], "--timeout-ms") && i + 1 < argc) {
            if (parse_int(argv[++i], &timeout_ms) < 0) { usage(); return 1; }
        } else { usage(); return 1; }
    }
    if (!output || g_want < 1) { usage(); return 1; }
    crc_init();
    for (int i = 0; i < MAX_BUFS; i++)
        g_bufs[i].fd = -1;

    g_dpy = wl_display_connect(NULL);
    if (!g_dpy) { fprintf(stderr, "connexion Wayland impossible\n"); return 1; }
    struct wl_registry* reg = wl_display_get_registry(g_dpy);
    wl_registry_add_listener(reg, &REG_L, NULL);
    wl_display_roundtrip(g_dpy);
    if (!g_mgr) { fprintf(stderr, "protocole lickintosh_capture_manager_v1 absent (plugin non chargé ?)\n"); return 1; }
    if (init_egl() < 0) return 1;

    g_scene = lickintosh_capture_manager_v1_get_scene(g_mgr, output, level);
    lickintosh_capture_scene_v1_add_listener(g_scene, &SCENE_L, NULL);
    wl_display_flush(g_dpy);

    struct timespec t0;
    clock_gettime(CLOCK_MONOTONIC, &t0);
    while (g_got < g_want && g_failed < 0 && !g_exit) {
        while (wl_display_prepare_read(g_dpy) != 0)
            wl_display_dispatch_pending(g_dpy);
        wl_display_flush(g_dpy);
        struct pollfd pfd = {.fd = wl_display_get_fd(g_dpy), .events = POLLIN};
        int           pr  = poll(&pfd, 1, 200);
        if (pr > 0) wl_display_read_events(g_dpy); else wl_display_cancel_read(g_dpy);
        if (wl_display_dispatch_pending(g_dpy) < 0) break;
        if (wl_display_get_error(g_dpy)) break;
        struct timespec t1;
        clock_gettime(CLOCK_MONOTONIC, &t1);
        long ms = (t1.tv_sec - t0.tv_sec) * 1000 + (t1.tv_nsec - t0.tv_nsec) / 1000000;
        if (ms > timeout_ms) { fprintf(stderr, "délai dépassé après %d image(s)\n", g_got); return 5; }
    }

    int err = wl_display_get_error(g_dpy);
    if (err) {
        const struct wl_interface* iface = NULL;
        uint32_t                   id    = 0;
        uint32_t                   code  = wl_display_get_protocol_error(g_dpy, &iface, &id);
        fprintf(stderr, "erreur de protocole : interface=%s code=%u errno=%d\n", iface ? iface->name : "?", code, err);
        if (iface && !strcmp(iface->name, "lickintosh_capture_manager_v1") && code == LICKINTOSH_CAPTURE_MANAGER_V1_ERROR_UNAUTHORIZED) {
            printf("DENIED unauthorized\n");
            return 2;
        }
        return 1;
    }
    if (g_failed >= 0) return 3;
    if (g_exit) return 1;

    printf("done frames=%d nonblack_frames=%u\n", g_got, g_nonblack_frames);
    lickintosh_capture_scene_v1_destroy(g_scene);
    wl_display_roundtrip(g_dpy);
    return g_nonblack_frames == (uint32_t)g_got ? 0 : 4;
}
