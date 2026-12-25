pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    reloadableId: "keyboardState"

    readonly property string inputLuaPath: Quickshell.env("HOME") + "/.config/hypr/hyprlua/input.lua"

    readonly property var layoutOptions: [
        { id: "us",  variant: "",   label: "Américain (US)" },
        { id: "fr",  variant: "",   label: "Français" },
        { id: "ca",  variant: "fr", label: "Français (Canada)" },
        { id: "de",  variant: "",   label: "Allemand" },
        { id: "ru",  variant: "",   label: "Russe" },
        { id: "pt",  variant: "",   label: "Portugais" },
        { id: "jp",  variant: "",   label: "Japonais" },
        { id: "cn",  variant: "",   label: "Chinois" },
        { id: "kr",  variant: "",   label: "Coréen" },
        { id: "ara", variant: "",   label: "Arabe" },
        { id: "no",  variant: "",   label: "Norvégien" }
    ]

    readonly property string selectedLayout: ShellConfig.options.general.keyboardLayout

    function _optionFor(id) {
        for (var i = 0; i < root.layoutOptions.length; i++) {
            if (root.layoutOptions[i].id === id) return root.layoutOptions[i]
        }
        return null
    }

    function _isKnownLayout(id) {
        return root._optionFor(id) !== null
    }

    function _normalizeSelection() {
        if (ShellConfig.options.general.keyboardLayout === "fr-ca")
            ShellConfig.options.general.keyboardLayout = "ca"
    }

    Process {
        id: _applyProc
    }

    FileView {
        id: _luaFileView
        path: root.inputLuaPath
        printErrors: false
        onLoaded: {
            root._normalizeSelection()
            if (!root._isKnownLayout(root.selectedLayout)) {
                var m = _luaFileView.text().match(/kb_layout\s*=\s*"([^"]*)"/)
                ShellConfig.options.general.keyboardLayout = (m && root._isKnownLayout(m[1])) ? m[1] : "us"
            }
            root._applyNow()
        }
        onLoadFailed: {
            root._normalizeSelection()
            if (!root._isKnownLayout(root.selectedLayout))
                ShellConfig.options.general.keyboardLayout = "us"
            root._applyNow()
        }
    }

    function apply() {
        root._normalizeSelection()
        if (!root._isKnownLayout(root.selectedLayout))
            ShellConfig.options.general.keyboardLayout = "us"
        root._applyNow()
        root._writeLua(root.selectedLayout)
    }

    function _applyNow() {
        var opt = root._optionFor(root.selectedLayout)
        if (!opt) return
        var lua = 'hl.config({ input = { kb_layout = "' + opt.id + '", kb_variant = "' + opt.variant + '" } })'
        _applyProc.command = ["hyprctl", "eval", lua]
        _applyProc.running = true
    }

    function _writeLua(layout) {
        var opt = root._optionFor(layout)
        if (!opt || !_luaFileView.loaded) return
        var text = _luaFileView.text()
        var re = /kb_layout\s*=\s*"[^"]*"/
        if (!re.test(text)) return
        var updated = text.replace(re, 'kb_layout = "' + opt.id + '"')
        var vre = /kb_variant\s*=\s*"[^"]*"/
        if (vre.test(updated)) {
            updated = updated.replace(vre, 'kb_variant = "' + opt.variant + '"')
        } else {
            updated = updated.replace(re, 'kb_layout = "' + opt.id + '",\n        kb_variant = "' + opt.variant + '"')
        }
        if (updated !== text)
            _luaFileView.setText(updated)
    }
}
