import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components.glass
import qs.components
import qs.services

Scope {
    id: root
    property bool opened: false
    signal closeRequested()
    signal openAbout()
    signal lockRequested()
    signal powerRequested(string action)

    Presence { id: presence; wanted: root.opened }

    Loader {
        active: presence.present
        sourceComponent: Component {
            PanelWindow {
                id: panel
                property bool entered: false
                Component.onCompleted: panel.entered = true

                anchors {
                    top: true
                    left: true
                    right: true
                }
                implicitHeight: screen.height
                color: "transparent"
                exclusiveZone: -1
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "quickshell:applemenu"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                MouseArea {
                    anchors.fill: parent
                    z: 0
                    onClicked: root.closeRequested()
                }

                AppleMenu {
                    id: appleMenu
                    x: 12
                    y: StatusLayout.isBottomBar ? Math.max(10, screen.height - height - 36 - StatusLayout.topBarOffset) : (36 + StatusLayout.topBarOffset)
                    z: 1
                    opened: root.opened && panel.entered
                    onCloseRequested: root.closeRequested()
                    onOpenAbout: root.openAbout()
                    onLockRequested: root.lockRequested()
                    onPowerRequested: function(action) { root.powerRequested(action) }
                }

                GlassBackdrop { element: "menus" }
            }
        }
    }
}
