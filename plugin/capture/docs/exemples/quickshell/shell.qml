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
