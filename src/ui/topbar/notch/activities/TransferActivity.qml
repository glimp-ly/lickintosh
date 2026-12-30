import QtQuick
import QtQuick.Layouts
import qs.services

Item {
    id: root

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 14

        Repeater {
            model: ActivityState.items.slice(-4)

            ColumnLayout {
                id: _entry
                required property var modelData
                Layout.fillWidth: true
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: _entry.modelData.title
                        color: "#FFFFFF"
                        font.pixelSize: 13
                        font.family: "SF Pro Text"
                        elide: Text.ElideMiddle
                    }

                    Text {
                        text: ActivityState.progressText(_entry.modelData)
                        color: "#9A9A9A"
                        font.pixelSize: 12
                        font.family: "SF Pro Text"
                    }
                }

                Rectangle {
                    id: _track
                    Layout.fillWidth: true
                    Layout.preferredHeight: 5
                    radius: 2.5
                    color: "#2A2A2A"
                    clip: true

                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        color: "#0a84ff"
                        width: _entry.modelData.progress >= 0 ? _track.width * _entry.modelData.progress / 100 : _track.width * 0.3
                        x: _entry.modelData.progress >= 0 ? 0 : _track.width * _sweep.value
                    }

                    QtObject {
                        id: _sweep
                        property real value: 0
                    }

                    NumberAnimation {
                        target: _sweep
                        property: "value"
                        running: _entry.modelData.progress < 0 && _entry.visible
                        loops: Animation.Infinite
                        from: -0.3
                        to: 1
                        duration: ShellMotion.spatial() * 3
                    }
                }
            }
        }
    }
}
