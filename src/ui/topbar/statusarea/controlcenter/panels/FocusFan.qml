pragma ComponentBehavior: Bound

import QtQuick
import qs.components
import qs.services
import qs.ui.topbar.statusarea.notifcenter

Item {
    id: fan

    property bool open: false
    property Item glassBackdrop: null

    readonly property real pillW: 270
    readonly property real pillH: 40
    readonly property real gap: 6
    readonly property var modes: Object.keys(NotifService.focusNames).concat(["off"])
    readonly property real contentH: 32 + fan.modes.length * (fan.pillH + fan.gap) + 8

    property real prog: fan.open ? 1 : 0
    Behavior on prog { NumberAnimation { duration: ShellMotion.spatial(1.2); easing.type: Easing.OutCubic } }

    visible: fan.prog > 0.01
    opacity: fan.prog

    CFText {
        x: (fan.width - fan.pillW) / 2 + 6
        y: 6
        text: I18n.tr("Concentration")
        font.pixelSize: 13
        font.weight: Font.Bold
        color: Theme.ink(parent, true)
    }

    Repeater {
        model: fan.modes

        delegate: ThemePill {
            id: pill
            required property string modelData
            required property int index
            x: (fan.width - fan.pillW) / 2
            y: 32 + pill.index * (fan.pillH + fan.gap) * fan.prog
            width: fan.pillW
            height: fan.pillH
            glassBackdrop: fan.glassBackdrop
            label: pill.modelData === "off" ? I18n.tr("Désactivé") : NotifService.focusNames[pill.modelData]
            picked: pill.modelData === "off" ? !NotifService.dndEnabled : NotifService.dndEnabled && ShellConfig.options.focus.mode === pill.modelData
            onActivated: {
                if (pill.modelData !== "off") ShellConfig.options.focus.mode = pill.modelData
                NotifService.dndEnabled = pill.modelData !== "off"
            }
        }
    }
}
