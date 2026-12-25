pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "QuickControlDefs.js" as Defs

Singleton {
    id: root

    readonly property var table: Defs.defs(function(s) { return I18n.tr(s) })
    readonly property var ids: Object.keys(root.table)
    property var states: ({})
    property bool memoRecording: false

    readonly property bool anyPlaced: {
        var items = ShellConfig.options.controlCenter.items
        for (var i = 0; i < items.length; i++) {
            if (root.ids.indexOf(items[i].type) !== -1) return true
        }
        return StatusLayout.controlIds.length > 0
    }

    readonly property var entries: root.ids.map(function(id) {
        var c = root.table[id]
        return { id: id, title: I18n.tr(c.title), icon: c.icon, category: c.category, w: 1, h: 1, subtitle: "" }
    })

    function available(id) {
        var s = root.states[id]
        return s !== undefined && s !== "na"
    }

    function isOn(id) {
        return id === "voiceMemoWidget" ? root.memoRecording : root.states[id] === "on"
    }

    function iconOf(id) {
        return root.table[id] ? root.table[id].icon : ""
    }

    function refresh() {
        if (_status.running) return
        _status.buf = ({})
        _status.command = ["sh", "-c", Defs.statusScript(root.table)]
        _status.running = true
    }

    function activate(id) {
        var c = root.table[id]
        if (!c) return
        if (c.internal === "osk") {
            OskState.toggle()
            return
        }
        if (c.internal === "clipboard") {
            ClipboardState.toggle()
            return
        }
        if (c.internal === "monitors") {
            SettingsLauncher.open("MonitorsPage")
            return
        }
        if (c.internal === "bluetooth") {
            SettingsLauncher.open("BluetoothPage")
            return
        }
        if (c.internal === "shortcuts") {
            SettingsLauncher.open("KeybindsPage")
            return
        }
        if (c.internal === "note") {
            WidgetState.openGallery("desktop")
            return
        }
        if (c.internal === "weather") {
            WeatherState.refresh()
            Quickshell.execDetached(["sh", "-c", "command -v notify-send >/dev/null 2>&1 && notify-send \"$1\" \"$2\"", "sh", I18n.tr("Météo"), WeatherState.city + " · " + WeatherState.temp + "° " + WeatherState.condition])
            return
        }
        if (c.internal === "translate") {
            Quickshell.execDetached(["qs", "-c", "lickintosh", "ipc", "call", "spotlight", "toggle"])
            return
        }
        if (c.kind === "memo") {
            root.toggleMemo()
            return
        }
        var cmd = c.kind === "action" ? c.cmd : (root.states[id] === "on" ? c.off : c.on)
        Quickshell.execDetached(["sh", "-c", cmd])
        _after.restart()
    }

    function toggleMemo() {
        if (_memo.running) {
            _memo.signal(2)
        } else {
            _memo.command = ["sh", "-c", root.table.voiceMemoWidget.cmd]
            _memo.running = true
        }
    }

    Process {
        id: _memo
        onRunningChanged: root.memoRecording = _memo.running
    }

    Process {
        id: _status
        property var buf: ({})
        stdout: SplitParser {
            onRead: function(line) {
                var p = Defs.parseLine(line)
                if (p) _status.buf[p.id] = p.state
            }
        }
        onExited: root.states = _status.buf
    }

    Timer {
        id: _after
        interval: 800
        onTriggered: root.refresh()
    }

    Timer {
        interval: 6000
        repeat: true
        running: root.anyPlaced
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()
}
