# Écrire un client

Un client est n'importe quel processus Wayland autorisé qui utilise le protocole
`protocol/lickintosh-capture-v1.xml`. Le contrat complet est dans `PROTOCOLE.md` ; ce document donne la
marche à suivre. Des clients existent : les exemples de `docs/exemples/` (C, QML, Rust), `client/capturedump.c` (C, import EGL) et le module QML
`qml/` (voir `qml/README.md`).

## Étapes

1. **Générer les liaisons** avec `wayland-scanner` à partir du XML :
   ```fish
   wayland-scanner client-header protocol/lickintosh-capture-v1.xml lickintosh-capture-v1-client.h
   wayland-scanner private-code protocol/lickintosh-capture-v1.xml lickintosh-capture-v1-protocol.c
   ```
2. **Se connecter** (`wl_display_connect`), lire le registre, lier `lickintosh_capture_manager_v1`.
   Si le global est absent, le plugin n'est pas chargé : réessayer plus tard ou se replier sur autre chose.
3. **Demander une scène** : `get_scene(id, "DP-1", level)`. Le nom du moniteur est celui de Hyprland
   (`hyprctl monitors`). Un processus non autorisé est déconnecté avec l'erreur `unauthorized`.
4. **Recevoir les buffers** : trois événements `buffer` avec un descripteur chacun. Les conserver
   indexés. Taille, stride, offset, format DRM, modificateur (`hi`/`lo`) et drapeaux sont fournis.
5. **Importer chaque buffer** une fois, pas à chaque image. En EGL :
   ```c
   EGLint attrs[] = {
       EGL_WIDTH, width, EGL_HEIGHT, height,
       EGL_LINUX_DRM_FOURCC_EXT, format,
       EGL_DMA_BUF_PLANE0_FD_EXT, fd,
       EGL_DMA_BUF_PLANE0_OFFSET_EXT, offset,
       EGL_DMA_BUF_PLANE0_PITCH_EXT, stride,
       EGL_DMA_BUF_PLANE0_MODIFIER_LO_EXT, modifier_lo,
       EGL_DMA_BUF_PLANE0_MODIFIER_HI_EXT, modifier_hi,
       EGL_NONE };
   image = eglCreateImageKHR(dpy, EGL_NO_CONTEXT, EGL_LINUX_DMA_BUF_EXT, NULL, attrs);
   glEGLImageTargetTexture2DOES(GL_TEXTURE_2D, image);
   ```
   Pour une lecture CPU, `mmap` du descripteur fonctionne si le modificateur reçu est `DRM_FORMAT_MOD_LINEAR`
   (sur NVIDIA, les buffers sont tuilés : passer par l'import EGL) ; entourer la lecture de
   `DMA_BUF_IOCTL_SYNC` (`DMA_BUF_SYNC_START` / `DMA_BUF_SYNC_END`), comme le fait l'exemple C.
6. **À chaque `frame(index, …)`** : le buffer est prêt. L'utiliser (échantillonner la texture, copier…),
   puis envoyer `release(index)` dès que la lecture est terminée, au plus tard à la frame suivante.
   Avec un import GPU, relâcher après avoir soumis la commande qui lit la texture suffit : la
   synchronisation implicite protège la lecture.
7. **`reset`** : fermer images, textures et descripteurs, puis attendre la nouvelle annonce.
8. **`failed(raison)`** : le flux est terminé. Détruire le proxy ; en cas de `plugin_unloaded`, réessayer
   périodiquement (voir la reconnexion du module QML).

## Points d'attention

- Si le drapeau `y_inverted` est positif, la première ligne mémoire est le bas de l'image.
- Le format est `XRGB8888` : l'alpha vaut toujours 1.
- Retenir tous les buffers fait sauter des images ; il en faut au moins un de libre à chaque rendu.
- Le plugin ne fournit que la scène brute : flou, teinte, réfraction… sont à la charge du client.
- Le nom du processus doit figurer dans la liste autorisée (`CONFIGURATION.md`).

## Exemple

Un programme C complet : `exemple.md`. Un shell Quickshell (QML) : `exemple-quickshell.md`. Le même en Rust : `exemple-rust.md`.
