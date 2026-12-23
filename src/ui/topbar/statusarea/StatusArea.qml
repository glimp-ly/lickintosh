import QtQuick
import QtQuick.Layouts
import QtQuick.VectorImage
import QtQuick.Effects
import Quickshell
import qs.services
import qs.ui.topbar.statusarea.systemtray
import qs.ui.topbar.statusarea.volume
import qs.ui.topbar.statusarea.microphone
import qs.ui.topbar.statusarea.battery
import qs.ui.topbar.statusarea.bluetooth
import qs.ui.topbar.statusarea.wifi
import qs.ui.topbar.statusarea.clock

RowLayout {
    id: root
    spacing: 15
    signal toggleCC()
    signal toggleSpotlight()
    signal toggleAI()
    signal toggleNotifCenter()
    signal toggleWifi(int xPos)
    signal toggleBluetooth(int xPos)
    signal toggleBattery(int xPos)
    signal toggleVolume(int xPos)

    property var hostWindow: null
    property int notifUnreadCount: 0
    property real barWidth: 0


    Item {
        id: systemTrayItem
        Layout.alignment: Qt.AlignVCenter
        implicitWidth:  systemTray.implicitWidth
        implicitHeight: systemTray.implicitHeight
        visible: ShellConfig.options.topbar.showSystemTray && systemTray.implicitWidth > 0

        SystemTray {
            id: systemTray
            anchors.fill: parent
            hostWindow: root.hostWindow
            maxWidth: Math.max(60, root.barWidth / 2 - otherControlsRowItem.implicitWidth - root.spacing)
        }
    }

    Item {
        id: otherControlsRowItem
        Layout.alignment: Qt.AlignVCenter
        implicitWidth:  otherControlsRow.implicitWidth
        implicitHeight: otherControlsRow.implicitHeight

        RowLayout {
        id: otherControlsRow
        anchors.fill: parent
        spacing: 15

        BTDeviceTray {
            Layout.alignment: Qt.AlignVCenter
            visible: implicitWidth > 0
        }

        Volume {
            id: volumeIcon
            Layout.alignment: Qt.AlignVCenter
            onToggleVolume: (x) => root.toggleVolume(x)
        }

        Microphone {
            id: micIcon
            Layout.alignment: Qt.AlignVCenter
            visible: ShellConfig.options.topbar.showMicrophone
        }

        Battery {
            id: batteryIcon
            Layout.alignment: Qt.AlignVCenter
            onToggleBattery: (x) => root.toggleBattery(x)
        }

        Bluetooth {
            id: btIcon
            Layout.alignment: Qt.AlignVCenter
            visible: ShellConfig.options.topbar.showBluetooth
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleBluetooth(btIcon.mapToItem(null, btIcon.width, 0).x)
            }
        }

        Wifi {
            id: wifiIcon
            Layout.alignment: Qt.AlignVCenter
            visible: ShellConfig.options.topbar.showWifi
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleWifi(wifiIcon.mapToItem(null, wifiIcon.width, 0).x)
            }
        }

        Item {
            id: spotlightBtn
            width: 16
            height: 16
            Layout.alignment: Qt.AlignVCenter
            visible: ShellConfig.options.topbar.showSpotlight

            property bool hovered: false

            VectorImage {
                anchors.fill: parent
                source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/search.svg")
                preferredRendererType: VectorImage.CurveRenderer
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: spotlightBtn.hovered ? "#AAAAAA" : "#FFFFFF"
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: spotlightBtn.hovered = true
                onExited:  spotlightBtn.hovered = false
                onClicked: root.toggleSpotlight()
            }
        }

        MouseArea {
            width: 14
            height: 14
            Layout.alignment: Qt.AlignVCenter
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            visible: ShellConfig.options.topbar.showControlCenter
            onClicked: root.toggleCC()

            VectorImage {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/control-center.svg")
                preferredRendererType: VectorImage.CurveRenderer
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: parent.containsMouse ? "#AAAAAA" : "#FFFFFF"
                }
            }
        }

        Item {
            id: aiBtn
            width: 16
            height: 16
            Layout.alignment: Qt.AlignVCenter
            visible: ShellConfig.options.topbar.showAI

            property bool hovered: false

            VectorImage {
                anchors.fill: parent
                source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/ai.svg")
                preferredRendererType: VectorImage.CurveRenderer
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: aiBtn.hovered = true
                onExited:  aiBtn.hovered = false
                onClicked: root.toggleAI()
            }
        }

        Item {
            id: _clockWrap
            Layout.alignment: Qt.AlignVCenter
            visible: ShellConfig.options.topbar.clockVisible
            implicitWidth:  _clock.implicitWidth + (_badge.visible ? _badge.width + 4 : 0)
            implicitHeight: _clock.implicitHeight

            Clock {
                id: _clock
            }

            Rectangle {
                id: _badge
                anchors.left:           _clock.right
                anchors.leftMargin:     4
                anchors.verticalCenter: _clock.verticalCenter
                width:   Math.max(16, _badgeTxt.implicitWidth + 8)
                height:  16
                radius:  8
                color:   "#FF453A"
                visible: root.notifUnreadCount > 0 && ShellConfig.options.topbar.clockBadgeVisible

                Text {
                    id: _badgeTxt
                    anchors.centerIn: parent
                    text:           root.notifUnreadCount > 99 ? "99+" : root.notifUnreadCount.toString()
                    font.pixelSize: 10
                    font.weight:    Font.Bold
                    font.family:    "SF Pro Text"
                    color:          "#fff"
                    renderType:     Text.NativeRendering
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape:  Qt.PointingHandCursor
                onClicked:    root.toggleNotifCenter()
                onEntered:    _clock.color = Qt.rgba(1, 1, 1, 0.70)
                onExited:     _clock.color = "#FFFFFF"
            }
        }
        }
    }
}
