import QtQuick
import Lickintosh.Capture

// Scène du compositeur exportée par le plugin Hyprland lickintosh-plugin.
// Chargé par un Loader : si le module Lickintosh.Capture est absent, le chargement échoue et
// le backdrop garde son ancienne chaîne (fond d'écran + captures de fenêtres).
CaptureScene {
    id: root
    readonly property bool ok: available && error === ""
}
