import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components.glass

PanelWindow {
    id: root

    property string folderPath: ""
    property string view: "auto"
    property string edge: "bottom"
    property real anchorX: 0
    property real anchorY: 0
    property var entries: []
    property real progress: 0

    readonly property bool fan: root.edge === "bottom" && (root.view === "fan" || (root.view === "auto" && root.entries.length <= 8))

    signal closeRequested()

    property bool closing: false

    function dismiss() {
        if (root.closing) return
        root.closing = true
        _appear.stop()
        _vanish.start()
    }

    screen: {
        var focused = Hyprland.focusedMonitor
        var found = focused ? Quickshell.screens.find(function(s) { return s.name === focused.name }) : null
        return found || Quickshell.screens[0]
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:dock-stack"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    function iconFor(entry) {
        if (entry.isDir) return IconResolver.forFolder() || IconResolver.generic()
        if (/\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(entry.name)) return "file://" + encodeURI(entry.path).replace(/#/g, "%23").replace(/\?/g, "%3F")
        return IconResolver.forFile(entry.name) || IconResolver.generic()
    }

    function open(path) {
        Quickshell.execDetached(["xdg-open", path])
        root.dismiss()
    }

    Process {
        running: true
        command: ["sh", "-c", 'ls -1tp -- "$1" 2>/dev/null | head -n 40', "_", root.folderPath]
        stdout: StdioCollector { id: _listing }
        onExited: {
            root.entries = _listing.text.split("\n").filter(function(l) { return l !== "" }).map(function(l) {
                var isDir = l.endsWith("/")
                var name = isDir ? l.slice(0, -1) : l
                return { name: name, isDir: isDir, path: root.folderPath + "/" + name }
            })
            _appear.start()
        }
    }

    NumberAnimation {
        id: _appear
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: ShellMotion.spatial(1.6)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: ShellMotion.spatialCurve
    }

    NumberAnimation {
        id: _vanish
        target: root
        property: "progress"
        to: 0
        duration: ShellMotion.spatial(1.2)
        easing.type: Easing.InOutCubic
        onFinished: root.closeRequested()
    }

    GlassBackdrop { element: "menus" }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.dismiss()

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: root.dismiss()
        }

        Repeater {
            model: root.fan ? root.entries.slice(0, 8).concat([{ name: I18n.tr("Ouvrir dans Fichiers"), isDir: true, path: root.folderPath }]) : []

            Item {
                id: _fanItem
                required property var modelData
                required property int index
                width: 46
                height: 46
                x: root.anchorX - width / 2 + index * index * 1.6 * root.progress
                y: root.anchorY - 62 - (index + 1) * 58 * root.progress
                opacity: root.progress

                Image {
                    anchors.fill: parent
                    source: root.iconFor(_fanItem.modelData)
                    fillMode: Image.PreserveAspectFit
                    sourceSize: Qt.size(92, 92)
                    asynchronous: true
                }

                Rectangle {
                    anchors.right: parent.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(_fanLabel.implicitWidth, 220) + 20
                    height: 24
                    radius: 12
                    color: "transparent"

                    BoxGlass {
                        anchors.fill: parent
                        radius: 12
                        color: Theme.popup(Qt.rgba(0.08, 0.08, 0.08, 0.75))
                        light: "#20ffffff"
                    }

                    Text {
                        id: _fanLabel
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 220)
                        text: _fanItem.modelData.name
                        elide: Text.ElideMiddle
                        font.pixelSize: 12
                        color: Theme.textPrimary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.open(_fanItem.modelData.path)
                }
            }
        }

        Rectangle {
            id: _panel
            visible: !root.fan && root.progress > 0
            readonly property int columns: 5
            readonly property int rows: Math.max(1, Math.min(4, Math.ceil(root.entries.length / columns)))
            width: columns * 92 + 24
            height: rows * 92 + 68
            radius: 18
            color: "transparent"
            opacity: root.progress
            scale: 0.85 + 0.15 * root.progress
            transformOrigin: root.edge === "top" ? Item.Top : root.edge === "left" ? Item.Left : root.edge === "right" ? Item.Right : Item.Bottom
            x: root.edge === "left" ? root.anchorX + 48
             : root.edge === "right" ? root.anchorX - width - 48
             : Math.max(8, Math.min(root.anchorX - width / 2, parent.width - width - 8))
            y: root.edge === "left" || root.edge === "right" ? Math.max(8, Math.min(root.anchorY - height / 2, parent.height - height - 8))
             : root.edge === "top" ? root.anchorY + 48
             : root.anchorY - height - 48

            BoxGlass {
                anchors.fill: parent
                radius: 18
                color: Theme.popup(Qt.rgba(0.08, 0.08, 0.08, 0.75))
                rimStrength: 1.7
                light: "#20ffffff"
            }

            MouseArea { anchors.fill: parent }

            GridView {
                id: _grid
                x: 12
                y: 12
                width: parent.columns * 92
                height: parent.rows * 92
                cellWidth: 92
                cellHeight: 92
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.fan ? [] : root.entries

                delegate: Item {
                    id: _cell
                    required property var modelData
                    width: 92
                    height: 92

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 10
                        color: _cellMa.containsMouse ? "#30ffffff" : "transparent"
                    }

                    Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 8
                        width: 52
                        height: 52
                        source: root.iconFor(_cell.modelData)
                        fillMode: Image.PreserveAspectFit
                        sourceSize: Qt.size(104, 104)
                        asynchronous: true
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 66
                        width: 84
                        text: _cell.modelData.name
                        elide: Text.ElideMiddle
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 11
                        color: Theme.textPrimary
                    }

                    MouseArea {
                        id: _cellMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.open(_cell.modelData.path)
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                text: I18n.tr("Ouvrir dans Fichiers")
                font.pixelSize: 12
                color: Theme.textPrimary

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.open(root.folderPath)
                }
            }
        }
    }
}
