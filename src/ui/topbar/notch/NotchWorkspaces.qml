import QtQuick
import Quickshell.Hyprland
import qs.services

Item {
    id: root

    property string monitorName: ""
    property int _rev: 0

    implicitWidth: wsRow.implicitWidth
    implicitHeight: 22

    readonly property var activeWorkspaces: {
        void root._rev
        void Hyprland.focusedWorkspace
        const raw = Hyprland.workspaces.values
        const list = []
        for (let i = 0; i < raw.length; i++) {
            const ws = raw[i]
            if (ws && ws.id > 0) list.push(ws)
        }
        list.sort(function(a, b) { return a.id - b.id })
        if (list.length === 0 && Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) {
            list.push(Hyprland.focusedWorkspace)
        }
        return list
    }

    function activateWorkspace(ws) {
        if (!ws) return
        const wsId = parseInt(ws.id, 10)
        if (!isFinite(wsId) || wsId <= 0) return
        if (Hyprland.usingLua) {
            Hyprland.dispatch('hl.dsp.focus({ workspace = "' + wsId + '" })')
        } else {
            ws.activate()
        }
    }

    function stepWorkspace(delta) {
        const list = root.activeWorkspaces
        if (list.length < 2) return
        const focused = Hyprland.focusedWorkspace
        let idx = -1
        for (let i = 0; i < list.length; i++) {
            if (focused && list[i].id === focused.id) {
                idx = i
                break
            }
        }
        if (idx < 0) return
        const nextIdx = Math.max(0, Math.min(list.length - 1, idx + delta))
        if (nextIdx !== idx) root.activateWorkspace(list[nextIdx])
    }

    Component.onCompleted: Hyprland.refreshWorkspaces()

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name
            if (n === "createworkspace" || n === "createworkspacev2"
                || n === "destroyworkspace" || n === "destroyworkspacev2"
                || n === "moveworkspace" || n === "moveworkspacev2") {
                Hyprland.refreshWorkspaces()
                root._rev++
            } else if (n === "workspace" || n === "workspacev2" || n === "urgent") {
                root._rev++
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(event) {
            if (event.angleDelta.y > 0) root.stepWorkspace(-1)
            else if (event.angleDelta.y < 0) root.stepWorkspace(1)
        }
    }

    Row {
        id: wsRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Repeater {
            model: root.activeWorkspaces

            delegate: Rectangle {
                id: wsItem
                required property var modelData

                readonly property bool isCurrent: (Hyprland.focusedWorkspace && modelData.id === Hyprland.focusedWorkspace.id)
                    || (root.monitorName !== "" && modelData.monitor && modelData.monitor.name === root.monitorName && modelData.active)
                readonly property bool isUrgent: !!modelData.urgent

                width: isCurrent
                       ? Math.max(26, wsLabel.implicitWidth + 12)
                       : Math.max(20, wsLabel.implicitWidth + 8)
                height: 20
                radius: 10
                color: isCurrent
                       ? "#FFFFFF"
                       : isUrgent
                         ? "#FF9F0A"
                         : (wsMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.11))

                Behavior on width {
                    NumberAnimation {
                        duration: ShellMotion.spatial(0.6)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: ShellMotion.spatialCurve
                    }
                }
                Behavior on color {
                    ColorAnimation {
                        duration: ShellMotion.effects(0.6)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: ShellMotion.effectsCurve
                    }
                }

                Text {
                    id: wsLabel
                    anchors.centerIn: parent
                    text: wsItem.modelData.name || String(wsItem.modelData.id)
                    textFormat: Text.PlainText
                    color: (wsItem.isCurrent || wsItem.isUrgent)
                           ? "#0A0A0A"
                           : (wsMouse.containsMouse ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.78))
                    font.pixelSize: 12
                    font.weight: wsItem.isCurrent ? Font.DemiBold : Font.Medium
                    font.family: "SF Pro Text"
                    renderType: Text.NativeRendering
                }

                MouseArea {
                    id: wsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activateWorkspace(wsItem.modelData)
                }
            }
        }
    }
}
