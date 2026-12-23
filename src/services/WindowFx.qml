pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property bool enabled: true
    property var rectProvider: null
    property int openDuration: 520
    readonly property string fxdPath: (Quickshell.env("LICKINTOSH_DATA") || (Quickshell.env("HOME") + "/.local/share/lickintosh")) + "/bin/lickintosh-fxd"
    readonly property string shaderDir: Quickshell.shellDir + "/assets/shaders/windowfx"
    property bool _running: false

    property var launches: ({})
    property var _minimizing: ({})
    property var _queue: []

    function _num(v) { return Math.round(v * 100) / 100 }

    function _later(ms, fn) {
        root._queue.push({ at: Date.now() + ms, fn: fn })
        queueTimer.start()
    }

    function _play(verb, address, rect) {
        var m = 8000
        var cmd = [verb, address, root.shaderDir + "/" + (ShellConfig.options.dockAppearance.minimizeEffect === "scale" ? "scale" : "genie") + ".vert", root.shaderDir + "/genie.frag", "24", "32", String(root.openDuration),
                   m, m, m, m, root._num(rect.x), root._num(rect.y), root._num(rect.w), root._num(rect.h)]
        fxd.write(cmd.join("\t") + "\n")
    }

    function _rect(key) {
        return root.enabled && root._running && root.rectProvider ? root.rectProvider(key) : null
    }

    function expectLaunch(key, names) {
        if (!root.enabled || key === "")
            return
        var l = Object.assign({}, root.launches)
        var stamp = Date.now()
        l[key] = { names: names.map(n => (n || "").toLowerCase()).filter(n => n.length >= 3), stamp: stamp }
        root.launches = l
        root._later(15000, function() { root._endLaunch(key, stamp) })
    }

    function _endLaunch(key, stamp) {
        if (!root.launches[key] || root.launches[key].stamp !== stamp)
            return
        var l = Object.assign({}, root.launches)
        delete l[key]
        root.launches = l
    }

    function _onOpened(f) {
        if (f.length < 3)
            return
        var appId = f[2].toLowerCase()
        if (appId === "")
            return
        for (var key in root.launches) {
            var launch = root.launches[key]
            if (!launch.names.some(n => appId.indexOf(n) !== -1 || n.indexOf(appId) !== -1))
                continue
            root._endLaunch(key, launch.stamp)
            var r = root._rect(key)
            if (r)
                root._play("fx", f[1], r)
            return
        }
    }

    function _move(address, workspace, follow) {
        Hyprland.dispatch('hl.dsp.window.move({ workspace = ' + workspace + ', window = "address:' + address + '", follow = ' + follow + ' })')
    }

    function minimize(address, key, workspaceName) {
        if (root._minimizing[address])
            return
        var target = '"' + workspaceName + '"'
        var r = root._rect(key)
        if (!r) {
            root._move(address, target, false)
            return
        }
        var token = { target: target }
        root._minimizing[address] = token
        root._play("fxr", address, r)
        root._later(root.openDuration + 300, function() {
            if (root._minimizing[address] === token)
                root._finishMinimize(address)
        })
    }

    function _finishMinimize(address) {
        var token = root._minimizing[address]
        if (!token)
            return
        delete root._minimizing[address]
        root._move(address, token.target, false)
    }

    function restore(address, key, workspaceId) {
        var r = root._rect(key)
        if (!r) {
            root._move(address, workspaceId, true)
            return
        }
        root._play("fx", address, r)
        root._later(30, function() { root._move(address, workspaceId, true) })
    }

    Timer {
        id: queueTimer
        interval: 16
        repeat: true
        onTriggered: {
            var now = Date.now()
            var due = root._queue.filter(q => q.at <= now)
            root._queue = root._queue.filter(q => q.at > now)
            due.forEach(q => q.fn())
            if (root._queue.length === 0)
                stop()
        }
    }

    Process {
        id: fxd
        command: [root.fxdPath, "--watch"]
        running: root.enabled
        stdinEnabled: true
        stdout: SplitParser {
            onRead: function(line) {
                var f = line.split("\t")
                if (f[0] === "opened")
                    root._onOpened(f)
                else if (f[0] === "finished" || f[0] === "failed")
                    root._finishMinimize(f[1])
            }
        }
        onExited: function(code) { root._running = false }
        onStarted: root._running = true
    }
}
