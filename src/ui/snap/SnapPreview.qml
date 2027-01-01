pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components.glass
import qs.services

Scope {
    id: root

    property string monitorName: ""
    property rect area: Qt.rect(0, 0, 0, 0)

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "hyprsnapedge") return
            var parts = event.data.split(",")
            if (parts[0] !== "preview") {
                root.monitorName = ""
                return
            }
            root.area = Qt.rect(Number(parts[2]), Number(parts[3]), Number(parts[4]), Number(parts[5]))
            root.monitorName = parts[1]
        }
    }

    Loader {
        active: root.monitorName !== ""

        sourceComponent: PanelWindow {
            screen: Quickshell.screens.find(function(s) { return s.name === root.monitorName }) || Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:snap-preview"

            GlassBackdrop { element: "menus" }

            Item {
                x: root.area.x
                y: root.area.y
                width: root.area.width
                height: root.area.height

                Behavior on x { NumberAnimation { duration: ShellMotion.spatial(0.7); easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: ShellMotion.spatial(0.7); easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: ShellMotion.spatial(0.7); easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: ShellMotion.spatial(0.7); easing.type: Easing.OutCubic } }

                BoxGlass {
                    anchors.fill: parent
                    radius: 16
                    color: Theme.popup(Qt.rgba(1, 1, 1, 0.18))
                    rimStrength: 1.7
                    light: "#40ffffff"
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.accent
                }
            }
        }
    }
}
