import QtQuick
import QtQuick.Layouts
import QtQuick.VectorImage
import QtQuick.Effects
import Quickshell.Services.Notifications
import Quickshell
import qs.services
import qs.components.glass
import qs.ui.topbar.menubar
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

    readonly property alias notchExpandedPanel: notchPill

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


    readonly property real notchZoneLeft:  root.themeMargin + menuBarItem.width
    readonly property real notchZoneRight: root.width - root.themeMargin - statusAreaItem.width

    readonly property bool notchEnabled: ShellConfig.options.topbar.notchVisible && !root.vertical

    onNotchEnabledChanged: {
        if (!notchEnabled && NotchState.expanded) NotchState.toggleExpanded()
    }

    Binding {
        target: NotchState
        property: "topbarZoneWidth"
        value: root.notchZoneRight - root.notchZoneLeft
    }

    Connections {
        target: root.notifServer
        function onNotification(notification) {
            if (NotifService.dndEnabled || !root.notchEnabled) return
            NotchState.notifyIncoming(notification.appName, notification.summary, notification.appIcon)
        }
    }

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
        Behavior on opacity { NumberAnimation { duration: ShellMotion.effects(0.9); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.effectsCurve } }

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

    readonly property bool notchIdle:      NotchState.visualState === "idle"
    readonly property bool notchPeek:      NotchState.visualState === "peek"
    readonly property bool notchExpanded:  NotchState.expanded
    readonly property bool notchDashboard: root.notchExpanded && (NotchState.forceDashboard || !NotchState.hasUrgentActivity)

    readonly property real _maxCollapsedWidth: Math.max(96, root.notchZoneRight - root.notchZoneLeft - 16)
    readonly property real _pillContentWidth: (notchPillLoader.item && notchPillLoader.item.implicitWidth > 0)
                                              ? (notchPillLoader.item.implicitWidth + 8)
                                              : 120
    readonly property real notchTargetWidth: root.notchDashboard ? Math.min(1200, root.width - 2 * root.themeMargin)
                                            : root.notchExpanded   ? 440
                                            : root.notchPeek       ? Math.min(260, root._maxCollapsedWidth)
                                            : Math.min(root._maxCollapsedWidth, Math.max(96, root._pillContentWidth))
    readonly property real notchTargetHeight: root.notchDashboard ? 270
                                             : root.notchExpanded   ? 300
                                             : root.notchPeek       ? 40
                                                                     : 30

    property real expandedWidth: 1200
    property real expandedHeight: 270

    Binding { target: root; property: "expandedWidth";  value: root.notchTargetWidth;  when: root.notchExpanded }
    Binding { target: root; property: "expandedHeight"; value: root.notchTargetHeight; when: root.notchExpanded }

    readonly property real notchTargetRadius: root.notchExpanded ? 26
                                             : root.notchPeek     ? 20
                                                                   : 15

    Rectangle {
        id: notchPill
        visible: root.notchEnabled
        readonly property real _leftClamp:  root.notchExpanded
                                            ? (notchPill.width / 2 + root.themeMargin)
                                            : (root.notchZoneLeft + notchPill.width / 2 + 4)
        readonly property real _rightClamp: root.notchExpanded
                                            ? (root.width - notchPill.width / 2 - root.themeMargin)
                                            : (root.notchZoneRight - notchPill.width / 2 - 4)
        readonly property real notchCenterX: _leftClamp <= _rightClamp
                                             ? Math.max(_leftClamp, Math.min(root.width / 2, _rightClamp))
                                             : (root.notchZoneLeft + root.notchZoneRight) / 2
        x: notchCenterX - width / 2
        y: StatusLayout.isBottomBar
           ? (root.height - height - (root.themeHeight - 30) / 2 - (root.notchExpanded ? 0 : 2))
           : ((root.themeHeight - 30) / 2 + (root.notchExpanded ? 0 : 2))
        width:  root.notchTargetWidth
        height: root.notchTargetHeight
        radius: root.notchTargetRadius
        color:  "#0A0A0A"
        clip:   true

        Behavior on y      { NumberAnimation { duration: ShellMotion.spatial(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.spatialCurve } }
        Behavior on width  { NumberAnimation { duration: ShellMotion.spatial(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.spatialCurve } }
        Behavior on height { NumberAnimation { duration: ShellMotion.spatial(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.spatialCurve } }
        Behavior on radius { NumberAnimation { duration: ShellMotion.spatial(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.spatialCurve } }

        FadeLoader {
            id: notchPillLoader
            anchors.fill: parent
            anchors.margins: 4
            shouldBeActive: !root.notchExpanded
            fadeDuration: ShellMotion.effects()
            fadeCurve: ShellMotion.effectsCurve
            enterDelay: ShellMotion.spatial(0.4)
            sourceComponent: NotchPill {
                peek: root.notchPeek
                monitorName: root.hostWindow && root.hostWindow.screen ? root.hostWindow.screen.name : ""
            }
        }

        FadeLoader {
            width: root.expandedWidth - 32
            height: root.expandedHeight - 32
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 16
            shouldBeActive: root.notchExpanded
            fadeDuration: ShellMotion.effects()
            fadeCurve: ShellMotion.effectsCurve
            enterDelay: ShellMotion.spatial(0.3)
            sourceComponent: NotchExpandedContent {}
        }
    }

    component FadeLoader: Loader {
        id: fl
        property bool shouldBeActive: false
        property int fadeDuration: ShellMotion.effects()
        property int enterDelay: 0
        property var fadeCurve: [0.34, 0.8, 0.34, 1, 1, 1]

        active: false
        opacity: 0

        states: State {
            name: "active"
            when: fl.shouldBeActive
            PropertyChanges { fl.opacity: 1; fl.active: true }
        }

        transitions: [
            Transition {
                from: ""; to: "active"
                SequentialAnimation {
                    PropertyAction { property: "active" }
                    NumberAnimation { property: "opacity"; from: 0; to: 0; duration: fl.enterDelay }
                    NumberAnimation { property: "opacity"; duration: fl.fadeDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: fl.fadeCurve }
                }
            },
            Transition {
                from: "active"; to: ""
                SequentialAnimation {
                    NumberAnimation { property: "opacity"; duration: fl.fadeDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: fl.fadeCurve }
                    PropertyAction { property: "active" }
                }
            }
        ]
    }
}
