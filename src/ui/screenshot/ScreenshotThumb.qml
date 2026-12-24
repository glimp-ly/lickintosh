import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services

PanelWindow {
    id: win

    screen: Quickshell.screens[0]
    anchors { bottom: true; right: true }
    margins { bottom: 24; right: 24 }
    implicitWidth: 232
    implicitHeight: 160
    color: "transparent"
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:screenshot-thumb"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Timer {
        id: _hide
        interval: 7000
        running: ScreenshotState.thumbVisible && !_hover.hovered && !_drag.active
        onTriggered: ScreenshotState.thumbVisible = false
    }

    Item {
        id: card
        width: 220
        height: 148
        y: 6
        x: 6

        Drag.active: _fileDrag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": "file://" + ScreenshotState.lastPath + "\r\n" })

        CFClippingRect {
            anchors.fill: parent
            radius: 12
            color: "#25000000"

            Image {
                anchors.fill: parent
                source: ScreenshotState.lastPath !== "" ? "file://" + ScreenshotState.lastPath : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize: Qt.size(440, 296)
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: "transparent"
            border.width: 1
            border.color: "#40ffffff"
        }

        HoverHandler { id: _hover }

        DragHandler {
            id: _drag
            yAxis.enabled: false
            xAxis.minimum: 6
            onActiveChanged: {
                if (!active) {
                    if (card.x > 80) ScreenshotState.thumbVisible = false
                    else card.x = 6
                }
            }
        }

        DragHandler {
            id: _fileDrag
            target: null
            acceptedModifiers: Qt.ShiftModifier | Qt.ControlModifier
        }

        TapHandler {
            onTapped: ScreenshotState.openAnnotate()
        }

        Row {
            visible: _hover.hovered
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 8
            spacing: 6
            z: 5

            Rectangle {
                width: 26
                height: 26
                radius: 13
                color: "#c0141416"
                border.width: 1
                border.color: "#40ffffff"

                CFVI {
                    anchors.centerIn: parent
                    size: 13
                    icon: "notch/edit-2.svg"
                    color: "#ffffff"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ScreenshotState.openAnnotate()
                }
            }

            Rectangle {
                width: 26
                height: 26
                radius: 13
                color: "#c0141416"
                border.width: 1
                border.color: "#40ffffff"

                CFVI {
                    anchors.centerIn: parent
                    size: 13
                    icon: "notch/external-link.svg"
                    color: "#ffffff"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", ScreenshotState.lastPath])
                        ScreenshotState.thumbVisible = false
                    }
                }
            }
        }
    }

    visible: ScreenshotState.thumbVisible
    onVisibleChanged: if (visible) card.x = 6
}
