# Transformateur de fenêtre (`lickintosh_window_fx_v1`)

Le plugin n'a aucune animation. Il expose le transformateur de fenêtre d'Hyprland : la fenêtre est rendue dans une texture, puis dessinée par un maillage et des shaders GLSL fournis par le client. Même contrôle d'accès que le reste du plugin (liste `quickshell`, `lickintosh-fxd` par défaut).

Protocole : `protocol/lickintosh-window-fx-v1.xml`.

- `watch_windows` : chaque nouvelle fenêtre est masquée 150 ms, le temps que le client réponde, et l'événement `window_opened` donne son adresse et son app_id.
- `get_window_fx(adresse)` puis `set_program(vertex, fragment, cols, rows)`, `set_params(float[16])`, `set_margins`, `start(durée, inverse)`, `release`. Événements `finished` et `failed`.

## Shaders

Le plugin ajoute l'en-tête (`#version 300 es`) et ces déclarations :

| Nom | Contenu |
|---|---|
| `a_uv` (vertex) | 0..1 sur la fenêtre, grille cols × rows |
| `u_tex` | texture de la fenêtre |
| `u_progress` | 0..1 (1 → 0 avec `reverse`), linéaire dans le temps |
| `u_time` | secondes depuis `start` |
| `u_size` | taille du canevas en pixels |
| `u_window` | x, y, w, h de la fenêtre dans le canevas (origine en haut à gauche) |
| `u_canvas` | x, y du canevas dans le moniteur (pixels), échelle |
| `u_texrect` | u0, v0, u1, v1 de la fenêtre dans `u_tex` |
| `u_params[4]` | vec4 libres, remplis par `set_params` |
| `lk_clip(px)` | position en pixels du canevas vers `gl_Position` |
| `lk_texuv(uv)` | uv fenêtre vers uv de `u_tex` |
| `fragColor` | sortie fragment, couleurs prémultipliées |

## Aide en ligne de commande

`lickintosh-fxd [--watch]` (installé dans `~/.local/share/lickintosh/bin`) parle le protocole pour les clients sans Wayland. Sur stdout : `ready`, `opened<TAB>adresse<TAB>app_id<TAB>sortie<TAB>x<TAB>y<TAB>w<TAB>h`, `finished<TAB>adresse`, `failed<TAB>adresse<TAB>raison<TAB>message`. Sur stdin, une ligne séparée par des tabulations : `fx adresse vertex.glsl fragment.glsl cols rows durée_ms gauche haut droite bas p0 p1 …`.

Le shell l'utilise dans `src/services/WindowFx.qml` ; l'animation d'ouverture depuis le Dock est dans `src/assets/shaders/windowfx/genie.{vert,frag}`.

## Effet inversé

Avec `reverse`, la dernière image reste affichée après `finished` : le client masque ou déplace la fenêtre.
L'effet prend fin avec `release`, quand la fenêtre redevient visible après avoir été masquée, ou au bout de
600 ms si elle n'a pas été masquée.

`lickintosh-fxd` : `fxr` lance l'effet inversé (mêmes champs que `fx`) ; un nouvel effet sur la même fenêtre
ou `release<TAB>adresse` libère le précédent.
