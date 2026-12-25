# Lickintosh.Capture : la scène du compositeur dans QML

Module QML natif (Qt 6, backend de rendu OpenGL) qui reçoit, depuis le plugin Hyprland
du dossier parent (`plugin/`), la scène rendue derrière un niveau
de layer-shell (`bottom`, `top` ou `overlay`) et l'affiche comme texture Qt. Le shell s'en sert comme
source du flou et du verre à la place du fond d'écran + captures de fenêtres.

```qml
import Lickintosh.Capture

CaptureScene {
    anchors.fill: parent
    output: "DP-1"      // nom du moniteur Hyprland
    level: "top"        // "bottom" | "top" | "overlay"
    // available, error, frames : état du flux
}
```

Le module ouvre sa propre connexion Wayland (thread dédié) : Quickshell n'a pas à connaître le protocole.
Le compositeur n'accepte que les processus autorisés (par défaut `quickshell`, voir la documentation du plugin).
Le module se reconnecte tout seul : plugin chargé après le shell, déchargé puis rechargé. Tant que la scène
n'est pas disponible, `available` est faux et `error` en donne la raison. Dans Lickintosh,
`src/components/glass/LiquidGlassBackdrop.qml` retombe alors sur l'ancienne chaîne et
`src/services/GlassSceneStatus.qml` prévient par une notification.

## Compiler et installer (fish)

```fish
cd plugin/capture/qml
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
sudo cmake --install build --prefix /usr    # dossier QML standard de Qt : aucun QML_IMPORT_PATH
```

Sans droits root : `-DLICKINTOSH_QML_INSTALL_DIR=$HOME/.local/lib/lickintosh/qml` à la configuration, puis
`cmake --install build` ; `src/tools/lickintosh-start` ajoute alors ce dossier à `QML_IMPORT_PATH`.
`setup.fish` fait cette installation (étape « Plugin Hyprland »).

Dépendances : Qt 6 (base, declarative), libwayland-client, EGL, `wayland-scanner`.
