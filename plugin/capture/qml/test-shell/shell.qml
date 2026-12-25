import QtQuick
import Quickshell
import Quickshell.Wayland
import Lickintosh.Capture

// Shell de test : affiche la scène exportée par le plugin lickintosh_capture derrière le niveau "top".
// Lancer : QML_IMPORT_PATH=<build>/qml quickshell -p plugin/capture/qml/test-shell
ShellRoot {
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; left: true; right: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "lickintosh:blurtest"
            color: "transparent"

            CaptureScene {
                id: scene
                anchors.fill: parent
                output: modelData.name
                level: "bottom"
                onAvailableChanged: console.log("BLURTEST available=" + available + " error=" + error)
                onErrorChanged: if (error !== "") console.log("BLURTEST error=" + error)
                onFramesChanged: if (frames <= 3 || frames % 20 === 0) console.log("BLURTEST frames=" + frames)
            }
            Rectangle {
                anchors.centerIn: parent
                width: 300; height: 120; radius: 24
                color: "#40ffffff"
                Text { anchors.centerIn: parent; text: scene.available ? "scene OK" : "scene: " + scene.error; color: "white"; font.pixelSize: 28 }
            }
        }
    }
}
