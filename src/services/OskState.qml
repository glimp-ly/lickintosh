pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "OskLayouts.js" as L

Singleton {
    id: root

    property bool opened: false
    property int shiftMode: 0
    property string detectedKeymap: ""
    readonly property var shiftKeys: [42, 54]

    readonly property var layoutNames: Object.keys(L.byName)
    readonly property string layoutName: {
        var chosen = ShellConfig.options.osk.layout
        if (chosen !== "" && L.byName[chosen]) return chosen
        var fromHypr = L.detectFromKeymap(root.detectedKeymap)
        if (fromHypr !== "" && L.byName[fromHypr]) return fromHypr
        var auto = L.autoByXkb[KeyboardState.selectedLayout]
        return auto ? auto : L.defaultLayout
    }
    readonly property var currentLayout: L.byName[root.layoutName]

    function detectKeymap() {
        if (!_keymapProbe.running) _keymapProbe.running = true
    }

    function open() {
        root.detectKeymap()
        root.opened = true
    }

    function close() {
        root.opened = false
        root.releaseAll()
    }

    function toggle() {
        if (root.opened) root.close()
        else root.open()
    }

    function cycleLayout() {
        root.releaseAll()
        var i = root.layoutNames.indexOf(root.layoutName)
        ShellConfig.options.osk.layout = root.layoutNames[(i + 1) % root.layoutNames.length]
    }

    function press(keycode) {
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0", keycode + ":1"])
    }

    function release(keycode) {
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0", keycode + ":0"])
    }

    function releaseShiftKeys() {
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0"].concat(root.shiftKeys.map(function(k) { return k + ":0" })))
        root.shiftMode = 0
    }

    function releaseAll() {
        var codes = []
        for (var i = 0; i < 249; i++) codes.push(i + ":0")
        Quickshell.execDetached(["ydotool", "key", "--key-delay", "0"].concat(codes))
        root.shiftMode = 0
    }

    Process {
        id: _keymapProbe
        command: ["sh", "-c", "hyprctl devices -j 2>/dev/null | jq -r '.keyboards[] | select(.main == true) | .active_keymap' | head -n 1"]
        stdout: StdioCollector {
            onStreamFinished: {
                var s = text.trim()
                if (s !== "") root.detectedKeymap = s
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout") root.detectKeymap()
        }
    }

    Component.onCompleted: root.detectKeymap()

    GlobalShortcut {
        appid: "lickintosh"
        name: "osk"
        description: "Toggle on-screen keyboard"
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "osk"

        function toggle(): void {
            root.toggle()
        }
    }
}
