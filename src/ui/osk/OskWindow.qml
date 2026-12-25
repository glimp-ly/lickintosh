import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.components.glass
import qs.services

PanelWindow {
    id: win

    screen: {
        var focused = Hyprland.focusedMonitor
        if (focused) {
            var s = Quickshell.screens.find(function(sc) { return sc.name === focused.name })
            if (s) return s
        }
        return Quickshell.screens[0]
    }

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:osk"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region { item: _frame }

    GlassBackdrop { element: "menus" }

    Item {
        id: _frame
        property bool positioned: false
        width: _col.implicitWidth + 28
        height: _col.implicitHeight + 24

        function recenter() {
            if (positioned || win.width <= 0 || win.height <= 0) return
            x = Math.max(8, Math.round((win.width - width) / 2))
            y = Math.max(8, Math.round(win.height - height - 24))
        }

        onWidthChanged: recenter()
        onHeightChanged: recenter()
        Component.onCompleted: recenter()

        Connections {
            target: win
            function onWidthChanged() { _frame.recenter() }
            function onHeightChanged() { _frame.recenter() }
        }

        BoxGlass {
            anchors.fill: parent
            radius: 22
            color: Theme.isLight ? Qt.rgba(0.94, 0.94, 0.96, 0.72) : Qt.rgba(0.08, 0.08, 0.10, 0.76)
            light: Theme.isLight ? "#50ffffff" : "#22ffffff"
            rimStrength: 1.5
        }

        ColumnLayout {
            id: _col
            anchors.centerIn: parent
            spacing: 6

            Item {
                Layout.fillWidth: true
                implicitHeight: 28

                MouseArea {
                    id: _dragBar
                    anchors.fill: parent
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real startX: 0
                    property real startY: 0
                    onPressed: function(m) {
                        _frame.positioned = true
                        startX = m.x
                        startY = m.y
                    }
                    onPositionChanged: function(m) {
                        if (!pressed) return
                        _frame.x = Math.max(8, Math.min(win.width - _frame.width - 8, _frame.x + m.x - startX))
                        _frame.y = Math.max(8, Math.min(win.height - _frame.height - 8, _frame.y + m.y - startY))
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 44
                    height: 4
                    radius: 2
                    color: Theme.isLight ? "#40000000" : "#45ffffff"
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    Rectangle {
                        implicitWidth: _name.implicitWidth + 22
                        implicitHeight: 26
                        radius: 13
                        color: Theme.isLight ? "#22000000" : "#24ffffff"

                        Text {
                            id: _name
                            anchors.centerIn: parent
                            text: OskState.currentLayout.name_short
                            color: Theme.isLight ? "#1c1c1e" : "#ffffff"
                            font.family: "SF Pro Text"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            renderType: Text.NativeRendering
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: OskState.cycleLayout()
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: 13
                        color: Theme.isLight ? "#22000000" : "#24ffffff"

                        Text {
                            anchors.centerIn: parent
                            text: "\u2715"
                            color: Theme.isLight ? "#1c1c1e" : "#ffffff"
                            font.pixelSize: 12
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: OskState.close()
                        }
                    }
                }
            }

            Repeater {
                model: OskState.currentLayout.keys

                delegate: RowLayout {
                    required property var modelData
                    spacing: 5

                    Repeater {
                        model: parent.modelData

                        delegate: OskKey {
                            required property var modelData
                            keyData: modelData
                        }
                    }
                }
            }
        }
    }
}
