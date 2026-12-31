import QtQuick
import qs.services
import qs.ui.topbar.statusarea.notifcenter

Item {
    id: root

    property bool hostActive: true
    property bool inBar: false
    property real zoneLeft: 0
    property real zoneRight: root.width
    property string edge: "top"
    property real topOffset: 3
    property real themeMargin: 20
    property var notifServer: null

    readonly property alias pill: notchPill
    readonly property bool sideEdge: root.edge === "left" || root.edge === "right"
    readonly property real edgeMinPad: root.inBar ? 0 : 8
    readonly property bool notchEnabled: ShellConfig.options.topbar.notchVisible && root.hostActive

    onNotchEnabledChanged: {
        if (!root.notchEnabled && NotchState.expanded) NotchState.toggleExpanded()
    }

    Binding {
        target: NotchState
        property: "topbarZoneWidth"
        value: root.sideEdge ? (root.width - 2 * root.themeMargin) : (root.zoneRight - root.zoneLeft)
        when: root.hostActive
    }

    Binding {
        target: NotchState
        property: "verticalPanel"
        value: root.sideEdge
        when: root.hostActive
    }

    Connections {
        target: root.notifServer
        function onNotification(notification) {
            if ((NotifService.dndEnabled && !NotifService.focusAllows(notification)) || !root.notchEnabled) return
            NotchState.notifyIncoming(notification.appName, notification.summary, notification.appIcon)
        }
    }

    readonly property bool notchIdle:      NotchState.visualState === "idle"
    readonly property bool notchPeek:      NotchState.visualState === "peek"
    readonly property bool notchExpanded:  NotchState.expanded
    readonly property bool notchIdleShape: !root.notchExpanded && !root.notchPeek
    readonly property bool notchDashboard: root.notchExpanded && !NotchState.hasUrgentActivity && NotchState.primaryKind !== "transfer"

    readonly property real notchTargetWidth: root.notchDashboard ? (root.sideEdge ? Math.min(320, root.width - root.topOffset - 16) : Math.min(1200, root.width - 2 * root.themeMargin))
                                           : root.notchExpanded  ? (root.sideEdge ? 300 : 440)
                                           : root.notchPeek      ? Math.min(260, root.sideEdge ? (root.width - root.topOffset - 16) : (root.zoneRight - root.zoneLeft - 24))
                                           : NotchState.primaryKind === "media" || NotchState.primaryKind === "transfer" ? 156
                                                                                : 130
    readonly property real notchTargetHeight: root.notchDashboard ? (root.sideEdge ? Math.min(720, root.height - 2 * Math.max(8, root.edgeMinPad)) : 270)
                                            : root.notchExpanded  ? (root.sideEdge ? Math.min(440, root.height - 2 * Math.max(8, root.edgeMinPad)) : 300)
                                            : root.notchPeek      ? 40
                                                                  : 26

    property real expandedWidth: 1200
    property real expandedHeight: 270

    Binding { target: root; property: "expandedWidth";  value: root.notchTargetWidth;  when: root.notchExpanded }
    Binding { target: root; property: "expandedHeight"; value: root.notchTargetHeight; when: root.notchExpanded }

    readonly property real notchTargetRadius: root.notchExpanded ? 26
                                            : root.notchPeek     ? 20
                                                                 : 13

    Rectangle {
        id: notchPill
        visible: root.notchEnabled
        readonly property real _safeHalfWidth: 65
        readonly property real notchCenterX: Math.max(root.zoneLeft + _safeHalfWidth,
                                                      Math.min(root.width / 2, root.zoneRight - _safeHalfWidth))
        x: {
            var raw = root.edge === "left"  ? root.topOffset
                    : root.edge === "right" ? (root.width - width - root.topOffset)
                    : (notchCenterX - width / 2)
            return Math.max(8, Math.min(raw, Math.max(8, root.width - width - 8)))
        }
        y: {
            var raw = root.edge === "bottom" ? (root.height - height - root.topOffset)
                    : (root.sideEdge && StatusLayout.notchVerticalInBar && StatusLayout.verticalNotchCenter > 0) ? (StatusLayout.verticalNotchCenter - height / 2)
                    : root.sideEdge          ? ((root.height - height) / 2)
                    : root.topOffset
            return Math.max(root.edgeMinPad, Math.min(raw, Math.max(root.edgeMinPad, root.height - height - root.edgeMinPad)))
        }
        readonly property bool upright: root.sideEdge && !root.notchExpanded
        width:  upright ? root.notchTargetHeight : root.notchTargetWidth
        height: upright ? Math.min(root.notchTargetWidth, root.height - 2 * root.edgeMinPad) : root.notchTargetHeight
        radius: root.notchTargetRadius
        color:  "#0A0A0A"
        clip:   true

        Behavior on width  { NumberAnimation { duration: ShellMotion.spatial(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.spatialCurve } }
        Behavior on height { NumberAnimation { duration: ShellMotion.spatial(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.spatialCurve } }
        Behavior on radius { NumberAnimation { duration: ShellMotion.spatial(); easing.type: Easing.BezierSpline; easing.bezierCurve: ShellMotion.spatialCurve } }

        FadeLoader {
            anchors.centerIn: parent
            width: (root.sideEdge ? parent.height : parent.width) - 8
            height: (root.sideEdge ? parent.width : parent.height) - 8
            rotation: root.edge === "left" ? -90 : root.edge === "right" ? 90 : 0
            shouldBeActive: !root.notchExpanded
            fadeDuration: ShellMotion.effects()
            fadeCurve: ShellMotion.effectsCurve
            enterDelay: ShellMotion.spatial(0.4)
            sourceComponent: NotchPill { peek: root.notchPeek }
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

        MouseArea {
            anchors.fill: parent
            enabled: !root.notchExpanded
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: NotchState.setHovered(true)
            onExited:  NotchState.setHovered(false)
            onClicked: NotchState.toggleExpanded()
        }
    }

    component FadeLoader: Loader {
        id: fl
        property bool shouldBeActive: false
        property int fadeDuration: 200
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
