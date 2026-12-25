import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.components.glass
import qs.services

Item {
    id: root

    property var menu: null
    property bool flyoutLeft: false
    signal closeRequested()

    property var openEntry: null
    property real flyoutY: 0
    property bool rowHovered: false
    property bool flyoutHovered: false
    readonly property bool childHovered: flyout.item && flyout.item.subHovered ? true : false
    readonly property bool anyHovered: root.rowHovered || root.flyoutHovered || root.childHovered
    readonly property bool flyoutWanted: root.openEntry !== null && root.anyHovered

    implicitHeight: content.implicitHeight + 16

    onFlyoutWantedChanged: {
        if (root.flyoutWanted) _hide.stop()
        else _hide.restart()
    }

    Timer {
        id: _hide
        interval: 280
        onTriggered: if (!root.flyoutWanted) root.openEntry = null
    }

    QsMenuOpener {
        id: opener
        menu: root.menu
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        anchors.topMargin: 8
        spacing: 2

        Repeater {
            model: root.menu ? opener.children : []

            delegate: Item {
                id: entryRoot

                required property var modelData
                Layout.fillWidth: true
                implicitHeight: modelData.isSeparator ? 9 : 34

                Rectangle {
                    visible: entryRoot.modelData.isSeparator
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 1
                    color: "#20ffffff"
                }

                Rectangle {
                    visible: !entryRoot.modelData.isSeparator
                    anchors.fill: parent
                    radius: 6
                    color: entryMouse.containsMouse && entryRoot.modelData.enabled ? "#14ffffff"
                         : (root.openEntry === entryRoot.modelData && root.flyoutWanted ? "#0cffffff" : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Item {
                            width: 16
                            height: 16
                            Layout.alignment: Qt.AlignVCenter

                            CFText {
                                anchors.centerIn: parent
                                visible: entryRoot.modelData.checkState === 2
                                text: "\u2713"
                                font.pixelSize: 12
                            }
                        }

                        CFText {
                            text: entryRoot.modelData.text
                            font.pixelSize: 13
                            gray: !entryRoot.modelData.enabled
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        CFText {
                            visible: entryRoot.modelData.hasChildren
                            text: "\u203a"
                            gray: true
                            font.pixelSize: 13
                        }
                    }

                    MouseArea {
                        id: entryMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: entryRoot.modelData.enabled
                        cursorShape: Qt.PointingHandCursor

                        onEntered: {
                            if (entryRoot.modelData.hasChildren) {
                                root.openEntry = entryRoot.modelData
                                root.flyoutY = entryRoot.y + content.y
                                root.rowHovered = true
                            } else {
                                root.rowHovered = false
                                root.openEntry = null
                            }
                        }
                        onExited: {
                            if (entryRoot.modelData.hasChildren) root.rowHovered = false
                        }
                        onClicked: {
                            if (entryRoot.modelData.hasChildren) {
                                root.openEntry = entryRoot.modelData
                                root.flyoutY = entryRoot.y + content.y
                                root.rowHovered = true
                            } else {
                                entryRoot.modelData.triggered()
                                root.closeRequested()
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: flyout
        active: root.openEntry !== null
        z: 10

        sourceComponent: Component {
            Item {
                id: fly
                readonly property bool subHovered: sub.item && sub.item.anyHovered ? true : false
                readonly property real wantedX: root.flyoutLeft ? -width - 6 : root.width + 6
                readonly property real winH: root.Window.window ? root.Window.window.height : 0
                readonly property real baseY: root.mapToItem(null, 0, 0).y
                readonly property real rawY: root.flyoutY - 8
                x: fly.wantedX
                y: fly.winH > 0 ? Math.min(fly.rawY, fly.winH - fly.baseY - height - 10) : fly.rawY
                width: 300
                height: sub.item ? sub.item.implicitHeight : 0

                HoverHandler {
                    onHoveredChanged: root.flyoutHovered = hovered
                }

                BoxGlass {
                    anchors.fill: parent
                    radius: 12
                    color: Qt.rgba(0.08, 0.08, 0.08, 0.75)
                    rimStrength: 1.7
                    light: "#20ffffff"
                }

                Loader {
                    id: sub
                    anchors.left: parent.left
                    anchors.right: parent.right
                    source: "TrayMenuList.qml"
                    onLoaded: {
                        item.menu = Qt.binding(function() { return root.openEntry })
                        item.flyoutLeft = Qt.binding(function() { return root.flyoutLeft })
                        item.closeRequested.connect(root.closeRequested)
                    }
                }
            }
        }
    }

    Component.onDestruction: root.flyoutHovered = false
}
