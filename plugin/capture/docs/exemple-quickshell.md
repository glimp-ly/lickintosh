# Exemple : un rectangle de verre dans Quickshell

Voici l'exemple d'un shell Quickshell minimal qui affiche un rectangle de verre dépoli. Le rectangle montre,
flouté et en direct, ce qui se trouve derrière lui : fond d'écran, fenêtres, tout ce que le plugin rend sous le
niveau `top`. Déplace une fenêtre derrière le rectangle : l'image floutée suit.

Quickshell ne connaît pas le protocole du plugin. C'est le module QML `Lickintosh.Capture` (dossier `qml/`) qui le
parle et fournit l'élément `CaptureScene`, une texture QML qui contient la scène du compositeur. Le principe est
le même que dans l'exemple en C (`exemple.md`) : on découpe la zone de sa fenêtre dans la scène, puis on
applique un effet.

## Étape 0 : prérequis

- Le plugin est compilé et chargé (voir `CONFIGURATION.md`) : `hyprctl plugin list` doit le montrer.
- Le module QML est installé. `setup.fish` le fait ; à la main, voir `qml/README.md` (par défaut il est dans
  `~/.local/lib/lickintosh/qml`).
- Quickshell est installé. Il porte le nom `quickshell`, que le plugin autorise par défaut.

## Étape 1 : créer le dossier

```fish
mkdir -p ~/exemple-quickshell
cd ~/exemple-quickshell
```

## Étape 2 : créer `shell.qml`

Crée le fichier `shell.qml` (avec ton éditeur : `nano shell.qml`) et colle ceci. Le même fichier est dans le dépôt : `plugin/capture/docs/exemples/quickshell/shell.qml`.

```qml
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Lickintosh.Capture

ShellRoot {
    PanelWindow {
        id: glass

        property int posX: 200
        property int posY: 100

        screen: Quickshell.screens[0]
        anchors {
            top: true
            left: true
        }
        margins {
            top: glass.posY
            left: glass.posX
        }
        implicitWidth: 400
        implicitHeight: 300
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "exemple"
        color: "transparent"

        Item {
            anchors.fill: parent
            clip: true
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1.0
                blurMax: 48
                saturation: 0.4
                brightness: 0.1
            }

            CaptureScene {
                x: -glass.posX
                y: -glass.posY
                width: glass.screen.width
                height: glass.screen.height
                output: glass.screen.name
                level: "top"
            }
        }
    }
}
```

## Étape 3 : ce que fait chaque partie

- `PanelWindow` crée une surface layer-shell sur le layer `Top`, ancrée en haut à gauche, avec les marges
  `posY` et `posX` : sa position à l'écran est donc connue (200, 100). `exclusionMode: ExclusionMode.Ignore`
  l'empêche de réserver de la place aux autres fenêtres.
- `CaptureScene` reçoit la scène du niveau `"top"` du moniteur `output`. Elle est dimensionnée comme l'écran
  entier et décalée de `-posX`, `-posY` : seule la zone qui se trouve sous le rectangle reste visible, grâce
  au `clip: true` de l'`Item` parent.
- `layer.effect: MultiEffect` applique le flou, la saturation et la luminosité au contenu de l'`Item`. C'est
  ici que tu mets l'effet de ton choix.
- Le niveau `top` ne contient pas les layers `Top` : le rectangle ne se voit donc pas lui-même.

## Étape 4 : lancer

```fish
env QML_IMPORT_PATH=$HOME/.local/lib/lickintosh/qml quickshell -p ~/exemple-quickshell
```

Un rectangle de verre de 400×300 apparaît en (200, 100) sur le premier moniteur. Ouvre ou déplace une
fenêtre dessous : le flou se met à jour. Ctrl+C pour quitter.

Si le module est installé dans le dossier QML standard de Qt, `QML_IMPORT_PATH` est inutile.
Si le rectangle reste transparent, la scène n'est pas disponible : ajoute
`onErrorChanged: console.log(error)` dans `CaptureScene` pour lire la raison.

## Pour aller plus loin

- Changer la position ou la taille : `posX`, `posY`, `implicitWidth`, `implicitHeight`.
- Changer de moniteur : remplace `Quickshell.screens[0]` par un autre écran de `Quickshell.screens`.
- Changer d'effet : modifie le `MultiEffect` (`blur`, `blurMax`, `saturation`, `brightness`, `contrast`).
- Voir le programme en C équivalent : `exemple.md`.
