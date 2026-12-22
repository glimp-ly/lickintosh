import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.components.glass
import qs.services

PanelWindow {
    id: win

    anchors { bottom: true }
    margins { bottom: 12 }
    implicitWidth: _frame.width
    implicitHeight: _frame.height
    color: "transparent"
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:osk"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: _frame
        width: _col.implicitWidth + 28
        height: _col.implicitHeight + 24

        BoxGlass {
            anchors.fill: parent
            radius: 22
            color: Qt.rgba(0.08, 0.08, 0.09, 0.8)
            light: "#20ffffff"
            rimStrength: 1.5
        }

        ColumnLayout {
            id: _col
            anchors.centerIn: parent
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    implicitWidth: _name.implicitWidth + 22
                    implicitHeight: 26
                    radius: 13
                    color: "#26ffffff"

                    Text {
                        id: _name
                        anchors.centerIn: parent
                        text: OskState.currentLayout.name_short
                        color: "#FFFFFF"
                        font.family: "SF Pro Text"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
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
                    color: "#26ffffff"

                    Text {
                        anchors.centerIn: parent
                        text: "\u2715"
                        color: "#FFFFFF"
                        font.pixelSize: 12
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: OskState.close()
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

    GlassBackdrop { element: "menus" }
}
