import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import qs.services
import qs.components.glass
import qs.ui.desktop

Scope {
    id: dockRoot

    readonly property int  _rawBaseIconSize: Math.round(ShellConfig.options.dockAppearance.iconSize * ShellConfig.options.dockAppearance.iconScale)
    readonly property int  _estimatedSlotCount: dockRoot.pinnedApps.length + dockRoot.groupedClients.length + dockRoot.pinnedFiles.length + 3
    readonly property int  _screenShortSpan: Quickshell.screens.length > 0 ? Quickshell.screens[0].height : 768
    readonly property int  baseIconSize: dockRoot.isVertical
        ? Math.min(dockRoot._rawBaseIconSize, Math.max(26, Math.floor((dockRoot._screenShortSpan - 110) / Math.max(1, dockRoot._estimatedSlotCount) - dockRoot.iconSpacing)))
        : dockRoot._rawBaseIconSize
    readonly property int  dockPadH:     14
    readonly property int  dockPadV:     10
    readonly property int  dockHeight:   baseIconSize + dockPadV * 2 + 12
    readonly property int  dockRadius:   20
    readonly property int  iconSpacing:  8
    readonly property real magScale1:    ShellConfig.options.dockAppearance.magnificationEnabled ? ShellConfig.options.dockAppearance.magnification : 1.0
    readonly property real magScale2:    ShellConfig.options.dockAppearance.magnificationEnabled ? (1.0 + (ShellConfig.options.dockAppearance.magnification - 1.0) * 0.5) : 1.0
    readonly property real magScale3:    ShellConfig.options.dockAppearance.magnificationEnabled ? (1.0 + (ShellConfig.options.dockAppearance.magnification - 1.0) * 0.16) : 1.0
    readonly property int  hoverRegionH: 4
    readonly property string dockPosition: ShellConfig.options.dockAppearance.position || "bottom"
    onDockPositionChanged: {
        _dockWinLoader.active = false
        Qt.callLater(function() { _dockWinLoader.active = true })
    }
    readonly property bool isVertical:   dockPosition === "left" || dockPosition === "right"
    readonly property bool isTop:        dockPosition === "top"
    readonly property bool isLeft:       dockPosition === "left"
    readonly property bool isRight:      dockPosition === "right"
    readonly property bool isBottom:     !isVertical && !isTop

    property bool pinned:         !ShellConfig.options.dockAppearance.hoverToReveal
    property var  clientList:     []
    property var  _icons:         []
    property var  dockWindow:     null
    property string _clientsSignature: ""
    property bool fullscreenActive: false
    property var  cycleIndex:     ({})
    property string tooltipText:    ""
    property real   tooltipCenterX: 0
    property real   tooltipCenterY: 0
    property bool   tooltipVisible: false

    property bool   menuVisible:    false
    property string stackPath:      ""
    property string stackView:      "auto"
    property real   stackX:         0
    property real   stackY:         0
    property string menuMode:       "app"
    property real   menuX:          0
    property real   menuY:          0
    property string menuAppName:    ""
    property string menuGroupKey:   ""
    property bool   menuIsPinned:   false
    property var    menuInstances:  []
    property string menuIconPath:   ""

    property bool   submenuVisible: false
    property string submenuKind:    ""
    property real   submenuX:       0
    property real   submenuY:       0

    property int  dragListId:       0
    property int  dragFromIndex:    -1
    property int  dragToIndex:      -1
    property bool reorderDragActive: false

    property var pinnedFiles: []

    property var pinnedApps: [
        { name: "Launchpad", cmd: "__launchpad__", icon: "", iconPath: "", autostart: false },
        { name: "Finder",   cmd: "dolphin",   icon: "system-file-manager", iconPath: "", autostart: false },
        { name: "Terminal", cmd: "kitty",      icon: "kitty",               iconPath: "", autostart: false },
        { name: "Browser",  cmd: "brave",      icon: "brave-browser",      iconPath: "", autostart: false },
        { name: "Settings", cmd: "__settings-app__", icon: "preferences-system", iconPath: "", autostart: false }
    ]

    readonly property string _stateDir:  "$HOME/.config/lickintosh/dock"
    readonly property string _statePath: dockRoot._stateDir + "/dock-state.json"
    property bool _stateLoaded: false
    property bool _launchpadSeeded: false

    onPinnedAppsChanged: {
        if (!dockRoot._stateLoaded) return
        dockRoot.saveState()
        dockRoot._syncAutostartFile()
    }

    onPinnedFilesChanged: {
        if (!dockRoot._stateLoaded) return
        dockRoot.saveState()
    }

    function saveState() {
        var data    = JSON.stringify({ pinnedApps: dockRoot.pinnedApps, pinnedFiles: dockRoot.pinnedFiles, launchpadSeeded: true })
        var escaped = data.replace(/'/g, "'\\''")
        _stateSave.command = ["sh", "-c",
            "mkdir -p " + dockRoot._stateDir + " && printf '%s' '" + escaped + "' > " + dockRoot._statePath]
        _stateSave.running = true
    }

    function iconRectFor(appId) {
        var id = (appId || "").toLowerCase()
        var win = dockRoot.dockWindow
        if (id === "" || !win)
            return null
        var best = null
        for (var i = 0; i < dockRoot._icons.length; i++) {
            var ic = dockRoot._icons[i]
            var k = ((ic.groupKey || "") + "").toLowerCase()
            var c = ((ic.appCmd || "") + "").toLowerCase()
            var hit = (k !== "" && (k === id || k.indexOf(id) !== -1 || id.indexOf(k) !== -1))
                   || (c !== "" && (c === id || c.indexOf(id) !== -1 || id.indexOf(c) !== -1))
            if (hit) { best = ic; break }
        }
        if (!best) return null
        var p = best.mapToItem(null, 0, 0)
        var x = p.x + (dockRoot.isRight ? win.screen.width - win.width : 0)
        var y = p.y + (dockRoot.isBottom ? win.screen.height - win.height : 0)
        x = Math.max(0, Math.min(x, win.screen.width - best.width))
        y = Math.max(0, Math.min(y, win.screen.height - best.height))
        return { x: x, y: y, w: best.width, h: best.height, output: win.screen.name }
    }

    function dockFallbackRect() {
        var win = dockRoot.dockWindow
        if (!win) return null
        var x = dockRoot.isLeft ? 0 : (dockRoot.isRight ? win.screen.width - dockRoot.dockHeight : win.screen.width / 2 - 24)
        var y = dockRoot.isTop ? 0 : (dockRoot.isBottom ? win.screen.height - dockRoot.dockHeight : win.screen.height / 2 - 24)
        return { x: x, y: y, w: 48, h: 48, output: win.screen.name }
    }

    function resolveIcon(appId) {
        return IconResolver.forAppId(appId)
    }

    function _isThemeName(s) {
        return !!s && s.charAt(0) !== "/" && s.indexOf("image://") !== 0
    }

    function pinnedIconFor(entry) {
        if (dockRoot.pinnedKey(entry) === "launchpad")
            return Qt.resolvedUrl("file://" + Quickshell.shellDir + "/assets/pngs/launchpad.png")
        if (dockRoot.pinnedKey(entry) === "settings-app")
            return TintedIcons.path("gnome-settings") || Qt.resolvedUrl("file://" + Quickshell.env("HOME") + "/.icons/" + Theme.iconTheme + "/apps/scalable/preferences-system.svg")
        if (dockRoot._isThemeName(entry.icon)) {
            var byName = IconResolver.byName(entry.icon)
            if (byName !== "") return byName
        }
        var de = entry.cmd ? DesktopEntries.heuristicLookup(entry.cmd) : null
        var live = IconResolver.forApp(de)
        if (live !== "") return live
        if (entry.iconPath) return IconResolver.retheme(entry.iconPath)
        return IconResolver.generic()
    }

    function _findDesktopEntry(name) {
        var entries = DesktopEntries.applications.values
        var lower   = name.toLowerCase()
        for (var i = 0; i < entries.length; i++) {
            if (entries[i].name && entries[i].name.toLowerCase() === lower) return entries[i]
        }
        var firstWord = lower.split(/\s/)[0]
        for (var j = 0; j < entries.length; j++) {
            if (entries[j].name && entries[j].name.toLowerCase() === firstWord) return entries[j]
        }
        var seg = lower.split(/\s[—–-]\s/)[0].trim()
        for (var k = 0; k < entries.length; k++) {
            if (entries[k].name && entries[k].name.toLowerCase() === seg) return entries[k]
        }
        for (var m = 0; m < entries.length; m++) {
            if (entries[m].name && entries[m].name.toLowerCase().indexOf(firstWord) === 0) return entries[m]
        }
        return null
    }

    function ownWindowId(c) {
        if ((c.cls || "").toLowerCase() !== "org.quickshell") return ""
        var t = c.title || ""
        if (t === I18n.tr("Installateur Lickintosh")) return "installer-app"
        if (t === I18n.tr("Réglages")) return "settings-app"
        return ""
    }

    function ownWindowName(id) {
        if (id === "installer-app") return I18n.tr("Installateur Lickintosh")
        if (id === "settings-app") return I18n.tr("Réglages")
        return ""
    }

    function resolveAppId(c) {
        var own = dockRoot.ownWindowId(c)
        if (own !== "") return own
        var cls    = c.cls          || ""
        var icls   = c.initialClass || ""
        var ititle = c.initialTitle || ""
        var clsLow = cls.toLowerCase()
        var electronLike = (clsLow === "electron" ||
                            icls.toLowerCase() === "electron" ||
                            clsLow.indexOf("electron") === 0)
        if (!electronLike)
            return icls !== "" ? icls : cls
        if (ititle && ititle !== "") {
            var entry = dockRoot._findDesktopEntry(ititle)
            if (entry && entry.name) return entry.name
            var seg = ititle.split(/\s[—–-]\s/)[0].trim()
            if (seg.length > 1) return seg
        }
        return cls
    }

    function resolveIconForClient(c) {
        var clsLow  = (c.cls          || "").toLowerCase()
        var iclsLow = (c.initialClass || "").toLowerCase()
        var electronLike = (clsLow === "electron" || iclsLow === "electron" ||
                            clsLow.indexOf("electron") === 0)
        if (electronLike) {
            var ititle = (c.initialTitle || "").trim()
            if (ititle !== "") {
                var entry = dockRoot._findDesktopEntry(ititle)
                var fromEntry = IconResolver.forApp(entry)
                if (fromEntry !== "") return fromEntry
            }
        }
        var appId = resolveAppId(c)
        var own = ({ "installer-app": "system-software-install", "settings-app": "preferences-system" })[appId.toLowerCase()]
        if (own) {
            var ownPath = IconResolver.byName(own)
            if (ownPath !== "") return ownPath
        }
        var fromLookup = resolveIcon(appId)
        if (fromLookup !== "") return fromLookup
        var direct = IconResolver.byName(appId)
        if (direct !== "") return direct
        var directLow = IconResolver.byName(appId.toLowerCase())
        if (directLow !== "") return directLow
        if (c.cls && c.cls !== appId) {
            var fromCls = IconResolver.byName(c.cls) || IconResolver.byName(c.cls.toLowerCase())
            if (fromCls !== "") return fromCls
        }
        var cached = dockRoot._appImageIcons[appId.toLowerCase()]
        return cached ? cached : ""
    }

    property var groupedClients: []
    property var _appImageIcons: ({})
    property var _appImageProbed: ({})
    property var _appImageQueue: []

    function _sanitizeIconKey(key) {
        return String(key || "").replace(/[^a-zA-Z0-9._-]/g, "_")
    }

    function _enqueueAppImageProbe(key, pid) {
        var pidStr = String(pid || "")
        if (!key || !/^\d+$/.test(pidStr) || dockRoot._appImageProbed[key]) return
        dockRoot._appImageProbed[key] = true
        dockRoot._appImageQueue.push({ key: key, pid: pidStr })
        dockRoot._pumpAppImageProbe()
    }

    function _pumpAppImageProbe() {
        if (_appImageProbe.running || dockRoot._appImageQueue.length === 0) return
        var item = dockRoot._appImageQueue.shift()
        _appImageProbe.pendingKey = item.key
        _appImageProbe.command = [
            "sh", "-c",
            "pid=\"$1\"; safe=\"$2\"; cache=\"${XDG_CACHE_HOME:-$HOME/.cache}/lickintosh/appimage-icons\"; " +
            "exe=$(readlink -f \"/proc/$pid/exe\" 2>/dev/null || true); " +
            "mount=\"\"; " +
            "case \"$exe\" in /tmp/.mount_*/*) mount=\"/tmp/$(printf '%s' \"${exe#/tmp/}\" | cut -d/ -f1)\" ;; esac; " +
            "if [ -z \"$mount\" ] && [ -r \"/proc/$pid/environ\" ]; then " +
            "  ad=$(tr '\\0' '\\n' < \"/proc/$pid/environ\" 2>/dev/null | sed -n 's/^APPDIR=//p' | head -n1); " +
            "  case \"$ad\" in /tmp/.mount_*) [ -d \"$ad\" ] && mount=\"$ad\" ;; esac; " +
            "fi; " +
            "[ -n \"$mount\" ] && [ -d \"$mount\" ] || exit 0; " +
            "find_icon() { " +
            "  if [ -e \"$mount/.DirIcon\" ]; then r=$(readlink -f \"$mount/.DirIcon\" 2>/dev/null || true); [ -f \"$r\" ] && { printf '%s' \"$r\"; return; }; fi; " +
            "  df=$(find \"$mount\" -maxdepth 1 -type f -name '*.desktop' 2>/dev/null | head -n1); " +
            "  if [ -n \"$df\" ]; then " +
            "    ic=$(sed -n 's/^Icon=//p' \"$df\" | head -n1 | tr -d '\\r'); " +
            "    if [ -n \"$ic\" ]; then " +
            "      for p in \"$mount/$ic\" \"$mount/$ic.svg\" \"$mount/$ic.png\" " +
            "               \"$mount/usr/share/icons/hicolor/scalable/apps/$ic.svg\" " +
            "               \"$mount/usr/share/icons/hicolor/512x512/apps/$ic.png\" " +
            "               \"$mount/usr/share/icons/hicolor/256x256/apps/$ic.png\" " +
            "               \"$mount/usr/share/icons/hicolor/128x128/apps/$ic.png\"; do " +
            "        [ -e \"$p\" ] && { r=$(readlink -f \"$p\" 2>/dev/null || true); [ -f \"$r\" ] && { printf '%s' \"$r\"; return; }; }; " +
            "      done; " +
            "    fi; " +
            "  fi; " +
            "  cand=$(find \"$mount\" -maxdepth 1 \\( -type f -o -type l \\) \\( -name '*.svg' -o -name '*.png' \\) 2>/dev/null | head -n1); " +
            "  if [ -n \"$cand\" ]; then r=$(readlink -f \"$cand\" 2>/dev/null || true); [ -f \"$r\" ] && printf '%s' \"$r\"; fi; " +
            "}; " +
            "src=$(find_icon); [ -n \"$src\" ] && [ -f \"$src\" ] || exit 0; " +
            "case \"$src\" in " +
            "  *.svg|*.SVG) ext=svg ;; " +
            "  *.png|*.PNG) ext=png ;; " +
            "  *.webp|*.WEBP) ext=webp ;; " +
            "  *.jpg|*.JPG|*.jpeg|*.JPEG) ext=jpg ;; " +
            "  *.xpm|*.XPM) ext=xpm ;; " +
            "  *) if head -c 256 \"$src\" 2>/dev/null | grep -qiE '<svg|xmlns.*svg'; then ext=svg; else ext=png; fi ;; " +
            "esac; " +
            "mkdir -p \"$cache\" && dst=\"$cache/$safe.$ext\" && cp -f \"$src\" \"$dst\" && printf 'file://%s' \"$dst\"",
            "_", item.pid, dockRoot._sanitizeIconKey(item.key)
        ]
        _appImageProbe.running = true
    }

    Process {
        id: _appImageProbe
        property string pendingKey: ""
        stdout: StdioCollector { id: _appImageOut }
        onExited: {
            var url = _appImageOut.text.trim()
            if (url.indexOf("file://") === 0 && _appImageProbe.pendingKey !== "") {
                var next = {}
                for (var k in dockRoot._appImageIcons) next[k] = dockRoot._appImageIcons[k]
                next[_appImageProbe.pendingKey] = url
                dockRoot._appImageIcons = next
                dockRoot._rebuildGroupedClients()
            }
            dockRoot._pumpAppImageProbe()
        }
    }

    function _rebuildGroupedClients() {
        var groups = {}
        var order  = []
        for (var i = 0; i < clientList.length; i++) {
            var c     = clientList[i]
            var appId = resolveAppId(c)
            var key   = appId.toLowerCase()
            if (!groups[key]) {
                var resolved = resolveIconForClient(c)
                if (resolved === "" || resolved.indexOf("/tmp/.mount_") !== -1) {
                    dockRoot._enqueueAppImageProbe(key, c.pid)
                    if (dockRoot._appImageIcons[key]) resolved = dockRoot._appImageIcons[key]
                }
                groups[key] = {
                    key:         key,
                    displayName: dockRoot.ownWindowName(appId) || appId,
                    iconPath:    resolved,
                    instances:   []
                }
                order.push(key)
            }
            groups[key].instances.push({
                address: c.address,
                title:   c.title,
                pid:     c.pid,
                ws:      c.ws,
                wsName:  c.wsName,
                w:       c.w,
                h:       c.h,
                pinned:  c.pinned
            })
        }
        var result = []
        for (var j = 0; j < order.length; j++)
            result.push(groups[order[j]])
        dockRoot.groupedClients = result
    }

    Process {
        id: _hyprClients
        command: ["sh", "-c", "hyprctl clients -j 2>/dev/null"]
        stdout: StdioCollector { id: _clientsOut }
        onExited: dockRoot._parseClients(_clientsOut.text)
    }

    Process {
        id: _hyprActive
        command: ["sh", "-c", "hyprctl activewindow -j 2>/dev/null"]
        stdout: StdioCollector { id: _activeOut }
        onExited: dockRoot._parseActiveWindow(_activeOut.text)
    }

    Process {
        id: _activeWsQuery
        property var pendingAddresses: []
        command: ["sh", "-c", "hyprctl activeworkspace -j 2>/dev/null"]
        stdout: StdioCollector { id: _activeWsOut }
        onExited: {
            try {
                var d    = JSON.parse(_activeWsOut.text)
                var wsId = d.id
                for (var i = 0; i < _activeWsQuery.pendingAddresses.length; i++) {
                    var address = _activeWsQuery.pendingAddresses[i]
                    WindowFx.restore(address, dockRoot.restoreKey(address), wsId)
                }
            } catch (e) {}
        }
    }

    Process {
        id: _clipCopy
        command: ["wl-copy", ""]
    }

    Process {
        id: _autostartWrite
        command: ["true"]
    }

    Process {
        id: _stateSave
        command: ["true"]
    }

    Process {
        id: _stateLoad
        command: ["sh", "-c", "cat " + dockRoot._statePath + " 2>/dev/null"]
        stdout: StdioCollector { id: _stateLoadOut }
        onExited: {
            var text = _stateLoadOut.text.trim()
            if (text !== "") {
                try {
                    var data = JSON.parse(text)
                    if (data.pinnedApps && data.pinnedApps.length > 0) dockRoot.pinnedApps = data.pinnedApps
                    if (data.pinnedFiles) dockRoot.pinnedFiles = data.pinnedFiles
                    dockRoot._launchpadSeeded = data.launchpadSeeded === true
                } catch (e) {}
            }
            var needSave = false
            if (text !== "" && !dockRoot._launchpadSeeded) {
                var has = dockRoot.pinnedApps.some(function(a) { return a.cmd === "__launchpad__" })
                if (!has) {
                    dockRoot.pinnedApps = [{ name: "Launchpad", cmd: "__launchpad__", icon: "", iconPath: "", autostart: false }].concat(dockRoot.pinnedApps)
                    needSave = true
                }
            }
            dockRoot._stateLoaded = true
            if (needSave) dockRoot.saveState()
            dockRoot._syncAutostartFile()
        }
    }

    Process {
        id: _dropStatCheck
        property string pendingPath: ""
        stdout: StdioCollector { id: _dropStatOut }
        onExited: {
            var isDir = _dropStatOut.text.trim() === "dir"
            dockRoot.pinFile(_dropStatCheck.pendingPath, isDir)
        }
    }

    Process {
        id: _trashEmpty
        command: ["sh", "-c", "gio trash --empty 2>/dev/null"]
    }

    Timer {
        id: _pollTimer
        interval: 1500
        running:  true
        repeat:   true
        onTriggered: {
            _hyprClients.running = true
            _hyprActive.running  = true
        }
    }

    Component.onCompleted: {
        _hyprClients.running = true
        _hyprActive.running  = true
        _stateLoad.running   = true
        WindowFx.rectProvider = function(appId) { return dockRoot.iconRectFor(appId) || dockRoot.dockFallbackRect() }
        if (!dockRoot.pinned) _hideTimer.restart()
    }

    function _parseClients(json) {
        try {
            var data   = JSON.parse(json)
            var result = []
            for (var i = 0; i < data.length; i++) {
                var c = data[i]
                if (!c.class || c.class === "") continue
                result.push({
                    cls:          c.class,
                    initialClass: c.initialClass || "",
                    title:        c.title        || "",
                    initialTitle: c.initialTitle || "",
                    address:      c.address,
                    pid:          c.pid,
                    ws:           c.workspace ? c.workspace.id   : -1,
                    wsName:       c.workspace ? c.workspace.name : "",
                    w:            c.size ? c.size[0] : 0,
                    h:            c.size ? c.size[1] : 0,
                    pinned:       c.pinned === true
                })
            }
            var signature = JSON.stringify(result)
            if (signature === dockRoot._clientsSignature) return
            dockRoot._clientsSignature = signature
            dockRoot.clientList = result
            dockRoot._rebuildGroupedClients()
        } catch (e) {}
    }

    function _parseActiveWindow(json) {
        try {
            var d = JSON.parse(json)
            var wasFullscreen = dockRoot.fullscreenActive
            dockRoot.fullscreenActive = (d.fullscreen === 1 || d.fullscreen === 2)
            if (!wasFullscreen && dockRoot.fullscreenActive)
                dockRoot.closeContextMenu()
            if (!dockRoot.pinned && dockRoot.fullscreenActive)
                _hideTimer.restart()
        } catch (e) {
            dockRoot.fullscreenActive = false
        }
    }

    function dispatchLua(expr) {
        Hyprland.dispatch(expr)
    }

    function focusWindow(address) {
        if (!address || address === "") return
        var addr = address.toLowerCase()
        if (addr.indexOf("0x") !== 0) addr = "0x" + addr
        dockRoot.dispatchLua('hl.dsp.focus({ window = "address:' + addr + '" })')
    }

    function cycleWindow(groupKey, instances) {
        if (!instances || instances.length === 0) return
        var idx  = (dockRoot.cycleIndex[groupKey] || 0) % instances.length
        var inst = instances[idx]
        if (inst.wsName && inst.wsName.indexOf("special:") === 0) {
            _activeWsQuery.pendingAddresses = [inst.address]
            _activeWsQuery.running = true
        } else {
            dockRoot.dispatchLua('hl.dsp.focus({ window = "address:' + inst.address + '" })')
            if (inst.ws > 0)
                dockRoot.dispatchLua('hl.dsp.focus({ workspace = "' + inst.ws + '" })')
        }
        var ci = dockRoot.cycleIndex
        ci[groupKey] = (idx + 1) % instances.length
        dockRoot.cycleIndex = ci
    }

    function launchDetached(cmd) {
        if (!cmd || cmd === "") return
        dockRoot.dispatchLua('hl.dsp.exec_cmd("' + cmd.replace(/"/g, '\\"') + '")')
    }

    function launchSettingsApp() {
        SettingsLauncher.open("")
    }

    function pinnedKey(entry) {
        var cmd = entry.cmd ? entry.cmd.toLowerCase() : ""
        if (cmd === "__settings-app__" || (cmd === "" && entry.name === "Settings")) return "settings-app"
        if (cmd === "__launchpad__") return "launchpad"
        return cmd
    }

    function pinnedGroupInstances(entry) {
        if (!entry) return []
        var cmd    = dockRoot.pinnedKey(entry)
        var result = []
        for (var i = 0; i < clientList.length; i++) {
            var c     = clientList[i]
            var appId = resolveAppId(c).toLowerCase()
            if (cmd !== "" && (appId.indexOf(cmd) !== -1 || cmd.indexOf(appId) !== -1))
                result.push({ address: c.address, title: c.title, pid: c.pid, ws: c.ws, wsName: c.wsName, w: c.w, h: c.h, pinned: c.pinned })
        }
        return result
    }

    property bool _dockReveal: true
    property bool hoverActive: false

    onStackPathChanged: {
        if (dockRoot.pinned) return
        if (dockRoot.stackPath !== "") {
            _hideTimer.stop()
            dockRoot._dockReveal = true
        } else if (!dockRoot.hoverActive) {
            _hideTimer.restart()
        }
    }

    onPinnedChanged: {
        if (!dockRoot.pinned && !dockRoot.hoverActive) {
            _hideTimer.restart()
        } else if (dockRoot.pinned) {
            _hideTimer.stop()
            dockRoot._dockReveal = true
        }
    }

    Timer {
        id: _hideTimer
        interval: 800
        repeat:   false
        onTriggered: {
            if (!dockRoot.pinned && dockRoot.stackPath === "" && dockRoot.customizeFolder === null) {
                dockRoot._dockReveal = false
                dockRoot.closeContextMenu()
            }
        }
    }

    function openContextMenu(x, y, appName, groupKey, isPinned, instances, iconPath, mode) {
        dockRoot.menuAppName    = appName
        dockRoot.menuGroupKey   = groupKey
        dockRoot.menuIsPinned   = isPinned
        dockRoot.menuInstances  = instances
        dockRoot.menuIconPath   = iconPath
        dockRoot.menuMode       = mode ? mode : "app"
        dockRoot.menuX          = x
        dockRoot.menuY          = y
        dockRoot.menuVisible    = true
        dockRoot.submenuVisible = false
        if (!dockRoot.pinned) {
            _hideTimer.stop()
            dockRoot._dockReveal = true
        }
    }

    function closeContextMenu() {
        dockRoot.menuVisible    = false
        dockRoot.submenuVisible = false
        if (!dockRoot.pinned && !dockRoot.hoverActive)
            _hideTimer.restart()
    }

    function toggleKeepInDock() {
        var key  = dockRoot.menuGroupKey
        var list = dockRoot.pinnedApps.slice()
        var idx  = -1
        for (var i = 0; i < list.length; i++) {
            if (list[i].cmd.toLowerCase() === key) { idx = i; break }
        }
        if (idx >= 0) {
            list.splice(idx, 1)
        } else {
            var de = DesktopEntries.heuristicLookup(key)
            var themeName = (de && dockRoot._isThemeName(de.icon)) ? de.icon : ""
            list.push({ name: dockRoot.menuAppName, cmd: key, icon: themeName, iconPath: dockRoot.menuIconPath, autostart: false })
        }
        dockRoot.pinnedApps = list
    }

    function _syncAutostartFile() {
        var cmdLines = []
        for (var i = 0; i < dockRoot.pinnedApps.length; i++) {
            var e = dockRoot.pinnedApps[i]
            if (e.autostart && e.cmd)
                cmdLines.push('    hl.exec_cmd("' + e.cmd.replace(/"/g, '\\"') + '")')
        }
        var content = '-- Généré automatiquement par le Dock — ne pas éditer à la main\n' +
                      'hl.on("hyprland.start", function()\n' +
                      cmdLines.join("\n") + (cmdLines.length ? "\n" : "") +
                      'end)\n'
        var escaped = content.replace(/'/g, "'\\''")
        _autostartWrite.command = ["sh", "-c",
            "mkdir -p $HOME/.config/lickintosh/dock-autostart && printf '%s' '" + escaped +
            "' > $HOME/.config/lickintosh/dock-autostart/dock-autostart.lua"]
        _autostartWrite.running = true
    }

    function toggleAutostart() {
        var key  = dockRoot.menuGroupKey
        var list = dockRoot.pinnedApps.slice()
        for (var i = 0; i < list.length; i++) {
            if (list[i].cmd.toLowerCase() === key) {
                var entry = list[i]
                list[i] = { name: entry.name, cmd: entry.cmd, icon: entry.icon, iconPath: entry.iconPath, autostart: !entry.autostart }
                dockRoot.pinnedApps = list
                return
            }
        }
    }

    function pinFile(path, isDir) {
        if (!path || path === "") return
        var list = dockRoot.pinnedFiles.slice()
        for (var i = 0; i < list.length; i++) {
            if (list[i].path === path) return
        }
        list.push({ path: path, isDir: isDir })
        dockRoot.pinnedFiles = list
    }

    function unpinFile(path) {
        var list = dockRoot.pinnedFiles.slice()
        for (var i = 0; i < list.length; i++) {
            if (list[i].path === path) { list.splice(i, 1); break }
        }
        dockRoot.pinnedFiles = list
    }

    function reorderPinnedApps(fromIndex, toIndex) {
        if (fromIndex === toIndex || fromIndex < 0 || toIndex < 0) return
        var list = dockRoot.pinnedApps.slice()
        if (fromIndex >= list.length || toIndex >= list.length) return
        var moved = list.splice(fromIndex, 1)[0]
        list.splice(toIndex, 0, moved)
        dockRoot.pinnedApps = list
    }

    function reorderPinnedFiles(fromIndex, toIndex) {
        if (fromIndex === toIndex || fromIndex < 0 || toIndex < 0) return
        var list = dockRoot.pinnedFiles.slice()
        if (fromIndex >= list.length || toIndex >= list.length) return
        var moved = list.splice(fromIndex, 1)[0]
        list.splice(toIndex, 0, moved)
        dockRoot.pinnedFiles = list
    }

    function pinDroppedPath(path) {
        if (!path || path === "") return
        _dropStatCheck.pendingPath = path
        _dropStatCheck.command = ["sh", "-c", 'test -d "$1" && echo dir || echo file', "_", path]
        _dropStatCheck.running = true
    }

    function setStackView(path, view) {
        dockRoot.pinnedFiles = dockRoot.pinnedFiles.map(function(f) {
            return f.path === path ? { path: f.path, isDir: f.isDir, view: view } : f
        })
        dockRoot.saveState()
    }

    property var customizeFolder: null

    onCustomizeFolderChanged: {
        if (dockRoot.pinned) return
        if (dockRoot.customizeFolder !== null) {
            _hideTimer.stop()
            dockRoot._dockReveal = true
        } else if (!dockRoot.hoverActive) {
            _hideTimer.restart()
        }
    }

    function styleKey(path) {
        var base = DesktopFiles.dir + "/"
        if (path.indexOf(base) === 0 && path.substring(base.length).indexOf("/") < 0) return path.substring(base.length)
        return path
    }

    function openFolderCustomize(path) {
        dockRoot.customizeFolder = { name: dockRoot.styleKey(path), label: path.split("/").pop(), anchor: { x: dockRoot.menuX, y: dockRoot.menuY, edge: dockRoot.isLeft ? "left" : dockRoot.isRight ? "right" : dockRoot.isTop ? "top" : "bottom" } }
    }

    function fileIconPath(entry) {
        if (entry.isDir) return IconResolver.forFolder()
        return IconResolver.forFile(entry.path.split("/").pop())
    }

    function emptyTrash() {
        _trashEmpty.running = true
    }

    function copyCommand() {
        if (dockRoot.menuGroupKey === "") return
        _clipCopy.command = ["wl-copy", dockRoot.menuGroupKey]
        _clipCopy.running = true
    }

    function showAllWindows() {
        for (var i = 0; i < dockRoot.menuInstances.length; i++)
            dockRoot.dispatchLua('hl.dsp.focus({ window = "address:' + dockRoot.menuInstances[i].address + '" })')
        dockRoot.dispatchLua('hl.dsp.exec_raw("hyprexpo:expo toggle")')
    }

    function hiddenWorkspaceName(groupKey) {
        return "hidden_" + groupKey.replace(/[^a-z0-9]/gi, "")
    }

    function hideWindows() {
        var wsName = "special:" + dockRoot.hiddenWorkspaceName(dockRoot.menuGroupKey)
        for (var i = 0; i < dockRoot.menuInstances.length; i++)
            WindowFx.minimize(dockRoot.menuInstances[i].address, dockRoot.menuGroupKey, wsName)
    }

    function minimizeWindow(address, appId) {
        var key = appId.toLowerCase()
        WindowFx.minimize(address, key, "special:" + dockRoot.hiddenWorkspaceName(key))
    }

    function restoreKey(address) {
        for (var i = 0; i < dockRoot.clientList.length; i++)
            if (dockRoot.clientList[i].address === address)
                return dockRoot.resolveAppId(dockRoot.clientList[i]).toLowerCase()
        return ""
    }

    function launchNames(cmd, name) {
        var words = (cmd || "").trim().split(/\s+/)
        var names = [(name || "").replace(/\s+/g, "-"), words[0].split("/").pop()]
        if (words[0] === "flatpak" || words[0] === "gtk-launch")
            names = [names[0], words[words.length - 1]]
        return names
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "custom" && event.data === "lickintosh-minimize") {
                _minimizeActive.running = true
            } else if (event.name === "minimized") {
                var parts = event.data.split(",")
                var address = "0x" + parts[0]
                var key = parts[1] === "1" ? dockRoot.restoreKey(address) : ""
                if (key !== "")
                    dockRoot.minimizeWindow(address, key)
            }
        }
    }

    Process {
        id: _minimizeActive
        command: ["sh", "-c", "hyprctl activewindow -j 2>/dev/null"]
        stdout: StdioCollector { id: _minimizeActiveOut }
        onExited: {
            try {
                var d = JSON.parse(_minimizeActiveOut.text)
                if (d.address)
                    dockRoot.minimizeWindow(d.address, dockRoot.resolveAppId({
                        cls: d.class || "", initialClass: d.initialClass || "",
                        title: d.title || "", initialTitle: d.initialTitle || "", pid: d.pid
                    }))
            } catch (e) {}
        }
    }

    function unhideWindows() {
        var addrs = []
        for (var i = 0; i < dockRoot.menuInstances.length; i++)
            addrs.push(dockRoot.menuInstances[i].address)
        _activeWsQuery.pendingAddresses = addrs
        _activeWsQuery.running = true
    }

    function quitWindows() {
        for (var i = 0; i < dockRoot.menuInstances.length; i++)
            dockRoot.dispatchLua('hl.dsp.window.close({ window = "address:' + dockRoot.menuInstances[i].address + '" })')
    }

    function assignAllDesktops() {
        for (var i = 0; i < dockRoot.menuInstances.length; i++) {
            if (!dockRoot.menuInstances[i].pinned) {
                var inst = dockRoot.menuInstances[i]
                var addr = inst.address
                var side = Math.max(inst.w || 0, inst.h || 0, 320)
                dockRoot.dispatchLua('hl.dsp.window.float({ action = "set", window = "address:' + addr + '" })')
                dockRoot.dispatchLua('hl.dsp.exec_raw("resizewindowpixel exact ' + side + ' ' + side + ',address:' + addr + '")')
                dockRoot.dispatchLua('hl.dsp.window.pin({ window = "address:' + addr + '" })')
            }
        }
    }

    function assignThisDesktop() {
        for (var i = 0; i < dockRoot.menuInstances.length; i++) {
            if (dockRoot.menuInstances[i].pinned) {
                var addr = dockRoot.menuInstances[i].address
                dockRoot.dispatchLua('hl.dsp.window.pin({ window = "address:' + addr + '" })')
                dockRoot.dispatchLua('hl.dsp.window.float({ action = "toggle", window = "address:' + addr + '" })')
            }
        }
    }

    Loader {
        id: _dockWinLoader
        active: true
        sourceComponent: Component {
            PanelWindow {
                id: dockWin
                Component.onCompleted: dockRoot.dockWindow = dockWin

                screen: {
                    var focused = Hyprland.focusedMonitor
                    if (focused) {
                        var s = Quickshell.screens.find(function(sc) { return sc.name === focused.name })
                        if (s) return s
                    }
                    return Quickshell.screens[0]
                }

                WlrLayershell.layer:         WlrLayer.Top
                WlrLayershell.namespace:     "quickshell:dock"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                anchors {
                    bottom: dockRoot.isBottom || dockRoot.isVertical
                    top:    dockRoot.isTop || dockRoot.isVertical
                    left:   dockRoot.isLeft || !dockRoot.isVertical
                    right:  dockRoot.isRight || !dockRoot.isVertical
                }
                implicitWidth:  dockRoot.isVertical ? (dockRoot.dockHeight + 80) : screen.width
                implicitHeight: dockRoot.isVertical ? screen.height : (dockRoot.dockHeight + 80)
                exclusiveZone:  dockRoot.pinned ? (dockRoot.dockHeight + 8) : 0
                color:          "transparent"

                mask: Region { item: dockMouseArea }

                LiquidGlassBackdrop {
                    id: dockBackdrop
                    wallpaperPath: GlassWallpaper.path
                    screenSize: Qt.size(dockWin.screen.width, dockWin.screen.height)
                    windowPosition: dockRoot.isBottom ? Qt.point(0, dockWin.screen.height - dockWin.height)
                                  : dockRoot.isRight  ? Qt.point(dockWin.screen.width - dockWin.width, 0)
                                  : Qt.point(0, 0)
                    captureWindows: ShellConfig.options.glass.captureWindows
                    captureInterval: ShellConfig.options.glass.captureIntervalMs
                    windowOpacity: ShellConfig.options.glass.windowOpacity
                    windowOpacityByClass: ShellConfig.options.glass.windowOpacityByClass
                    monitorName: dockWin.screen.name
                    element: "dock"
                    ready: !Theme.plainSurfaces
                }

                MouseArea {
                    id: dockMouseArea
                    readonly property bool revealed: dockRoot.pinned ? !dockRoot.fullscreenActive : dockRoot._dockReveal
                    width:  dockRoot.isVertical ? parent.width : dockContainer.width
                    height: dockRoot.isVertical ? dockContainer.height : parent.height
                    x: dockRoot.isLeft  ? (revealed ? 0 : -(dockWin.implicitWidth - dockRoot.hoverRegionH))
                     : dockRoot.isRight ? (revealed ? 0 : (dockWin.implicitWidth - dockRoot.hoverRegionH))
                     : (parent.width - width) / 2
                    y: dockRoot.isBottom ? (revealed ? 0 : (dockWin.implicitHeight - dockRoot.hoverRegionH))
                     : dockRoot.isTop    ? (revealed ? 0 : -(dockWin.implicitHeight - dockRoot.hoverRegionH))
                     : (parent.height - height) / 2
                    hoverEnabled:  true

                    Behavior on x {
                        enabled: dockRoot.isVertical
                        NumberAnimation { duration: 380; easing.type: Easing.OutQuart }
                    }

                    Behavior on y {
                        enabled: !dockRoot.isVertical
                        NumberAnimation { duration: 380; easing.type: Easing.OutQuart }
                    }

                    onContainsMouseChanged: {
                        dockRoot.hoverActive = containsMouse
                        if (!dockRoot.pinned) {
                            if (containsMouse) {
                                _hideTimer.stop()
                                dockRoot._dockReveal = true
                            } else if (!dockRoot.menuVisible && !dockRoot.submenuVisible) {
                                _hideTimer.restart()
                            }
                        }
                    }

                    DropArea {
                        id: _revealDropArea
                        anchors.fill: parent
                        onEntered: function(drag) {
                            if (!dockRoot.pinned) {
                                _hideTimer.stop()
                                dockRoot._dockReveal = true
                            }
                        }
                        onExited: {
                            if (!dockRoot.pinned && !dockRoot.hoverActive)
                                _hideTimer.restart()
                        }
                    }

                    Item {
                        id: dockContainer
                        x: dockRoot.isLeft ? 8 : (dockRoot.isRight ? parent.width - width - 8 : 0)
                        y: dockRoot.isTop  ? 8 : (dockRoot.isBottom ? parent.height - height - 8 : 0)
                        width:  dockRoot.isVertical ? dockRoot.dockHeight : (dockRow.implicitWidth + dockRoot.dockPadH * 2)
                        height: dockRoot.isVertical ? (dockRow.implicitHeight + dockRoot.dockPadH * 2) : dockRoot.dockHeight

                        Behavior on width {
                            NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
                        }

                        Behavior on height {
                            NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
                        }

                        DropArea {
                            id: _dockDropArea
                            anchors.fill: parent
                            onDropped: function(drop) {
                                if (drop.hasUrls) {
                                    for (var i = 0; i < drop.urls.length; i++) {
                                        var raw  = drop.urls[i].toString()
                                        var path = decodeURIComponent(raw.replace(/^file:\/\//, ""))
                                        dockRoot.pinDroppedPath(path)
                                    }
                                }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius:       dockRoot.dockRadius
                            visible:      _dockDropArea.containsDrag
                            color:        "transparent"
                            border.color: "#8877ffff"
                            border.width: 2
                            z:            500
                        }

                        GlassSurface {
                            anchors.fill: parent
                            backdrop:     Theme.plainSurfaces ? null : dockBackdrop
                            cornerRadius: dockRoot.dockRadius
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius:       dockRoot.dockRadius
                            color:        Theme.surfaceFor("dock")
                            visible:      Theme.plainSurfaces
                        }

                        Grid {
                            id: dockRow
                            columns: dockRoot.isVertical ? 1 : 999
                            anchors.centerIn: parent
                            spacing: dockRoot.iconSpacing

                            Repeater {
                                id: _pinnedRepeater
                                model: dockRoot.pinnedApps

                                delegate: DockIcon {
                                    id: _pinnedIcon
                                    required property var modelData
                                    required property int index

                                    property var    _inst:     dockRoot.pinnedGroupInstances(modelData)
                                    property string _groupKey: dockRoot.pinnedKey(modelData)

                                    appName:       modelData.name
                                    appCmd:        modelData.cmd
                                    appIconPath:   dockRoot.pinnedIconFor(modelData)
                                    instanceCount: _inst.length
                                    iconIndex:     index
                                    totalIcons:    _pinnedRepeater.count + 1 + _activeRepeater.count
                                    dockHovered:   _magArea.containsMouse
                                    mouseXInDock:  dockRoot.isVertical ? _magArea.mouseY : _magArea.mouseX
                                    tooltipTarget: dockContainer
                                    menuTarget:    dockContainer
                                    menuXOffset:   dockBackdrop.windowPosition.x
                                    menuYOffset:   dockBackdrop.windowPosition.y
                                    groupKey:      _groupKey
                                    isPinnedApp:   true
                                    instances:     _inst
                                    reorderable:   true
                                    orderIndex:    index
                                    dragGroupId:   1
                                    maxOrderIndex: dockRoot.pinnedApps.length - 1
                                    onReorderRequested: function(fromIndex, toIndex) {
                                        dockRoot.reorderPinnedApps(fromIndex, toIndex)
                                    }

                                    Connections {
                                        target: dockRoot
                                        function onClientListChanged() {
                                            _pinnedIcon._inst = dockRoot.pinnedGroupInstances(_pinnedIcon.modelData)
                                        }
                                    }

                                    onClicked: {
                                        if (_inst.length > 0)
                                            dockRoot.cycleWindow(_groupKey, _inst)
                                        else if (appCmd === "__launchpad__")
                                            LauncherState.openApplications()
                                        else if (appCmd === "__settings-app__" || (appCmd === "" && modelData.name === "Settings")) {
                                            WindowFx.expectLaunch(_groupKey, ["quickshell"])
                                            dockRoot.launchSettingsApp()
                                        } else {
                                            WindowFx.expectLaunch(_groupKey, dockRoot.launchNames(appCmd, modelData.name))
                                            dockRoot.launchDetached(appCmd)
                                        }
                                    }
                                }
                            }

                            Repeater {
                                id: _activeRepeater
                                model: {
                                    var pinned = dockRoot.pinnedApps.map(function(a) {
                                        return dockRoot.pinnedKey(a)
                                    })
                                    return dockRoot.groupedClients.filter(function(g) {
                                        for (var j = 0; j < pinned.length; j++) {
                                            if (pinned[j] !== "" &&
                                                (g.key.indexOf(pinned[j]) !== -1 ||
                                                 pinned[j].indexOf(g.key) !== -1))
                                                return false
                                        }
                                        return true
                                    })
                                }

                                delegate: DockIcon {
                                    required property var modelData
                                    required property int index

                                    appName:       modelData.displayName
                                    appCmd:        modelData.key
                                    appIconPath:   modelData.iconPath
                                    instanceCount: modelData.instances.length
                                    iconIndex:     _pinnedRepeater.count + 1 + index
                                    totalIcons:    _pinnedRepeater.count + 1 + _activeRepeater.count
                                    dockHovered:   _magArea.containsMouse
                                    mouseXInDock:  dockRoot.isVertical ? _magArea.mouseY : _magArea.mouseX
                                    tooltipTarget: dockContainer
                                    menuTarget:    dockContainer
                                    menuXOffset:   dockBackdrop.windowPosition.x
                                    menuYOffset:   dockBackdrop.windowPosition.y
                                    groupKey:      modelData.key
                                    isPinnedApp:   false
                                    instances:     modelData.instances

                                    onClicked: dockRoot.cycleWindow(modelData.key, modelData.instances)
                                }
                            }

                            Item {
                                width:  dockRoot.isVertical ? dockRoot.baseIconSize * 0.75 : 12
                                height: dockRoot.isVertical ? 12 : dockRoot.baseIconSize * 0.75
                                Rectangle {
                                    anchors.centerIn: parent
                                    width:  dockRoot.isVertical ? parent.width : 1
                                    height: dockRoot.isVertical ? 1 : parent.height
                                    color: "#55ffffff"; radius: 1
                                }
                            }

                            Repeater {
                                id: _filesRepeater
                                model: dockRoot.pinnedFiles

                                delegate: DockIcon {
                                    required property var modelData
                                    required property int index

                                    appName:       modelData.path.split("/").pop()
                                    appCmd:        modelData.path
                                    appIconPath:   dockRoot.fileIconPath(modelData)
                                    instanceCount: 0
                                    dockHovered:   _magArea.containsMouse
                                    mouseXInDock:  dockRoot.isVertical ? _magArea.mouseY : _magArea.mouseX
                                    tooltipTarget: dockContainer
                                    menuTarget:    dockContainer
                                    menuXOffset:   dockBackdrop.windowPosition.x
                                    menuYOffset:   dockBackdrop.windowPosition.y
                                    groupKey:      modelData.path
                                    folderStyle:   modelData.isDir ? (DesktopFiles.folderStyles[dockRoot.styleKey(modelData.path)] || null) : null
                                    isPinnedApp:   false
                                    instances:     []
                                    menuMode:      "file"
                                    reorderable:   true
                                    orderIndex:    index
                                    dragGroupId:   2
                                    maxOrderIndex: dockRoot.pinnedFiles.length - 1
                                    onReorderRequested: function(fromIndex, toIndex) {
                                        dockRoot.reorderPinnedFiles(fromIndex, toIndex)
                                    }

                                    onClicked: {
                                        if (!modelData.isDir) {
                                            Quickshell.execDetached(["xdg-open", modelData.path])
                                            return
                                        }
                                        if (dockRoot.stackPath === modelData.path) {
                                            if (_stackLoader.item) _stackLoader.item.dismiss()
                                            return
                                        }
                                        var pt = mapToItem(null, width / 2, height / 2)
                                        dockRoot.stackX = pt.x + menuXOffset
                                        dockRoot.stackY = pt.y + menuYOffset
                                        dockRoot.stackView = modelData.view || "auto"
                                        dockRoot.stackPath = modelData.path
                                    }
                                }
                            }

                            DockIcon {
                                id: _trashIcon
                                appName:       "Corbeille"
                                appCmd:        ""
                                appIconPath:   IconResolver.byName("user-trash")
                                instanceCount: 0
                                dockHovered:   _magArea.containsMouse
                                mouseXInDock:  dockRoot.isVertical ? _magArea.mouseY : _magArea.mouseX
                                tooltipTarget: dockContainer
                                menuTarget:    dockContainer
                                menuXOffset:   dockBackdrop.windowPosition.x
                                menuYOffset:   dockBackdrop.windowPosition.y
                                groupKey:      "__trash__"
                                isPinnedApp:   false
                                instances:     []
                                menuMode:      "trash"

                                onClicked: Quickshell.execDetached(["dolphin", "trash:/"])
                            }

                            Item {
                                id: _pinIconWrap
                                width:  dockRoot.isVertical ? (dockRoot.baseIconSize + 14) : dockRoot.baseIconSize
                                height: dockRoot.isVertical ? dockRoot.baseIconSize : (dockRoot.baseIconSize + 14)

                                Item {
                                    id: _pinIconContainer
                                    anchors.centerIn: parent
                                    width:  dockRoot.baseIconSize
                                    height: dockRoot.baseIconSize

                                    Rectangle {
                                        anchors.fill:    parent
                                        anchors.margins: 2
                                        radius:          14
                                        color:           dockRoot.pinned ? "#4d7fffff" : "#22ffffff"
                                        border.color:    "#38ffffff"
                                        border.width:    1
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                    }

                                    Rectangle {
                                        anchors.fill:    parent
                                        anchors.margins: 2
                                        radius:          14
                                        color:           "#28ffffff"
                                        visible:         _pinMa.containsMouse
                                    }

                                    Canvas {
                                        id: _pinCanvas
                                        anchors.centerIn: parent
                                        width:  18
                                        height: 18
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            ctx.strokeStyle = dockRoot.pinned ? "#ffffffff" : "#ccffffff"
                                            ctx.lineWidth   = 1.8
                                            ctx.lineCap     = "round"
                                            ctx.beginPath(); ctx.arc(9, 6, 4.2, 0, Math.PI * 2); ctx.stroke()
                                            ctx.beginPath(); ctx.moveTo(9, 10.2); ctx.lineTo(9, 16.5); ctx.stroke()
                                            ctx.beginPath(); ctx.moveTo(5.2, 6); ctx.lineTo(12.8, 6); ctx.stroke()
                                        }
                                        Connections {
                                            target: dockRoot
                                            function onPinnedChanged() { _pinCanvas.requestPaint() }
                                        }
                                    }

                                    MouseArea {
                                        id: _pinMa
                                        anchors.fill: parent
                                        cursorShape:  Qt.PointingHandCursor
                                        hoverEnabled: true
                                        onClicked: {
                                            var newHoverToReveal = !ShellConfig.options.dockAppearance.hoverToReveal
                                            ShellConfig.options.dockAppearance.hoverToReveal = newHoverToReveal
                                            if (newHoverToReveal) {
                                                _hideTimer.stop()
                                                dockRoot._dockReveal = true
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: _magArea
                            anchors.fill:    parent
                            hoverEnabled:    true
                            acceptedButtons: Qt.NoButton
                            propagateComposedEvents: true
                        }

                        Rectangle {
                            id: _globalTip
                            visible:      dockRoot.tooltipVisible
                            z:            9999
                            x:            dockRoot.isLeft  ? (parent.width + 10)
                                        : dockRoot.isRight ? (-width - 10)
                                        : Math.max(4, Math.min(dockRoot.tooltipCenterX - width / 2, parent.width - width - 4))
                            y:            dockRoot.isBottom ? (-height - 10)
                                        : dockRoot.isTop    ? (parent.height + 10)
                                        : Math.max(4, Math.min(dockRoot.tooltipCenterY - height / 2, parent.height - height - 4))
                            width:        _globalTipText.implicitWidth + 20
                            height:       28
                            radius:       8
                            color:        Theme.popup("#E8111111")
                            border.color: "#55ffffff"
                            border.width: 1

                            Text {
                                id: _globalTipText
                                anchors.centerIn: parent
                                text:             dockRoot.tooltipText
                                color:            Theme.pick(Theme.textPrimary, "#f2f2f2")
                                font.pixelSize:   12
                                font.weight:      Font.Medium
                                renderType:       Text.NativeRendering
                            }

                            Canvas {
                                visible: dockRoot.isBottom
                                anchors {
                                    top:              parent.bottom
                                    horizontalCenter: parent.horizontalCenter
                                }
                                width: 12; height: 7
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = "#E8111111"
                                    ctx.beginPath()
                                    ctx.moveTo(0, 0); ctx.lineTo(12, 0); ctx.lineTo(6, 7)
                                    ctx.closePath(); ctx.fill()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        active: dockRoot.customizeFolder !== null
        sourceComponent: Component {
            PanelWindow {
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "quickshell:dock-folder"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

                GlassBackdrop { element: "menus" }

                FolderCustomizePopup {
                    target: dockRoot.customizeFolder
                    onCloseRequested: dockRoot.customizeFolder = null
                }
            }
        }
    }

    Loader {
        id: _stackLoader
        active: dockRoot.stackPath !== ""
        sourceComponent: Component {
            DockStack {
                folderPath: dockRoot.stackPath
                view: dockRoot.stackView
                edge: dockRoot.isLeft ? "left" : dockRoot.isRight ? "right" : dockRoot.isTop ? "top" : "bottom"
                anchorX: dockRoot.stackX
                anchorY: dockRoot.stackY
                onCloseRequested: dockRoot.stackPath = ""
            }
        }
    }

    Loader {
        active: dockRoot.menuVisible || dockRoot.submenuVisible
        sourceComponent: Component {
            PanelWindow {
                screen: {
                    var focused = Hyprland.focusedMonitor
                    if (focused) {
                        var s = Quickshell.screens.find(function(sc) { return sc.name === focused.name })
                        if (s) return s
                    }
                    return Quickshell.screens[0]
                }

                WlrLayershell.layer:         WlrLayer.Overlay
                WlrLayershell.namespace:     "quickshell:dock-catcher"
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                anchors { top: true; bottom: true; left: true; right: true }
                color:         "transparent"

                mask: Region { item: _catcherArea }

                GlassBackdrop { element: "menus" }

                MouseArea {
                    id: _catcherArea
                    anchors.fill:    parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: dockRoot.closeContextMenu()
                }

                Rectangle {
                    id: _ctxMenu
                    visible:      dockRoot.menuVisible
                    z:            10000
                    width:        204
                    height:       _ctxCol.implicitHeight + 12
                    radius:       10
                    color:        "transparent"

                    BoxGlass {
                        anchors.fill: parent
                        radius: 10
                        color: Theme.popup(Qt.rgba(0.08, 0.08, 0.08, 0.75))
                        rimStrength: 1.7
                        light: "#20ffffff"
                    }
                    x: dockRoot.isLeft ? Math.min(dockRoot.menuX + dockRoot.baseIconSize / 2 + 18, parent.width - width - 4)
                     : dockRoot.isRight ? Math.max(4, dockRoot.menuX - dockRoot.baseIconSize / 2 - 18 - width)
                     : Math.max(4, Math.min(dockRoot.menuX - width / 2, parent.width - width - 4))
                    y: dockRoot.isVertical ? Math.max(4, Math.min(dockRoot.menuY - height / 2, parent.height - height - 4))
                     : dockRoot.isTop ? Math.min(dockRoot.menuY + 45, parent.height - height - 4)
                     : dockRoot.menuY - height - 45

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                    }

                    Column {
                        id: _ctxCol
                        anchors {
                            top: parent.top; left: parent.left; right: parent.right
                            topMargin: 6; leftMargin: 6; rightMargin: 6
                        }
                        spacing: 1

                        DockMenuItem {
                            id: _optionsItem
                            visible:    dockRoot.menuMode === "app"
                            label:      I18n.tr("Options")
                            hasSubmenu: true
                            onHoveredIn: {
                                var pt = _optionsItem.mapToItem(null, 0, 0)
                                dockRoot.submenuY    = pt.y - 6
                                dockRoot.submenuKind = "options"
                                dockRoot.submenuVisible = true
                            }
                        }

                        DockMenuDivider { visible: dockRoot.menuMode === "app" }

                        DockMenuItem {
                            visible: dockRoot.menuMode === "app"
                            label:   I18n.tr("Afficher toutes les fenêtres")
                            enabled: dockRoot.menuInstances.length > 0
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                dockRoot.showAllWindows()
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuItem {
                            id: _hideItem
                            visible: dockRoot.menuMode === "app"
                            property bool _isHidden: dockRoot.menuInstances.length > 0 &&
                                                      dockRoot.menuInstances[0].wsName === "special:" + dockRoot.hiddenWorkspaceName(dockRoot.menuGroupKey)
                            label:   _hideItem._isHidden ? I18n.tr("Afficher") : I18n.tr("Masquer")
                            enabled: dockRoot.menuInstances.length > 0
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                if (_hideItem._isHidden)
                                    dockRoot.unhideWindows()
                                else
                                    dockRoot.hideWindows()
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuItem {
                            visible:     dockRoot.menuMode === "app"
                            label:       I18n.tr("Quitter")
                            enabled:     dockRoot.menuInstances.length > 0
                            destructive: true
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                dockRoot.quitWindows()
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuDivider { visible: dockRoot.menuMode === "app" }

                        DockMenuItem {
                            id: _assignItem
                            visible:    dockRoot.menuMode === "app"
                            label:      I18n.tr("Assigner à")
                            hasSubmenu: true
                            enabled:    dockRoot.menuInstances.length > 0
                            onHoveredIn: {
                                var pt = _assignItem.mapToItem(null, 0, 0)
                                dockRoot.submenuY    = pt.y - 6
                                dockRoot.submenuKind = "assign"
                                dockRoot.submenuVisible = true
                            }
                        }

                        DockMenuItem {
                            visible: dockRoot.menuMode === "file"
                            label:   I18n.tr("Ouvrir")
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                Quickshell.execDetached(["xdg-open", dockRoot.menuGroupKey])
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuItem {
                            visible: dockRoot.menuMode === "file"
                            label:   I18n.tr("Copier le chemin")
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                dockRoot.copyCommand()
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuDivider { visible: dockRoot.menuMode === "file" }

                        Repeater {
                            model: dockRoot.menuMode === "file" && dockRoot.pinnedFiles.some(function(f) { return f.path === dockRoot.menuGroupKey && f.isDir })
                                ? [{ id: "auto", label: I18n.tr("Affichage automatique") }, { id: "fan", label: I18n.tr("Afficher en éventail") }, { id: "grid", label: I18n.tr("Afficher en grille") }]
                                : []

                            DockMenuItem {
                                required property var modelData
                                label: modelData.label
                                onHoveredIn: dockRoot.submenuVisible = false
                                onActivated: {
                                    dockRoot.setStackView(dockRoot.menuGroupKey, modelData.id)
                                    dockRoot.closeContextMenu()
                                }
                            }
                        }

                        DockMenuItem {
                            visible: dockRoot.menuMode === "file" && dockRoot.pinnedFiles.some(function(f) { return f.path === dockRoot.menuGroupKey && f.isDir })
                            label:   I18n.tr("Personnaliser le dossier…")
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                dockRoot.openFolderCustomize(dockRoot.menuGroupKey)
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuItem {
                            visible:     dockRoot.menuMode === "file"
                            label:       I18n.tr("Retirer du Dock")
                            destructive: true
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                dockRoot.unpinFile(dockRoot.menuGroupKey)
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuItem {
                            visible: dockRoot.menuMode === "trash"
                            label:   I18n.tr("Ouvrir la corbeille")
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                Quickshell.execDetached(["dolphin", "trash:/"])
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuDivider { visible: dockRoot.menuMode === "trash" }

                        DockMenuItem {
                            visible:     dockRoot.menuMode === "trash"
                            label:       I18n.tr("Vider la corbeille")
                            destructive: true
                            onHoveredIn: dockRoot.submenuVisible = false
                            onActivated: {
                                dockRoot.emptyTrash()
                                dockRoot.closeContextMenu()
                            }
                        }
                    }
                }

                Rectangle {
                    id: _ctxSubmenu
                    visible:      dockRoot.submenuVisible
                    z:            10001
                    width:        192
                    height:       _subCol.implicitHeight + 12
                    radius:       10
                    color:        "transparent"

                    BoxGlass {
                        anchors.fill: parent
                        radius: 10
                        color: Theme.popup(Qt.rgba(0.08, 0.08, 0.08, 0.75))
                        rimStrength: 1.7
                        light: "#20ffffff"
                    }
                    x: {
                        var leftX = _ctxMenu.x - width - 6
                        var rightX = _ctxMenu.x + _ctxMenu.width + 6
                        if (dockRoot.isRight) {
                            if (leftX >= 4) return leftX
                            return Math.min(rightX, parent.width - width - 4)
                        }
                        if (rightX + width <= parent.width - 4) return rightX
                        return Math.max(4, leftX)
                    }
                    y: Math.max(4, Math.min(dockRoot.submenuY, parent.height - height - 4))

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                    }

                    Column {
                        id: _subCol
                        anchors {
                            top: parent.top; left: parent.left; right: parent.right
                            topMargin: 6; leftMargin: 6; rightMargin: 6
                        }
                        spacing: 1

                        DockMenuItem {
                            visible: dockRoot.submenuKind === "options"
                            height:  visible ? 26 : 0
                            label:   dockRoot.menuIsPinned ? I18n.tr("Retirer du Dock") : I18n.tr("Garder dans le Dock")
                            checked: dockRoot.menuIsPinned
                            onActivated: {
                                dockRoot.toggleKeepInDock()
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuItem {
                            id: _autostartItem
                            visible: dockRoot.submenuKind === "options"
                            height:  visible ? 26 : 0
                            property bool _isAutostart: {
                                for (var i = 0; i < dockRoot.pinnedApps.length; i++) {
                                    if (dockRoot.pinnedApps[i].cmd.toLowerCase() === dockRoot.menuGroupKey)
                                        return !!dockRoot.pinnedApps[i].autostart
                                }
                                return false
                            }
                            label:   I18n.tr("Ouvrir à la connexion")
                            checked: _autostartItem._isAutostart
                            enabled: dockRoot.menuIsPinned && dockRoot.menuGroupKey !== ""
                            onActivated: {
                                dockRoot.toggleAutostart()
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuItem {
                            visible: dockRoot.submenuKind === "assign"
                            height:  visible ? 26 : 0
                            label:   I18n.tr("Tous les bureaux")
                            checked: dockRoot.menuInstances.length > 0 && dockRoot.menuInstances[0].pinned === true
                            onActivated: {
                                dockRoot.assignAllDesktops()
                                dockRoot.closeContextMenu()
                            }
                        }

                        DockMenuItem {
                            visible: dockRoot.submenuKind === "assign"
                            height:  visible ? 26 : 0
                            label:   I18n.tr("Ce bureau")
                            checked: !(dockRoot.menuInstances.length > 0 && dockRoot.menuInstances[0].pinned === true)
                            onActivated: {
                                dockRoot.assignThisDesktop()
                                dockRoot.closeContextMenu()
                            }
                        }
                    }
                }
            }
        }
    }

    component DockMenuItem: Item {
        id: menuItem

        property string label:       ""
        property bool   hasSubmenu:  false
        property bool   enabled:     true
        property bool   destructive: false
        property bool   checked:     false

        signal activated()
        signal hoveredIn()

        width:  parent ? parent.width : 190
        height: visible ? 26 : 0

        Rectangle {
            anchors.fill: parent
            radius:       6
            color:        _mi.containsMouse && menuItem.enabled ? "#3d5ea6ff" : "transparent"
        }

        Text {
            anchors {
                left:           parent.left
                leftMargin:     10
                right:          parent.right
                rightMargin:    menuItem.hasSubmenu ? 24 : 10
                verticalCenter: parent.verticalCenter
            }
            elide:          Text.ElideRight
            text:           (menuItem.checked ? "✓  " : "") + menuItem.label
            color:          menuItem.enabled ? (menuItem.destructive ? "#ff6b6b" : Theme.pick(Theme.textPrimary, "#f2f2f2")) : Theme.pick(Theme.textSecondary, "#66ffffff")
            font.pixelSize: 13
            renderType:     Text.NativeRendering
        }

        Text {
            visible: menuItem.hasSubmenu
            anchors {
                right:          parent.right
                rightMargin:    8
                verticalCenter: parent.verticalCenter
            }
            text:           "›"
            color:          Theme.pick(Theme.textSecondary, "#aaffffff")
            font.pixelSize: 14
            renderType:     Text.NativeRendering
        }

        MouseArea {
            id: _mi
            anchors.fill: parent
            hoverEnabled: true
            enabled:      menuItem.enabled
            cursorShape:  Qt.PointingHandCursor
            onClicked: if (!menuItem.hasSubmenu) menuItem.activated()
            onContainsMouseChanged: if (containsMouse) menuItem.hoveredIn()
        }
    }

    component DockMenuDivider: Item {
        width:  parent ? parent.width : 190
        height: visible ? 9 : 0

        Rectangle {
            anchors {
                left:           parent.left
                right:          parent.right
                verticalCenter: parent.verticalCenter
            }
            height: 1
            color:  Theme.pick("#22000000", "#22ffffff")
        }
    }

    component DockIcon: Item {
        id: iconItem

        property var folderStyle: null
        readonly property string folderTag: iconItem.folderStyle ? iconItem.folderStyle.tag || "" : ""
        readonly property string folderEmblem: iconItem.folderStyle ? iconItem.folderStyle.emblem || "" : ""

        Component.onCompleted: dockRoot._icons.push(iconItem)
        Component.onDestruction: {
            var i = dockRoot._icons.indexOf(iconItem)
            if (i >= 0) dockRoot._icons.splice(i, 1)
        }

        property string appName:       ""
        property string appCmd:        ""
        property string appIconPath:   ""
        property int    instanceCount: 0
        property int    iconIndex:     0
        property int    totalIcons:    1
        property bool   dockHovered:   false
        property real   mouseXInDock:  0
        property Item   tooltipTarget: null
        property Item   menuTarget:    null
        property string groupKey:      ""
        property bool   isPinnedApp:   false
        property var    instances:     []
        property string menuMode:      "app"
        property real   menuXOffset:   0
        property real   menuYOffset:   0
        property bool   reorderable:   false
        property int    orderIndex:    -1
        property int    dragGroupId:   0
        property int    maxOrderIndex: 0

        readonly property int _visualShiftSlots: {
            if (!iconItem.reorderable || dockRoot.dragListId !== iconItem.dragGroupId || dockRoot.dragFromIndex < 0)
                return 0
            var from = dockRoot.dragFromIndex
            var to   = dockRoot.dragToIndex
            var idx  = iconItem.orderIndex
            if (idx === from) return to - from
            if (from < to && idx > from && idx <= to) return -1
            if (from > to && idx >= to && idx < from) return 1
            return 0
        }

        transform: Translate {
            x: dockRoot.isVertical ? 0 : iconItem._visualShiftSlots * (dockRoot.baseIconSize + dockRoot.iconSpacing)
            y: dockRoot.isVertical ? iconItem._visualShiftSlots * (dockRoot.baseIconSize + dockRoot.iconSpacing) : 0
        }

        z: (iconItem.reorderable && dockRoot.dragListId === iconItem.dragGroupId &&
            dockRoot.dragFromIndex === iconItem.orderIndex && dockRoot.dragFromIndex >= 0) ? 100 : 0

        signal clicked()
        signal reorderRequested(int fromIndex, int toIndex)

        readonly property bool launching: groupKey !== "" && WindowFx.launches[groupKey] !== undefined
        property real bounce: 0

        SequentialAnimation {
            running: iconItem.launching
            loops: Animation.Infinite
            onRunningChanged: if (!running) iconItem.bounce = 0
            NumberAnimation { target: iconItem; property: "bounce"; from: 0; to: -22; duration: 300; easing.type: Easing.OutQuad }
            NumberAnimation { target: iconItem; property: "bounce"; from: -22; to: 0; duration: 300; easing.type: Easing.InQuad }
            PauseAnimation { duration: 80 }
        }

        readonly property real iconCenterX: (dockRoot.isVertical ? y : x) + dockRoot.baseIconSize / 2
        readonly property real slotWidth:   dockRoot.baseIconSize + dockRoot.iconSpacing
        readonly property real distSlots: {
            if (!dockHovered) return 999
            return Math.abs(mouseXInDock - iconCenterX) / slotWidth
        }
        readonly property real magFactor: {
            if (dockRoot.reorderDragActive) return 1.0
            if (!dockHovered) return 1.0
            var d       = distSlots
            var maxDist = 2.6
            if (d >= maxDist) return 1.0
            var t       = d / maxDist
            var falloff = (Math.cos(t * Math.PI) + 1) / 2
            return 1.0 + falloff * (dockRoot.magScale1 - 1.0)
        }

        width:  dockRoot.isVertical ? (dockRoot.baseIconSize + 14) : (dockRoot.baseIconSize * magFactor)
        height: dockRoot.isVertical ? (dockRoot.baseIconSize * magFactor) : (dockRoot.baseIconSize + 14)

        Behavior on width {
            NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
        }

        Behavior on height {
            NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
        }

        Behavior on x {
            enabled: !_iconMa.pressed && !dockRoot.isVertical
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        Behavior on y {
            enabled: !_iconMa.pressed && dockRoot.isVertical
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        Item {
            id: _iconContainer
            readonly property real popShift: (iconItem.magFactor - 1) * 34
            x: dockRoot.isLeft  ? (12 + popShift)
             : dockRoot.isRight ? (parent.width - width - 12 - popShift)
             : (parent.width - width) / 2
            y: dockRoot.isBottom ? (parent.height - height - 12 - popShift)
             : dockRoot.isTop    ? (12 + popShift)
             : (parent.height - height) / 2
            width:           dockRoot.baseIconSize
            height:          dockRoot.baseIconSize
            transformOrigin: dockRoot.isBottom ? Item.Bottom
                           : dockRoot.isTop    ? Item.Top
                           : dockRoot.isLeft   ? Item.Left
                           : Item.Right
            scale:           iconItem.magFactor
            transform: Translate {
                x: dockRoot.isLeft ? -iconItem.bounce : (dockRoot.isRight ? iconItem.bounce : 0)
                y: dockRoot.isBottom ? iconItem.bounce : (dockRoot.isTop ? -iconItem.bounce : 0)
            }

            Behavior on x {
                NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
            }

            Behavior on y {
                NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
            }

            Behavior on scale {
                NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
            }

            Image {
                id: _iconImg
                anchors.fill:    parent
                anchors.margins: -ShellConfig.options.dockAppearance.iconOverflow
                source:          iconItem.appIconPath
                fillMode:        Image.PreserveAspectFit
                sourceSize:      Qt.size(256, 256)
                smooth:          true
                mipmap:          true
                antialiasing:    true
                visible:         status === Image.Ready && source !== ""
                layer.enabled:   iconItem.folderTag !== "" || ShellConfig.options.dockAppearance.monochromeIcons || ShellConfig.options.dockAppearance.iconTint
                layer.effect: MultiEffect {
                    readonly property bool tagged: iconItem.folderTag !== ""
                    readonly property bool tinted: !tagged && ShellConfig.options.dockAppearance.iconTint
                    readonly property real strength: ShellConfig.options.dockAppearance.iconTintStrength
                    saturation: tagged ? 0 : tinted ? -0.75 * strength : -1
                    colorization: tagged ? 0.72 : tinted ? strength : 0.0
                    brightness: tinted ? 0.14 * strength : 0.0
                    contrast: tinted ? 0.04 * strength : 0.0
                    colorizationColor: tagged ? iconItem.folderTag : ShellConfig.options.dockAppearance.iconTintColor
                }
            }

            Image {
                visible: iconItem.folderEmblem !== "" && status === Image.Ready
                anchors.centerIn: parent
                anchors.verticalCenterOffset: parent.height * 0.06
                width: parent.width * 0.42
                height: width
                source: iconItem.folderEmblem !== "" ? Emojis.cdnUrl(iconItem.folderEmblem) : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
            }

            Rectangle {
                anchors.fill:    parent
                anchors.margins: 2
                radius:          14
                visible:         !_iconImg.visible
                color: {
                    var pal = ["#FF6B6B","#FF9F43","#FECA57","#48DBFB",
                               "#1DD1A1","#54A0FF","#5F27CD","#FF9FF3","#00D2D3","#C8D6E5"]
                    var idx = 0
                    for (var i = 0; i < iconItem.appName.length; i++)
                        idx = (idx + iconItem.appName.charCodeAt(i)) % pal.length
                    return pal[idx]
                }
                Text {
                    anchors.centerIn: parent
                    text:             iconItem.appName.length > 0
                                      ? iconItem.appName[0].toUpperCase() : "?"
                    color: Theme.ink(parent, false)
                    font.pixelSize:   22
                    font.weight:      Font.Bold
                    renderType:       Text.NativeRendering
                }
            }

            Rectangle {
                anchors.fill:    parent
                anchors.margins: 2
                radius:          14
                color:           "#28ffffff"
                visible:         _iconMa.containsMouse
            }

            MouseArea {
                id: _iconMa
                property bool _dragArmed: false
                anchors.fill:    parent
                hoverEnabled:    true
                cursorShape:     Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                property real _pressLocalX:    0
                property int  _dragStartIndex: -1
                property real _appliedOffsetPx: 0
                onClicked: iconItem.clicked()
                onPressed: function(mouse) {
                    _dragArmed       = false
                    _pressLocalX     = dockRoot.isVertical ? mouse.y : mouse.x
                    _dragStartIndex  = iconItem.orderIndex
                    _appliedOffsetPx = 0
                }
                onCanceled: {
                    _dragArmed = false
                    dockRoot.reorderDragActive = false
                    dockRoot.dragListId        = 0
                    dockRoot.dragFromIndex     = -1
                    dockRoot.dragToIndex       = -1
                }
                onPositionChanged: function(mouse) {
                    if (!iconItem.reorderable || !pressed) return
                    var coord = dockRoot.isVertical ? mouse.y : mouse.x
                    if (!_dragArmed) {
                        if (Math.abs(coord - _pressLocalX) < 6) return
                        _dragArmed = true
                        dockRoot.reorderDragActive = true
                        dockRoot.dragListId        = iconItem.dragGroupId
                        dockRoot.dragFromIndex      = _dragStartIndex
                        dockRoot.dragToIndex        = _dragStartIndex
                    }
                    var correctedX  = coord + _appliedOffsetPx
                    var deltaX      = correctedX - _pressLocalX
                    var rawSlots    = deltaX / iconItem.slotWidth
                    var currentSlots = dockRoot.dragToIndex - _dragStartIndex
                    var margin      = 0.18
                    var newSlots    = currentSlots
                    if (rawSlots > currentSlots + 0.5 + margin || rawSlots < currentSlots - 0.5 - margin)
                        newSlots = Math.round(rawSlots)
                    var rawTarget  = _dragStartIndex + newSlots
                    var clamped    = Math.max(0, Math.min(rawTarget, iconItem.maxOrderIndex))
                    dockRoot.dragToIndex = clamped
                    _appliedOffsetPx = (clamped - _dragStartIndex) * iconItem.slotWidth
                }
                onReleased: function(mouse) {
                    var doReorder = _dragArmed && iconItem.reorderable && dockRoot.dragToIndex !== _dragStartIndex
                    var fromIdx   = _dragStartIndex
                    var toIdx     = dockRoot.dragToIndex
                    var groupId   = iconItem.dragGroupId
                    _dragArmed = false
                    dockRoot.reorderDragActive = false
                    dockRoot.dragListId        = 0
                    dockRoot.dragFromIndex     = -1
                    dockRoot.dragToIndex       = -1
                    if (doReorder) {
                        Qt.callLater(function() {
                            if (groupId === 1) dockRoot.reorderPinnedApps(fromIdx, toIdx)
                            else if (groupId === 2) dockRoot.reorderPinnedFiles(fromIdx, toIdx)
                        })
                    }
                }
                onContainsMouseChanged: {
                    if (containsMouse) {
                        _tipDelay.restart()
                    } else {
                        _tipDelay.stop()
                        dockRoot.tooltipVisible = false
                    }
                }
            }

            MouseArea {
                id: _iconMaRight
                anchors.fill:    parent
                acceptedButtons: Qt.RightButton
                cursorShape:     Qt.PointingHandCursor
                onClicked: {
                    var pt = iconItem.mapToItem(null, iconItem.width / 2, iconItem.height / 2)
                    dockRoot.openContextMenu(pt.x + iconItem.menuXOffset, pt.y + iconItem.menuYOffset, iconItem.appName, iconItem.groupKey,
                                              iconItem.isPinnedApp, iconItem.instances, iconItem.appIconPath,
                                              iconItem.menuMode)
                }
            }

            Timer {
                id: _tipDelay
                interval: 500
                repeat:   false
                onTriggered: {
                    if (iconItem.tooltipTarget) {
                        var pt = iconItem.mapToItem(iconItem.tooltipTarget,
                                                    iconItem.width / 2, iconItem.height / 2)
                        dockRoot.tooltipCenterX = pt.x
                        dockRoot.tooltipCenterY = pt.y
                    }
                    dockRoot.tooltipText = iconItem.instanceCount > 1
                        ? iconItem.appName + "  (" + iconItem.instanceCount + ")"
                        : iconItem.appName
                    dockRoot.tooltipVisible = true
                }
            }
        }

        Grid {
            columns: dockRoot.isVertical ? 1 : 4
            x: dockRoot.isLeft  ? 1
             : dockRoot.isRight ? (parent.width - width - 1)
             : (parent.width - width) / 2
            y: dockRoot.isTop    ? 1
             : dockRoot.isBottom ? (parent.height - height - 1)
             : (parent.height - height) / 2
            spacing: 3
            visible: iconItem.instanceCount > 0
            Repeater {
                model: Math.min(iconItem.instanceCount, 4)
                delegate: Rectangle {
                    width: 5; height: 5; radius: 2.5
                    color: Theme.pick(Theme.textPrimary, "#e8e8e8"); opacity: 0.88
                }
            }
        }
    }
}
