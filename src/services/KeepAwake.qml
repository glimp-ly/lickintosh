pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    reloadableId: "keepAwake"

    property bool applyToCompositor: true
    property bool _syncingFromConfig: false
    property bool enabled: false

    function toggle() {
        root.enabled = !root.enabled
    }

    function _restore() {
        if (!ShellConfig.ready) return
        root._syncingFromConfig = true
        root.enabled = ShellConfig.options.session.keepAwake
        root._syncingFromConfig = false
    }

    onEnabledChanged: {
        if (!root._syncingFromConfig && ShellConfig.ready)
            ShellConfig.options.session.keepAwake = root.enabled
    }

    Component.onCompleted: root._restore()

    Connections {
        target: ShellConfig
        function onReadyChanged() { root._restore() }
    }

    Connections {
        target: ShellConfig.options.session
        function onKeepAwakeChanged() { root._restore() }
    }
}
