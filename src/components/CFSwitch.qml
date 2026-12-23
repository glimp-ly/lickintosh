import Quickshell
import QtQuick
import QtQuick.Controls
import qs.services

Switch {
    id: control
    text: ""

    property int switchHeight: 22
    property int switchWidth: 54
    readonly property real knobInset: Math.max(2, control.switchHeight * 0.085)
    readonly property real knobH0: control.switchHeight - 2 * control.knobInset
    readonly property real knobW0: Math.round(control.knobH0 * 1.6)

    indicator: Rectangle {
        id: bg
        implicitWidth: control.switchWidth
        implicitHeight: control.switchHeight
        x: control.leftPadding
        y: parent.height / 2 - height / 2
        radius: 999
        color: Theme.themed(control) ? (control.checked ? Theme.accent : Theme.controlTrack) : (control.checked ? "#1C7AFF" : "#20000000")
        Behavior on color {
            ColorAnimation {
                duration: ShellMotion.effects()
                easing.type: Easing.BezierSpline
                easing.bezierCurve: ShellMotion.effectsCurve
            }
        }

        Rectangle {
            id: handle
            anchors.verticalCenter: parent.verticalCenter
            x: control.checked ? bg.width - width - control.knobInset : control.knobInset
            width: control.knobW0 + (control.down ? control.switchHeight * 0.14 : 0)
            height: control.knobH0 + (control.down ? control.switchHeight * 0.07 : 0)
            radius: 999
            color: control.down ? "#e6e6e6" : "#ffffff"
            border.width: 1
            border.color: control.down ? Qt.rgba(1, 1, 1, 0.9) : Qt.rgba(0, 0, 0, 0.08)

            Behavior on x {
                NumberAnimation {
                    duration: ShellMotion.spatial(0.6)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: ShellMotion.spatialCurve
                }
            }
            Behavior on width {
                NumberAnimation {
                    duration: ShellMotion.spatial(0.6)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: ShellMotion.spatialCurve
                }
            }
            Behavior on height {
                NumberAnimation {
                    duration: ShellMotion.spatial(0.6)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: ShellMotion.spatialCurve
                }
            }
        }
    }
}
