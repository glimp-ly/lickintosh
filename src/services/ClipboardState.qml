pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property bool opened: false
    readonly property bool nativeAvailable: _bridge.status === Loader.Ready && _bridge.item !== null && _bridge.item.available
    readonly property var items: _bridge.status === Loader.Ready && _bridge.item !== null ? _bridge.item.items : []

    readonly property var sortedItems: {
        var pinned = []
        var rest = []
        var src = root.items
        for (var i = 0; i < src.length; i++) {
            if (src[i].pinned) pinned.push(src[i])
            else rest.push(src[i])
        }
        return pinned.concat(rest)
    }

    Loader {
        id: _bridge
        source: Qt.resolvedUrl("ClipboardBridge.qml")
    }

    function copyText(text) {
        if (!text || text.length === 0) return
        if (root.nativeAvailable) {
            _bridge.item.copyText(text)
        } else {
            Quickshell.execDetached(["wl-copy", text])
        }
    }

    function copyImageFile(path) {
        if (!path || path.length === 0) return
        if (root.nativeAvailable) {
            _bridge.item.copyImageFile(path)
        } else {
            Quickshell.execDetached(["sh", "-c", "command -v wl-copy >/dev/null 2>&1 && [ -s \"$1\" ] && wl-copy --type image/png < \"$1\"", "sh", path])
        }
    }

    function selectItem(id) {
        if (_bridge.item) _bridge.item.selectItem(id)
    }

    function togglePin(id) {
        if (_bridge.item) _bridge.item.togglePin(id)
    }

    function removeItem(id) {
        if (_bridge.item) _bridge.item.removeItem(id)
    }

    function clearUnpinned() {
        if (_bridge.item) _bridge.item.clearUnpinned()
    }

    function clearAll() {
        if (_bridge.item) _bridge.item.clearAll()
    }

    function toggle() {
        LauncherState.openClipboard()
    }

    GlobalShortcut {
        appid: "lickintosh"
        name: "clipboard"
        description: "Toggle clipboard history"
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            root.toggle()
        }
    }
}
