pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    readonly property var items: ShellConfig.options.shortcuts.items
    readonly property var keyPattern: /^[A-Za-z0-9_]+( \+ [A-Za-z0-9_]+)*$/
    property var boundKeys: []

    function validKeys(keys) {
        var k = String(keys || "").trim()
        return k === "" || root.keyPattern.test(k)
    }

    function escapeLua(s) {
        return String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, " ")
    }

    function bindOne(keys, command) {
        var k = String(keys || "").trim()
        if (k === "" || !root.keyPattern.test(k)) return
        var lua = "hl.bind(\"" + root.escapeLua(k) + "\", hl.dsp.exec_cmd(\"" + root.escapeLua(command) + "\"))"
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }

    function unbindOne(keys) {
        var k = String(keys || "").trim()
        if (k === "" || !root.keyPattern.test(k)) return
        var lua = "hl.unbind(\"" + root.escapeLua(k) + "\")"
        Quickshell.execDetached(["hyprctl", "eval", lua])
    }

    function applyBinds() {
        var prev = root.boundKeys.slice()
        for (var p = 0; p < prev.length; p++) root.unbindOne(prev[p])
        var next = []
        var list = root.items
        for (var i = 0; i < list.length; i++) {
            var it = list[i]
            if (!it || !it.command || !it.keys || String(it.keys).trim() === "") continue
            var k = String(it.keys).trim()
            if (!root.keyPattern.test(k)) continue
            root.bindOne(k, it.command)
            next.push(k)
        }
        root.boundKeys = next
    }

    function add(name, command, keys) {
        var n = String(name || "").trim()
        var c = String(command || "").trim()
        var k = String(keys || "").trim()
        if (n === "" || c === "") return false
        if (!root.validKeys(k)) return false
        var list = root.items.slice()
        list.push({
            id: "sc_" + Date.now() + "_" + Math.floor(Math.random() * 1000),
            name: n,
            command: c,
            keys: k
        })
        ShellConfig.options.shortcuts.items = list
        root.applyBinds()
        return true
    }

    function remove(id) {
        var list = root.items.filter(function(it) { return it.id !== id })
        ShellConfig.options.shortcuts.items = list
        root.applyBinds()
    }

    function run(id) {
        for (var i = 0; i < root.items.length; i++) {
            if (root.items[i].id === id && root.items[i].command) {
                Quickshell.execDetached(["sh", "-c", root.items[i].command])
                return
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") root.applyBinds()
        }
    }

    Connections {
        target: ShellConfig
        function onReadyChanged() {
            if (ShellConfig.ready) root.applyBinds()
        }
    }

    Component.onCompleted: {
        if (ShellConfig.ready) root.applyBinds()
    }
}
