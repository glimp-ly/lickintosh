# Installation et configuration

## Compiler

Prérequis : `cmake`, `ninja`, `pkg-config`, un compilateur C++ (g++, c++ ou clang++) et les
en-têtes de développement de **la version de Hyprland installée** (paquet `hyprland` et ses dépendances :
`pixman`, `libdrm`, `libinput`, `libudev`, `xkbcommon`, `wayland`, `egl`, `glesv2`, `gbm`).

```fish
cd plugin
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
```

Le plugin est lié à la version de Hyprland : le recompiler après chaque mise à jour. Un plugin compilé
pour une autre version est refusé au chargement avec une notification.

## Charger

À chaud : `hyprctl plugin load (realpath build/lickintosh_capture.so)`.
En permanence, dans la configuration Lua : `hl.plugin.load("/chemin/vers/lickintosh_capture.so")`.
Ne jamais écraser un `.so` chargé en place : le remplacer par un renommage, puis décharger et recharger.

## Clients autorisés

Par défaut, seuls les processus dont l'exécutable ou le `comm` est `quickshell` sont acceptés.

| Moyen | Effet |
|---|---|
| `LICKINTOSH_CAPTURE_ALLOW=nom1,nom2` (environnement de Hyprland) | remplace la liste par défaut |
| `hl.plugin.lickintosh_capture.allow("nom")` | ajoute un nom |
| `hl.plugin.lickintosh_capture.deny("nom")` | retire un nom |
| `hl.plugin.lickintosh_capture.status()` | décrit la liste et les flux actifs |

## Synchronisation

| Moyen | Effet |
|---|---|
| (défaut) | `glFlush`, synchronisation implicite des dmabuf |
| `LICKINTOSH_CAPTURE_SYNC=finish` ou `hl.plugin.lickintosh_capture.sync("finish")` | `glFinish` : attente de la fin de la copie avant `frame`, pour les pilotes sans synchronisation implicite |

## Journaux

Les messages du plugin (préfixe `[lickintosh_capture]`) n'apparaissent que si les journaux de Hyprland sont
activés :

```lua
hl.config({ debug = { disable_logs = false } })
```

## Dépannage

| Symptôme | Piste |
|---|---|
| Notification « version de Hyprland différente » | recompiler le plugin |
| `get_scene` déconnecte le client (`unauthorized`) | nom du processus absent de la liste autorisée |
| Le client reçoit `failed(unsupported)` | export dmabuf GBM impossible sur ce GPU ou pilote |
| Image noire ou en retard | essayer `sync("finish")` |
| Plantage après une mise à jour de Hyprland | plugin non recompilé |
| Rien dans les journaux | `debug:disable_logs` est vrai par défaut |

## Capture

| Fonction | Effet | Défaut |
|---|---|---|
| `hl.plugin.lickintosh_capture.scale(n)` | buffers à 1/n de la taille de la sortie (1 à 8) | 1 |
| `hl.plugin.lickintosh_capture.max_fps(n)` | au plus n captures par seconde par écran et niveau, 0 : chaque image | 0 |
