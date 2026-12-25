# Protocole `lickintosh_capture_v1`

Définition : `protocol/lickintosh-capture-v1.xml`. Protocole propre au plugin, réservé aux processus autorisés ; mode d'emploi côté client dans `CLIENT.md`.

## Principe

1. Le client lie `lickintosh_capture_manager_v1` et appelle `get_scene(output, level)`.
2. Le compositeur crée trois buffers dmabuf (index 0 à 2 ; un client doit accepter 2 à 4), les annonce avec `buffer`
   (descripteur, taille, stride, format DRM, modificateur, drapeaux).
3. À chaque image rendue, le compositeur copie la scène dans un buffer libre et envoie
   `frame(index, serial, horodatage)`. Le contenu est prêt à lire à ce moment-là.
4. Le buffer appartient au client jusqu'à `release(index)`. Si tous sont retenus, le
   compositeur saute des images (le client a du retard) ; la suivante est complète.
5. Changement de taille : `reset` puis nouvelle annonce `buffer`. Le client ferme ses imports.
6. `failed(reason)` termine le flux. Le client peut envoyer `destroy` sans erreur, même après
   le déchargement du plugin.

## Niveaux

| Niveau | Contenu de la scène | Point de capture |
|---|---|---|
| `bottom` | fond d'écran seul | après le fond, avant les layers bottom (`RENDER_POST_WALLPAPER`) |
| `top` | fond, layers bottom, fenêtres | après les fenêtres (`RENDER_POST_WINDOWS`) |
| `overlay` | tout sauf layers overlay et popups | juste avant le premier layer overlay (accroche de `renderLayer`), repli `RENDER_LAST_MOMENT` |

## Format des buffers

- Alloués par GBM : `XRGB8888` (pas de canal alpha : un client qui importe l'image obtient toujours alpha = 1, même si le framebuffer de Hyprland n'est pas opaque), **un seul plan**, **linéaires** quand le pilote le permet (importables par tout pilote) ; sinon (NVIDIA) tuilés avec le modificateur annoncé dans `buffer`, que le client doit transmettre à l'import.
- `flags` bit 0 `y_inverted` : la première ligne de mémoire est le bas de l'image.
- Un plugin ne sait pas ce que les clients feront du buffer : il ne le modifie plus après `frame`
  tant qu'il n'est pas relâché.

## Synchronisation

Par défaut, le compositeur lance la copie GPU puis `glFlush` avant d'envoyer `frame` : la fence
d'écriture est attachée au dmabuf par le noyau (synchronisation implicite) et le lecteur attend la
fin de l'écriture sans bloquer le compositeur. C'est le comportement des pilotes Mesa (Intel, AMD).
Pour un pilote sans synchronisation implicite : `LICKINTOSH_CAPTURE_SYNC=finish` (variable d'environnement
de Hyprland) ou `hl.plugin.lickintosh_capture.sync("finish")` en Lua ; le compositeur attend alors la fin
de la copie avant `frame`, au prix d'un arrêt de son fil de rendu.

## Coût et effets sur le rendu

Tant qu'au moins un flux existe pour un (moniteur, niveau), Hyprland :
- redessine l'image **en entier** à chaque image rendue (`requiresFullDamage`) ;
- ne saute plus les éléments masqués (`disableSimplification`) pour que la scène soit complète.

Sans flux, aucun élément n'est ajouté et le plugin ne coûte rien.

## Sécurité

- Le contrôle est fait **dans le compositeur**, à chaque `get_scene` : l'UID doit être celui de
  la session et le nom de l'exécutable (`/proc/<pid>/exe`) ou `comm` doit figurer dans la liste
  autorisée (par défaut `quickshell`). Les préfixes `.` et suffixes `-wrapped` des
  enveloppes Nix sont ignorés.
- Sinon : erreur de protocole `unauthorized`, le client est déconnecté.
- Liste : variable d'environnement `LICKINTOSH_CAPTURE_ALLOW` (séparée par des virgules), ou
  en Lua `hl.plugin.lickintosh_capture.allow("capturedump")` / `.deny(...)` / `.status()`.

## Déchargement

Le code du plugin est épinglé en mémoire (`RTLD_NODELETE`) pour que des ressources Wayland de
clients encore vivantes ne pointent jamais vers du code déchargé. À `plugin unload`, les clients
reçoivent `failed(plugin_unloaded)` ; un nouveau `get_scene` obtient aussitôt le même `failed`.
