# Architecture du plugin

Le plugin `lickintosh_capture.so` s'exécute dans le processus de Hyprland. Il copie la scène rendue à un
point précis du rendu dans des buffers dmabuf, puis les envoie aux clients autorisés par un protocole
Wayland.

## Vue d'ensemble

```
 client ──get_scene(output, level)──▶ plugin (global Wayland lickintosh_capture_manager_v1)
        ◀──buffer × 3 (fd dmabuf)───
 Hyprland rend une image
   └─ élément de passe du plugin, placé au niveau demandé
        └─ copie du framebuffer courant dans un buffer libre (glBlitFramebuffer, puis glFlush)
 client ◀──frame(index, serial, horodatage)──
 client lit le buffer, puis ──release(index)──▶
```

## Points de capture

Le rendu de Hyprland construit une liste d'éléments de passe, dessinée ensuite. Le plugin y insère un
élément personnalisé qui s'exécute dans l'ordre du rendu : le framebuffer contient alors exactement la
scène voulue.

| Niveau | Accroche | Contenu |
|---|---|---|
| `bottom` | étape `RENDER_POST_WALLPAPER` | fond d'écran seul |
| `top` | étape `RENDER_POST_WINDOWS` | fond, layers bottom, fenêtres |
| `overlay` | hook de `renderLayer`, juste avant le premier layer overlay ; repli sur `RENDER_LAST_MOMENT` | tout sauf layers overlay et popups |

Seuls les rendus normaux sont capturés (pas les captures d'écran ni les rendus hors écran).
Un seul élément est ajouté par moniteur, niveau et image, même s'il y a plusieurs clients : tous les
flux du même couple reçoivent la même copie.

## Effets sur le rendu

Tant qu'au moins un flux existe pour un couple (moniteur, niveau), l'élément de passe demande à Hyprland
un redessin complet (`requiresFullDamage`) et la désactivation de la simplification de la passe
(`disableSimplification`). Sans flux, aucun élément n'est ajouté : le coût est nul.

## Buffers

- Trois buffers par flux, alloués par GBM : `XRGB8888`, un seul plan, à la taille du
  framebuffer du moniteur (pixels physiques). Linéaires si le pilote accepte d'y rendre ; sinon
  (NVIDIA) le jeu entier est réalloué avec le modificateur choisi par le pilote, transmis au client.
- Ils sont importés en GL (`EGL_LINUX_DMA_BUF_EXT`) pour recevoir la copie, et envoyés au client sous
  forme de descripteurs.
- Un buffer appartient au client de `frame` à `release`. Si les trois sont retenus, l'image est sautée.
- Changement de taille : `reset`, puis nouvelle annonce.

## Synchronisation

Par défaut, `glFlush` après la copie : le noyau attache la fence d'écriture au dmabuf (synchronisation
implicite), le client attend la fin de l'écriture sans bloquer le compositeur. Mode de repli : `glFinish`
(voir `CONFIGURATION.md`).

## Cycle de vie

- **Chargement** : vérification que la version de Hyprland est celle de la compilation (sinon refus avec
  une notification), enregistrement du global Wayland, des écouteurs de rendu, du hook `renderLayer` et
  des fonctions Lua. Le code est épinglé en mémoire (`RTLD_NODELETE`).
- **Déchargement** : chaque flux reçoit `failed(plugin_unloaded)`, les écouteurs et le hook sont retirés,
  le global est détruit. Les ressources GL des flux disparus sont libérées au prochain début de rendu,
  quand le contexte GL est courant.
- **Moniteur retiré** : `failed(output_removed)` sur les flux concernés.
- **Erreur GL ou export impossible** : `failed(gpu_error)` ou `failed(unsupported)`.

## Contrôle d'accès

Fait dans le compositeur à chaque `get_scene` : même UID que Hyprland et nom d'exécutable
(`/proc/<pid>/exe`) ou `comm` présent dans la liste autorisée. Détails dans `PROTOCOLE.md`.
