import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

Item {
    id: root
    property bool peek: false
    property string monitorName: ""

    readonly property string kind: NotchState.primaryKind
    readonly property bool showUrgentBanner: root.peek && NotchState.hasUrgentActivity
    readonly property bool showMicLeft: MediaCaptureState.micActive || MediaCaptureState.cameraActive
    readonly property bool showMediaRight: MprisState.hasPlayer && MprisState.isPlaying

    implicitWidth: root.showUrgentBanner
                   ? Math.max(160, urgentRow.implicitWidth + 20)
                   : Math.max(64, mainRow.implicitWidth + 16)
    implicitHeight: 22

    function _icon(k) {
        switch (k) {
            case "timer":          return "notch/clock.svg"
            case "stopwatch":      return "notch/clock.svg"
            case "alarm":          return "dropdown/clock.svg"
            case "notification":   return "notch/bell.svg"
            case "bluetooth":      return "bluetooth/bluetooth.svg"
            case "focus":          return "dnd.svg"
            case "capture-camera": return "notch/camera.svg"
            case "capture-mic":    return "notch/mic.svg"
            default:               return ""
        }
    }

    function _label(k) {
        switch (k) {
            case "timer":          return TimerState.formatRemaining(TimerState.remainingMs)
            case "stopwatch":      return StopwatchState.formatElapsed(StopwatchState.elapsedMs)
            case "alarm":          return I18n.tr("Alarm")
            case "notification":   return NotchState.topUrgent ? NotchState.topUrgent.title : I18n.tr("Notification")
            case "bluetooth":      return NotchState.topUrgent ? NotchState.topUrgent.title : I18n.tr("Bluetooth")
            case "focus":          return I18n.tr("Focus")
            default:               return ""
        }
    }

    RowLayout {
        id: mainRow
        anchors.centerIn: parent
        spacing: 8
        visible: !root.showUrgentBanner

        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6
            visible: root.showMicLeft

            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 5
                    height: 5
                    radius: 2.5
                    color: MediaCaptureState.cameraActive ? "#30D158" : "#FF9F0A"
                }

                CFVI {
                    visible: MediaCaptureState.cameraActive
                    anchors.verticalCenter: parent.verticalCenter
                    size: 14
                    icon: "notch/camera.svg"
                    colorized: true
                    color: "#30D158"
                }

                CFVI {
                    visible: MediaCaptureState.micActive
                    anchors.verticalCenter: parent.verticalCenter
                    size: 14
                    icon: "notch/mic.svg"
                    colorized: true
                    color: "#FF9F0A"
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 1
                Layout.preferredHeight: 12
                color: Qt.rgba(1, 1, 1, 0.18)
            }
        }

        NotchWorkspaces {
            Layout.alignment: Qt.AlignVCenter
            monitorName: root.monitorName
        }

        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6
            visible: root.showMediaRight

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 1
                Layout.preferredHeight: 12
                color: Qt.rgba(1, 1, 1, 0.18)
            }

            Item {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: mediaContent.implicitWidth
                implicitHeight: 20

                Row {
                    id: mediaContent
                    anchors.centerIn: parent
                    spacing: 5

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        radius: 4
                        color: "#2A2A2A"
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: MprisState.artUrl
                            fillMode: Image.PreserveAspectCrop
                            visible: MprisState.artUrl !== ""
                        }
                    }

                    Row {
                        id: wave
                        anchors.verticalCenter: parent.verticalCenter
                        height: 14
                        spacing: 2

                        Repeater {
                            model: [520, 380, 610, 440]

                            delegate: Rectangle {
                                id: bar
                                required property var modelData

                                anchors.verticalCenter: parent.verticalCenter
                                width: 2.5
                                height: 4
                                radius: 1.25
                                color: "#FFFFFF"

                                SequentialAnimation on height {
                                    running: MprisState.isPlaying && wave.visible
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 14; duration: bar.modelData; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 4; duration: bar.modelData; easing.type: Easing.InOutSine }
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -3
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotchState.toggleDashboard()
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 1
                Layout.preferredHeight: 12
                color: Qt.rgba(1, 1, 1, 0.18)
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                radius: 10
                color: gearMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : "transparent"

                Behavior on color {
                    ColorAnimation {
                        duration: ShellMotion.effects(0.6)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: ShellMotion.effectsCurve
                    }
                }

                CFVI {
                    anchors.centerIn: parent
                    size: 13
                    icon: "notch/settings.svg"
                    colorized: true
                    color: gearMouse.containsMouse ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.78)
                }

                MouseArea {
                    id: gearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotchState.toggleDashboard()
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.showUrgentBanner

        RowLayout {
            id: urgentRow
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            CFVI {
                visible: root._icon(root.kind) !== ""
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 14
                Layout.preferredHeight: 14
                size: 14
                icon: root._icon(root.kind)
                colorized: root.kind === "focus"
                color: root.kind === "focus" ? "#BF8AFF" : "#ffffff"
            }

            Text {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                text: root._label(root.kind)
                textFormat: Text.PlainText
                color: "#FFFFFF"
                font.pixelSize: 12
                font.family: "SF Pro Text"
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: NotchState.toggleExpanded()
        }
    }
}
