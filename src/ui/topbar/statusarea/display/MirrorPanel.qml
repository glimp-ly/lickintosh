import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

Item {
    id: root
    signal closeRequested()
    property bool needsKeyboard: false
    implicitHeight: content.implicitHeight + 24

    readonly property var monitors: MonitorState.monitors
    readonly property string primaryName: root.monitors.length > 0 ? root.monitors[0].name : ""

    function toggleMirror(mon) {
        if (!mon || !root.primaryName || mon.name === root.primaryName) return
        var currentlyMirrored = mon.mirrorOf && mon.mirrorOf !== "none" && mon.mirrorOf !== ""
        MonitorState.applyAndPersist({
            output: mon.name,
            mode: (mon.width && mon.height) ? (mon.width + "x" + mon.height + "@" + (mon.refreshRate ? mon.refreshRate.toFixed(2) : "60")) : "preferred",
            position: "auto",
            scale: mon.scale || 1,
            mirror: currentlyMirrored ? "" : root.primaryName
        })
    }

    Component.onCompleted: MonitorState.refresh()

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 12
        spacing: 10

        CFText {
            text: I18n.tr("Recopie d'écran")
            font.pixelSize: 15
            font.weight: Font.Bold
        }

        CFText {
            visible: root.monitors.length < 2
            text: I18n.tr("Un seul écran connecté")
            font.pixelSize: 13
            gray: true
        }

        ColumnLayout {
            visible: root.monitors.length >= 2
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: root.monitors

                Rectangle {
                    id: monRow
                    required property var modelData
                    readonly property bool isPrimary: modelData.name === root.primaryName
                    readonly property bool isMirrored: modelData.mirrorOf && modelData.mirrorOf !== "none" && modelData.mirrorOf !== ""

                    visible: !isPrimary
                    Layout.fillWidth: true
                    height: 40
                    radius: 8
                    color: monMouse.containsMouse ? "#14ffffff" : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        Rectangle {
                            width: 28
                            height: 28
                            radius: 14
                            color: monRow.isMirrored ? Theme.accent : "#20ffffff"

                            CFVI {
                                anchors.centerIn: parent
                                size: 15
                                icon: "notch/monitor.svg"
                                color: "#ffffff"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            CFText {
                                text: monRow.modelData.model && monRow.modelData.model.length > 0 ? monRow.modelData.model : monRow.modelData.name
                                font.pixelSize: 13
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            CFText {
                                text: monRow.isMirrored ? I18n.tr("Recopie de %1").split("%1").join(monRow.modelData.mirrorOf) : I18n.tr("Écran étendu")
                                font.pixelSize: 11
                                gray: true
                            }
                        }
                    }

                    MouseArea {
                        id: monMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleMirror(monRow.modelData)
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: "#20ffffff"
        }

        MouseArea {
            Layout.fillWidth: true
            height: 24
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                SettingsLauncher.open("MonitorsPage")
                root.closeRequested()
            }

            CFText {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Réglages d'affichage…")
                font.pixelSize: 13
            }
        }
    }
}
