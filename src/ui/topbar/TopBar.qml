import QtQuick
import QtQuick.Layouts
import QtQuick.VectorImage
import QtQuick.Effects
import Quickshell.Services.Notifications
import Quickshell
import qs.services
import qs.components.glass
import qs.ui.topbar.menubar
import qs.ui.topbar.menubar.globalmenu
import qs.ui.topbar.notch
import qs.ui.topbar.statusarea
import qs.ui.topbar.statusarea.notifcenter

Rectangle {
    id: root
    readonly property bool themed: false
    signal toggleCC()
    signal toggleAppleMenu()
    signal toggleSpotlight()
    signal toggleAI()
    signal toggleNotifCenter()
    signal toggleWifi(int xPos)
    signal toggleBluetooth(int xPos)
    signal toggleBattery(int xPos)
    signal toggleVolume(int xPos)
    signal toggleDisplay(int xPos)
    signal toggleMirror(int xPos)

    property var hostWindow: null
    property var notifServer: null
    property bool appleMenuOpened:  false
    property bool spotlightOpened:  false
    property int  notifUnreadCount: 0

    property Item notchExpandedPanel: null

    readonly property color themeBackground: "transparent"
    readonly property int   themeHeight:     32
    readonly property int   themeMargin:     20

    color:          themeBackground

    readonly property bool floating: StatusLayout.effectiveFloating
    readonly property bool vertical: StatusLayout.isVerticalBar
    readonly property real bgOpacity: ShellConfig.options.topbar.backgroundOpacity
    implicitWidth:  root.vertical ? StatusLayout.barThickness : (parent ? parent.width : 0)
    implicitHeight: root.vertical ? (parent ? parent.height : 0) : themeHeight
    radius: root.floating ? 14 : 0
    anchors.top:    StatusLayout.isBottomBar ? undefined : parent.top
    anchors.bottom: StatusLayout.isTopBar ? undefined : parent.bottom
    anchors.left:   StatusLayout.isRightBar ? undefined : parent.left
    anchors.right:  StatusLayout.isLeftBar ? undefined : parent.right
    anchors.topMargin:    root.floating && !StatusLayout.isBottomBar ? (root.vertical ? 10 : 6) : 0
    anchors.bottomMargin: root.floating && !StatusLayout.isTopBar ? (root.vertical ? 10 : 6) : 0
    anchors.leftMargin:   root.floating && !StatusLayout.isRightBar ? (root.vertical ? 6 : 10) : 0
    anchors.rightMargin:  root.floating && !StatusLayout.isLeftBar ? (root.vertical ? 6 : 10) : 0


    property bool entered: false
    Timer {
        interval: 40
        running: true
        onTriggered: root.entered = true
    }
    property real slideOffset: (!root.entered || StatusLayout.barHidden) ? (StatusLayout.barThickness + 16) : 0
    Behavior on slideOffset {
        NumberAnimation {
            duration: ShellMotion.spatial()
            easing.type: Easing.BezierSpline
            easing.bezierCurve: ShellMotion.spatialCurve
        }
    }
    transform: Translate {
        x: StatusLayout.isLeftBar ? -root.slideOffset : (StatusLayout.isRightBar ? root.slideOffset : 0)
        y: StatusLayout.isTopBar ? -root.slideOffset : (StatusLayout.isBottomBar ? root.slideOffset : 0)
    }
    opacity: (!root.entered || StatusLayout.barHidden) ? 0 : 1
    Behavior on opacity {
        NumberAnimation {
            duration: ShellMotion.fade()
            easing.type: Easing.BezierSpline
            easing.bezierCurve: ShellMotion.effectsCurve
        }
    }

    readonly property real notchZoneLeft:  root.themeMargin + menuBarItem.width
    readonly property real notchZoneRight: root.width - root.themeMargin - statusAreaItem.width

    Rectangle {
        anchors.fill: parent
        visible: ShellConfig.options.topbar.background === "solid"
        radius: root.radius
        color: Theme.isLight ? Qt.rgba(0.95, 0.95, 0.97, root.bgOpacity) : Qt.rgba(0.11, 0.11, 0.12, root.bgOpacity)
    }

    Loader {
        anchors.fill: parent
        active: ShellConfig.options.topbar.background === "glass"
        opacity: root.bgOpacity
        sourceComponent: BoxGlass { radius: root.radius }
    }

    RowLayout {
        visible: !root.vertical
        anchors.fill:        parent
        anchors.leftMargin:  root.themeMargin
        anchors.rightMargin: root.themeMargin

        opacity: NotchState.expanded ? 0 : 1
        enabled: !NotchState.expanded
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Item {
            id: menuBarItem
            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
            Layout.maximumWidth: root.width * 0.42
            implicitWidth:  Math.min(menuBarContent.implicitWidth, Layout.maximumWidth)
            implicitHeight: menuBarContent.implicitHeight
            clip: true

            MenuBar {
                id: menuBarContent
                anchors.fill: parent
                appleActive: root.appleMenuOpened
                onAppleClicked: root.toggleAppleMenu()
            }
        }

        Item {
            Layout.fillWidth: true
        }

        Item {
            id: statusAreaItem
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth:  statusAreaContent.implicitWidth
            implicitHeight: statusAreaContent.implicitHeight

            StatusArea {
                id: statusAreaContent
                anchors.fill: parent
                hostWindow:        root.hostWindow
                notifUnreadCount:  root.notifUnreadCount
                barWidth:          root.width
                onToggleCC:        root.toggleCC()
                onToggleSpotlight: root.toggleSpotlight()
                onToggleAI:        root.toggleAI()
                onToggleNotifCenter: root.toggleNotifCenter()
                onToggleWifi:      (x) => root.toggleWifi(x)
                onToggleBluetooth: (x) => root.toggleBluetooth(x)
                onToggleBattery:    (x) => root.toggleBattery(x)
                onToggleVolume:    (x) => root.toggleVolume(x)
                onToggleDisplay:   (x) => root.toggleDisplay(x)
                onToggleMirror:    (x) => root.toggleMirror(x)
            }
        }
    }

    ColumnLayout {
        visible: root.vertical
        anchors.fill: parent
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 12

        Item {
            Layout.alignment: Qt.AlignHCenter
            width: 22
            height: 22

            Image {
                anchors.centerIn: parent
                width: 17
                height: 17
                source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/pngs/linux-logo.png")
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                opacity: root.appleMenuOpened ? 0.7 : 1.0
                layer.enabled: true
                layer.effect: MultiEffect {
                    brightness: 1.0
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleAppleMenu()
            }
        }

        GlobalMenuBar {
            vertical: true
            Layout.alignment: Qt.AlignHCenter
        }

        Item { Layout.fillHeight: true }

        Rectangle {
            id: _vNotchPill
            visible: StatusLayout.notchVerticalInBar && ShellConfig.options.topbar.notchVisible
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 22
            Layout.preferredHeight: 80
            radius: 11
            color: "#0A0A0A"

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: NotchState.setHovered(true)
                onExited:  NotchState.setHovered(false)
                onClicked: NotchState.toggleExpanded()
            }
        }

        Item { Layout.fillHeight: true }

        StatusArea {
            visible: root.vertical
            vertical: true
            Layout.alignment: Qt.AlignHCenter
            hostWindow:        root.hostWindow
            notifUnreadCount:  root.notifUnreadCount
            barWidth:          root.height
            onToggleCC:        root.toggleCC()
            onToggleSpotlight: root.toggleSpotlight()
            onToggleAI:        root.toggleAI()
            onToggleNotifCenter: root.toggleNotifCenter()
            onToggleWifi:      (x) => root.toggleWifi(x)
            onToggleBluetooth: (x) => root.toggleBluetooth(x)
            onToggleBattery:   (x) => root.toggleBattery(x)
            onToggleVolume:    (x) => root.toggleVolume(x)
            onToggleDisplay:   (x) => root.toggleDisplay(x)
            onToggleMirror:    (x) => root.toggleMirror(x)
        }
    }
}
