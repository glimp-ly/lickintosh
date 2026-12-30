pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    property var items: []
    readonly property var top: root.items.length > 0 ? root.items[root.items.length - 1] : null

    function set(id, title, subtitle, progress, ttlMs) {
        var list = root.items.slice()
        var entry = { id: id, title: title, subtitle: subtitle || "", progress: progress, expiresAt: Date.now() + (ttlMs || 600000) }
        var i = list.findIndex(function(e) { return e.id === id })
        if (i >= 0) list[i] = entry
        else list.push(entry)
        root.items = list
    }

    function remove(id) {
        var list = root.items.filter(function(e) { return e.id !== id })
        if (list.length !== root.items.length) root.items = list
    }

    function progressText(entry) {
        if (!entry) return ""
        return entry.progress >= 0 ? Math.round(entry.progress) + " %" : entry.subtitle
    }

    function formatSize(bytes) {
        if (bytes >= 1073741824) return (bytes / 1073741824).toFixed(1) + " Go"
        if (bytes >= 1048576) return (bytes / 1048576).toFixed(1) + " Mo"
        return Math.round(bytes / 1024) + " Ko"
    }

    IpcHandler {
        target: "activity"

        function set(id: string, title: string, progress: int): void {
            if (progress >= 100) root.set(id, title, "", 100, 3000)
            else root.set(id, title, "", progress, 600000)
        }

        function done(id: string): void {
            root.remove(id)
        }
    }

    Timer {
        interval: 1000
        running: root.items.length > 0
        repeat: true
        onTriggered: {
            var now = Date.now()
            var list = root.items.filter(function(e) { return e.expiresAt > now })
            if (list.length !== root.items.length) root.items = list
        }
    }

    Process {
        id: downloads
        command: ["sh", "-c", 'd=$(xdg-user-dir DOWNLOAD 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Downloads"; find "$d" -maxdepth 1 -type f \\( -name "*.part" -o -name "*.crdownload" -o -name "*.download" \\) -newermt "-20 seconds" -size +0c -printf "%s\\t%f\\n" 2>/dev/null']
        stdout: StdioCollector {
            onStreamFinished: {
                var seen = {}
                this.text.split("\n").forEach(function(line) {
                    var tab = line.indexOf("\t")
                    if (tab < 0) return
                    var name = line.slice(tab + 1)
                    var id = "download:" + name
                    seen[id] = true
                    root.set(id, name.replace(/\.(part|crdownload|download)$/, ""), root.formatSize(Number(line.slice(0, tab))), -1, 8000)
                })
                root.items.forEach(function(e) {
                    if (e.id.indexOf("download:") === 0 && !seen[e.id]) root.remove(e.id)
                })
            }
        }
    }

    Timer {
        interval: 3000
        running: !GameMode.enabled
        repeat: true
        onTriggered: if (!downloads.running) downloads.running = true
    }
}
