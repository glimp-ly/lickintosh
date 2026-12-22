pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    property bool active: false
    property string mode: "region"
    property string kind: "photo"
    property int delay: 0
    property bool copyToClipboard: true
    property bool recordMic: false
    property bool recording: false
    property bool thumbVisible: false
    property string lastPath: ""

    readonly property string picturesDir: Quickshell.env("HOME") + "/Pictures/Screenshots"
    readonly property string videosDir: Quickshell.env("HOME") + "/Videos/Recordings"

    function stamp() {
        return Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss")
    }

    function newPhotoPath() {
        return root.picturesDir + "/" + root.stamp() + ".png"
    }

    function open(mode) {
        if (root.recording) {
            root.stopRecording()
            return
        }
        if (mode === "region" || mode === "window" || mode === "screen") root.mode = mode
        root.thumbVisible = false
        Quickshell.execDetached(["mkdir", "-p", root.picturesDir, root.videosDir])
        root.active = true
    }

    function close() {
        root.active = false
    }

    function finishPhoto(path) {
        root.lastPath = path
        if (root.copyToClipboard) {
            Quickshell.execDetached(["sh", "-c", "command -v wl-copy >/dev/null 2>&1 && wl-copy --type image/png < \"$1\"", "sh", path])
        }
        root.thumbVisible = true
    }

    function startRecording(outputName, geometry) {
        if (root.recording) return
        var file = root.videosDir + "/" + root.stamp() + ".mp4"
        var cmd = ["wf-recorder", "-f", file]
        if (geometry !== "") cmd = cmd.concat(["-g", geometry])
        else if (outputName !== "") cmd = cmd.concat(["-o", outputName])
        if (root.recordMic) cmd.push("-a")
        root.lastPath = file
        _rec.command = cmd
        _rec.running = true
    }

    function stopRecording() {
        if (_rec.running) _rec.signal(2)
    }

    Process {
        id: _rec
        onRunningChanged: root.recording = _rec.running
        stderr: SplitParser {
            onRead: function(line) { console.warn("wf-recorder: " + line) }
        }
    }

    GlobalShortcut {
        appid: "lickintosh"
        name: "screenshot"
        description: "Screenshot selection"
        onPressed: root.open("region")
    }

    GlobalShortcut {
        appid: "lickintosh"
        name: "screenshot-screen"
        description: "Screenshot entire screen"
        onPressed: root.open("screen")
    }

    GlobalShortcut {
        appid: "lickintosh"
        name: "screenshot-window"
        description: "Screenshot window"
        onPressed: root.open("window")
    }

    IpcHandler {
        target: "screenshot"

        function open(mode: string): void {
            root.open(mode)
        }

        function stop(): void {
            root.stopRecording()
        }
    }
}
