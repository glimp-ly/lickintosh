#define _GNU_SOURCE
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <wayland-client.h>
#include "lickintosh-window-fx-v1-client.h"

struct fx {
    char addr[32];
    int  reverse;
    struct lickintosh_window_fx_v1* obj;
    struct fx* next;
};

static struct wl_display* dpy;
static struct lickintosh_window_fx_manager_v1* mgr;
static struct fx* fxs;

static void on_finished(void* d, struct lickintosh_window_fx_v1* o) {
    struct fx* f = d;
    printf("finished\t%s\n", f->addr);
    fflush(stdout);
    if (f->reverse)
        return;
    lickintosh_window_fx_v1_destroy(o);
    for (struct fx** p = &fxs; *p; p = &(*p)->next)
        if (*p == f) {
            *p = f->next;
            break;
        }
    free(f);
}

static void on_failed(void* d, struct lickintosh_window_fx_v1* o, uint32_t reason, const char* msg) {
    struct fx* f = d;
    char* m = strdup(msg);
    for (char* c = m; *c; c++)
        if (*c == '\n' || *c == '\t')
            *c = ' ';
    printf("failed\t%s\t%u\t%s\n", f->addr, reason, m);
    fflush(stdout);
    free(m);
}

static const struct lickintosh_window_fx_v1_listener fx_l = {.finished = on_finished, .failed = on_failed};

static void on_opened(void* d, struct lickintosh_window_fx_manager_v1* m, const char* addr, const char* app, const char* out, wl_fixed_t x, wl_fixed_t y, wl_fixed_t w,
                      wl_fixed_t h) {
    printf("opened\t%s\t%s\t%s\t%g\t%g\t%g\t%g\n", addr, app, out, wl_fixed_to_double(x), wl_fixed_to_double(y), wl_fixed_to_double(w), wl_fixed_to_double(h));
    fflush(stdout);
}

static const struct lickintosh_window_fx_manager_v1_listener mgr_l = {.window_opened = on_opened};

static void reg_global(void* d, struct wl_registry* r, uint32_t name, const char* iface, uint32_t ver) {
    if (!strcmp(iface, lickintosh_window_fx_manager_v1_interface.name))
        mgr = wl_registry_bind(r, name, &lickintosh_window_fx_manager_v1_interface, 1);
}
static void reg_remove(void* d, struct wl_registry* r, uint32_t n) {}
static const struct wl_registry_listener reg_l = {reg_global, reg_remove};

static char* slurp(const char* path) {
    FILE* f = fopen(path, "r");
    if (!f)
        return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    rewind(f);
    char* b = malloc(n + 1);
    if (fread(b, 1, n, f) != (size_t)n) {
        free(b);
        fclose(f);
        return NULL;
    }
    b[n] = 0;
    fclose(f);
    return b;
}

static void drop(const char* addr) {
    for (struct fx** p = &fxs; *p;) {
        struct fx* f = *p;
        if (f->reverse && !strcmp(f->addr, addr)) {
            lickintosh_window_fx_v1_release(f->obj);
            lickintosh_window_fx_v1_destroy(f->obj);
            *p = f->next;
            free(f);
        } else
            p = &f->next;
    }
}

static void command(char* line) {
    char* tok[40];
    int   n = 0;
    for (char* s = strtok(line, "\t\n"); s && n < 40; s = strtok(NULL, "\t\n"))
        tok[n++] = s;
    if (n == 2 && !strcmp(tok[0], "release")) {
        drop(tok[1]);
        wl_display_flush(dpy);
        return;
    }
    if (n < 11 || (strcmp(tok[0], "fx") && strcmp(tok[0], "fxr")))
        return;
    int reverse = !strcmp(tok[0], "fxr");
    drop(tok[1]);
    char* vs = slurp(tok[2]);
    char* fs = slurp(tok[3]);
    if (!vs || !fs) {
        printf("failed\t%s\t2\tshader illisible\n", tok[1]);
        fflush(stdout);
        free(vs);
        free(fs);
        return;
    }
    struct fx* f = calloc(1, sizeof *f);
    snprintf(f->addr, sizeof f->addr, "%s", tok[1]);
    f->obj = lickintosh_window_fx_manager_v1_get_window_fx(mgr, tok[1]);
    f->reverse = reverse;
    f->next = fxs;
    fxs = f;
    lickintosh_window_fx_v1_add_listener(f->obj, &fx_l, f);
    lickintosh_window_fx_v1_set_program(f->obj, vs, fs, atoi(tok[4]), atoi(tok[5]));
    free(vs);
    free(fs);
    float p[16] = {0};
    int   np = 0;
    for (int i = 11; i < n && np < 16; i++)
        p[np++] = strtof(tok[i], NULL);
    struct wl_array a;
    wl_array_init(&a);
    memcpy(wl_array_add(&a, sizeof p), p, sizeof p);
    lickintosh_window_fx_v1_set_params(f->obj, &a);
    wl_array_release(&a);
    lickintosh_window_fx_v1_set_margins(f->obj, wl_fixed_from_double(atof(tok[7])), wl_fixed_from_double(atof(tok[8])), wl_fixed_from_double(atof(tok[9])),
                                        wl_fixed_from_double(atof(tok[10])));
    lickintosh_window_fx_v1_start(f->obj, atoi(tok[6]), reverse);
    wl_display_flush(dpy);
}

int main(int argc, char** argv) {
    dpy = wl_display_connect(NULL);
    if (!dpy) {
        fprintf(stderr, "lickintosh-fxd: pas de connexion Wayland\n");
        return 1;
    }
    struct wl_registry* reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &reg_l, NULL);
    wl_display_roundtrip(dpy);
    if (!mgr) {
        fprintf(stderr, "lickintosh-fxd: lickintosh_window_fx_manager_v1 absent (plugin non charge ?)\n");
        return 2;
    }
    lickintosh_window_fx_manager_v1_add_listener(mgr, &mgr_l, NULL);
    for (int i = 1; i < argc; i++)
        if (!strcmp(argv[i], "--watch"))
            lickintosh_window_fx_manager_v1_watch_windows(mgr);
    wl_display_roundtrip(dpy);
    printf("ready\n");
    fflush(stdout);

    char   buf[8192];
    size_t len = 0;
    for (;;) {
        while (wl_display_prepare_read(dpy) != 0)
            wl_display_dispatch_pending(dpy);
        wl_display_flush(dpy);
        struct pollfd pf[2] = {{wl_display_get_fd(dpy), POLLIN, 0}, {0, POLLIN, 0}};
        if (poll(pf, 2, -1) < 0) {
            wl_display_cancel_read(dpy);
            continue;
        }
        if (pf[0].revents & POLLIN)
            wl_display_read_events(dpy);
        else
            wl_display_cancel_read(dpy);
        if (wl_display_dispatch_pending(dpy) < 0)
            return 3;
        if (pf[1].revents & (POLLIN | POLLHUP)) {
            ssize_t r = read(0, buf + len, sizeof buf - len - 1);
            if (r <= 0)
                return 0;
            len += r;
            char* nl;
            buf[len] = 0;
            while ((nl = memchr(buf, '\n', len))) {
                *nl = 0;
                command(buf);
                size_t used = nl + 1 - buf;
                memmove(buf, buf + used, len - used);
                len -= used;
                buf[len] = 0;
            }
        }
    }
}
