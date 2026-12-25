# Exemple : un rectangle qui montre en direct ce qu'il y a derrière lui

Voici l'exemple d'un programme en C qui affiche un rectangle à l'écran. Le rectangle montre, en direct et en
négatif, ce qui se trouve derrière lui : fond d'écran, fenêtres, tout ce que le plugin rend sous le niveau
`top`. Déplace une fenêtre derrière le rectangle : son contenu suit.

Le rectangle est une surface layer-shell dont la position est connue (on la donne en argument). Le client
découpe cette zone dans la scène reçue du plugin, applique son effet (ici, l'inversion des couleurs) et
l'affiche. Un vrai client remplace l'inversion par un flou, une teinte ou un shader de verre.

## Comment le framebuffer arrive au client

```
client                                    plugin (dans Hyprland)
  │── bind lickintosh_capture_manager_v1 ───▶│
  │── get_scene("eDP-1", top) ───────────▶│  crée 3 buffers dmabuf
  │◀─ buffer(index, fd, taille, format…) ─│  ×3
  │◀─ frame(index, serial, horodatage) ───│  à chaque image rendue
  │   lit le buffer `index`               │
  │── release(index) ────────────────────▶│  le buffer redevient libre
```

Le framebuffer ne passe pas par le socket Wayland : le plugin envoie un descripteur de fichier (dmabuf)
dans l'événement `buffer`. Le client le mappe en mémoire, puis `frame` indique qu'un buffer contient une
nouvelle image. Ici, la zone du rectangle est copiée, inversée, dans le buffer de sa surface.

## Étape 0 : prérequis

- Le plugin est compilé et chargé (voir `CONFIGURATION.md`) : `hyprctl plugin list` doit le montrer.
- Un compilateur C, les en-têtes de Wayland et le paquet `wayland-protocols`.
- Le nom de ton moniteur : `hyprctl monitors` (la ligne `Monitor eDP-1 …`).

## Étape 1 : créer le dossier de travail

```fish
mkdir -p ~/exemple-client
cd ~/exemple-client
cp ~/lickintosh/plugin/capture/protocol/lickintosh-capture-v1.xml .
cp (pkg-config --variable=pkgdatadir wayland-protocols)/stable/xdg-shell/xdg-shell.xml .
cp ~/lickintosh/plugin/capture/docs/exemples/c/wlr-layer-shell-unstable-v1.xml .
```

Adapte les chemins `~/lickintosh` si ton dépôt est ailleurs (par exemple `~/.config/lickintosh/repo`). Le fichier `wlr-layer-shell-unstable-v1.xml` est le protocole layer-shell, fourni dans `plugin/capture/docs/exemples/c/`.

## Étape 2 : générer les liaisons des protocoles

```fish
wayland-scanner client-header lickintosh-capture-v1.xml lickintosh-capture-v1-client.h
wayland-scanner private-code lickintosh-capture-v1.xml lickintosh-capture-v1.c
wayland-scanner client-header xdg-shell.xml xdg-shell-client.h
wayland-scanner private-code xdg-shell.xml xdg-shell.c
wayland-scanner client-header wlr-layer-shell-unstable-v1.xml wlr-layer-shell-unstable-v1-client.h
wayland-scanner private-code wlr-layer-shell-unstable-v1.xml wlr-layer-shell-unstable-v1.c
```

Tu obtiens, pour chaque protocole, un en-tête avec les fonctions à appeler et le code qui le décrit.
Ne les modifie pas. `xdg-shell` est nécessaire parce que le protocole layer-shell y fait référence.

## Étape 3 : créer `main.c`, début du fichier

Crée le fichier `main.c` (avec ton éditeur : `nano main.c`) et colle ceci. Ce sont les inclusions, la
structure qui décrit un buffer reçu du plugin, et les variables globales (objets Wayland, position et
taille du rectangle).

```c
#define _GNU_SOURCE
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
```

## Étape 4 : afficher la zone du rectangle

À la suite de `main.c`, ajoute deux fonctions.

- `make_window_buffer` crée le buffer du rectangle (en mémoire partagée), à la taille demandée.
- `show` lit un buffer du plugin : elle le mappe en mémoire, entoure la lecture de `DMA_BUF_IOCTL_SYNC`
  (pour attendre la fin de l'écriture du GPU), copie la zone du rectangle en inversant les couleurs
  (`^ 0x00ffffff`) et valide la surface si l'image a changé.

```c
static void make_window_buffer(void) {
    size_t size = (size_t)win_w * win_h * 4;
    int    fd   = memfd_create("window", 0);
    ftruncate(fd, size);
    window_pixels = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    memset(window_pixels, 0, size);
    struct wl_shm_pool* pool = wl_shm_create_pool(shm, fd, size);
    window_buffer = wl_shm_pool_create_buffer(pool, 0, win_w, win_h, win_w * 4, WL_SHM_FORMAT_XRGB8888);
    wl_shm_pool_destroy(pool);
    close(fd);
}

static void show(const struct buf* b) {
    if (!configured)
        return;

    size_t len = (size_t)b->offset + (size_t)b->stride * b->height;
    void*  map = mmap(NULL, len, PROT_READ, MAP_SHARED, b->fd, 0);
    if (map == MAP_FAILED)
        return;

    struct dma_buf_sync sync = {.flags = DMA_BUF_SYNC_START | DMA_BUF_SYNC_READ};
    ioctl(b->fd, DMA_BUF_IOCTL_SYNC, &sync);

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

    sync.flags = DMA_BUF_SYNC_END | DMA_BUF_SYNC_READ;
    ioctl(b->fd, DMA_BUF_IOCTL_SYNC, &sync);
    munmap(map, len);

    if (changed || !committed) {
        committed = 1;
        wl_surface_attach(surface, window_buffer, 0, 0);
        wl_surface_damage_buffer(surface, 0, 0, win_w, win_h);
        wl_surface_commit(surface);
    }
}
```

## Étape 5 : réagir aux événements de la scène

Toujours à la suite : les quatre fonctions appelées par le plugin.

- `on_buffer` : le plugin annonce un buffer (index, descripteur, taille, stride). On le mémorise.
- `on_frame` : un buffer contient une image. On l'affiche, puis `release` rend le buffer au plugin.
- `on_reset` : les buffers vont changer (taille du moniteur) : on ferme les anciens.
- `on_failed` : le flux est terminé (moniteur retiré, plugin déchargé, erreur GPU).

```c
static void on_reset(void* d, struct lickintosh_capture_scene_v1* s) {
    for (int i = 0; i < 4; i++) {
        if (bufs[i].fd > 0)
            close(bufs[i].fd);
        bufs[i].fd = -1;
    }
}

static void on_buffer(void* d, struct lickintosh_capture_scene_v1* s, uint32_t index, int32_t fd, uint32_t width,
                      uint32_t height, uint32_t stride, uint32_t offset, uint32_t format, uint32_t mod_hi,
                      uint32_t mod_lo, uint32_t flags) {
    if (index >= 4) {
        close(fd);
        return;
    }
    bufs[index] = (struct buf){fd, width, height, stride, offset};
}

static void on_frame(void* d, struct lickintosh_capture_scene_v1* s, uint32_t index, uint32_t serial,
                     uint32_t sec_hi, uint32_t sec_lo, uint32_t nsec) {
    show(&bufs[index]);
    lickintosh_capture_scene_v1_release(s, index);
}

static void on_failed(void* d, struct lickintosh_capture_scene_v1* s, uint32_t reason) {
    fprintf(stderr, "scene failed: %u\n", reason);
    running = 0;
}

static const struct lickintosh_capture_scene_v1_listener scene_listener = {on_reset, on_buffer, on_frame, on_failed};
```

## Étape 6 : réagir aux événements de la surface

Ensuite, les deux fonctions de la surface layer-shell : confirmer sa configuration (on peut alors dessiner)
et quitter si le compositeur la ferme.

```c
static void on_layer_configure(void* d, struct zwlr_layer_surface_v1* ls, uint32_t serial, uint32_t w, uint32_t h) {
    zwlr_layer_surface_v1_ack_configure(ls, serial);
    configured = 1;
}

static void on_layer_closed(void* d, struct zwlr_layer_surface_v1* ls) {
    running = 0;
}

static const struct zwlr_layer_surface_v1_listener layer_listener = {on_layer_configure, on_layer_closed};
```

## Étape 7 : trouver les objets Wayland dans le registre

Ajoute le code qui lie `wl_compositor`, `wl_shm`, `zwlr_layer_shell_v1` et le global
`lickintosh_capture_manager_v1`. Si ce dernier est absent, le plugin n'est pas chargé.

```c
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
```

## Étape 8 : la fonction `main`

Termine le fichier avec `main` : elle lit le moniteur, la position et la taille du rectangle, se connecte,
crée la surface layer-shell ancrée en haut à gauche avec ces marges, puis appelle `get_scene` au niveau
`top` et traite les événements.

```c
int main(int argc, char** argv) {
    if (argc != 6) {
        fprintf(stderr, "usage: %s <output> <x> <y> <width> <height>\n", argv[0]);
        return 1;
    }
    win_x = atoi(argv[2]);
    win_y = atoi(argv[3]);
    win_w = atoi(argv[4]);
    win_h = atoi(argv[5]);
    memset(bufs, 0, sizeof(bufs));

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

    make_window_buffer();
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
```

## Vérification : ton `main.c` complet

À ce stade, ton fichier `main.c` doit ressembler à ceci :

```c
#define _GNU_SOURCE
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

static void make_window_buffer(void) {
    size_t size = (size_t)win_w * win_h * 4;
    int    fd   = memfd_create("window", 0);
    ftruncate(fd, size);
    window_pixels = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    memset(window_pixels, 0, size);
    struct wl_shm_pool* pool = wl_shm_create_pool(shm, fd, size);
    window_buffer = wl_shm_pool_create_buffer(pool, 0, win_w, win_h, win_w * 4, WL_SHM_FORMAT_XRGB8888);
    wl_shm_pool_destroy(pool);
    close(fd);
}

static void show(const struct buf* b) {
    if (!configured)
        return;

    size_t len = (size_t)b->offset + (size_t)b->stride * b->height;
    void*  map = mmap(NULL, len, PROT_READ, MAP_SHARED, b->fd, 0);
    if (map == MAP_FAILED)
        return;

    struct dma_buf_sync sync = {.flags = DMA_BUF_SYNC_START | DMA_BUF_SYNC_READ};
    ioctl(b->fd, DMA_BUF_IOCTL_SYNC, &sync);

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

    sync.flags = DMA_BUF_SYNC_END | DMA_BUF_SYNC_READ;
    ioctl(b->fd, DMA_BUF_IOCTL_SYNC, &sync);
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
        if (bufs[i].fd > 0)
            close(bufs[i].fd);
        bufs[i].fd = -1;
    }
}

static void on_buffer(void* d, struct lickintosh_capture_scene_v1* s, uint32_t index, int32_t fd, uint32_t width,
                      uint32_t height, uint32_t stride, uint32_t offset, uint32_t format, uint32_t mod_hi,
                      uint32_t mod_lo, uint32_t flags) {
    if (index >= 4) {
        close(fd);
        return;
    }
    bufs[index] = (struct buf){fd, width, height, stride, offset};
}

static void on_frame(void* d, struct lickintosh_capture_scene_v1* s, uint32_t index, uint32_t serial,
                     uint32_t sec_hi, uint32_t sec_lo, uint32_t nsec) {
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
    memset(bufs, 0, sizeof(bufs));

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

    make_window_buffer();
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
```

## Étape 9 : compiler

```fish
cc -o capture main.c lickintosh-capture-v1.c xdg-shell.c wlr-layer-shell-unstable-v1.c (pkg-config --cflags --libs wayland-client | string split " ")
```

## Étape 10 : lancer

Le plugin n'accepte par défaut que les processus nommés `quickshell` : on copie le binaire sous ce nom.

```fish
cp capture /tmp/quickshell
/tmp/quickshell eDP-1 200 100 400 300
```

Arguments : moniteur, position x et y du coin haut gauche, largeur et hauteur, en pixels. Un rectangle de
400×300 apparaît en (200, 100) et montre le négatif de ce qu'il y a derrière. Ouvre ou déplace une
fenêtre sous le rectangle : l'image se met à jour. Ctrl+C pour quitter.

## Pour aller plus loin

- Changer d'effet : remplace `^ 0x00ffffff` dans `show` par ton traitement (moyenne de pixels pour un flou, par exemple).
- Changer de niveau : le troisième argument de `get_scene` est `BOTTOM`, `TOP` ou `OVERLAY` (voir `PROTOCOLE.md`) ; la surface doit être sur un layer qui n'est pas capturé par ce niveau.
- Autoriser un autre nom de programme : `CONFIGURATION.md`.
- Importer le buffer en texture GPU plutôt que de le copier en mémoire : `client/capturedump.c`.
