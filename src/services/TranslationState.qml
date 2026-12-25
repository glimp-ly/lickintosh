pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    reloadableId: "translationState"

    property bool available: false
    property bool loading: false
    property string lastResult: ""
    property string lastError: ""
    property string lastQuery: ""
    property string requested: ""
    property string requestedLang: "en"
    property string targetLang: "fr"

    Process {
        id: _detect
        running: true
        command: ["sh", "-c", "command -v trans >/dev/null 2>&1 && echo yes || echo no"]
        stdout: StdioCollector {
            onStreamFinished: root.available = text.trim() === "yes"
        }
    }

    Timer {
        id: _debounce
        interval: 400
        onTriggered: root.translate(root.requested, root.requestedLang)
    }

    function request(text, lang) {
        var t = (text || "").trim()
        var l = (lang || root.targetLang).trim()
        if (t === "" || (t === root.requested && l === root.requestedLang)) return
        root.requested = t
        root.requestedLang = l
        _debounce.restart()
    }

    function translate(text, lang) {
        if (!root.available || !text || text.trim() === "") return
        var l = (lang || root.targetLang).trim()
        var t = text.trim()
        root.loading = true
        root.lastError = ""
        root.lastQuery = t
        root.targetLang = l
        _translateProc.command = ["trans", "-b", ":" + l, t]
        _translateProc.running = true
    }

    Process {
        id: _translateProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                root.lastResult = text.trim()
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") root.lastError = text.trim()
            }
        }
    }
}
