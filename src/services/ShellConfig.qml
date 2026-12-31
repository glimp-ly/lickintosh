pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    reloadableId: "shellConfig"

    Process {
        running: true
        command: ["mkdir", "-p", Quickshell.env("HOME") + "/.config/lickintosh/core"]
    }

    readonly property string filePath: Quickshell.env("HOME") + "/.config/lickintosh/shell-config.json"
    property alias options: configAdapter

    property bool ready: false

    FileView {
        id: configFileView
        path: root.filePath
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoaded: {
            root.ready = true
            if (configAdapter.spotlight.indexing.wallpaperDir === "~/Pictures/wallpaper") configAdapter.spotlight.indexing.wallpaperDir = "~/Pictures/wallpapers"
            root.seedKeepAwake()
            root.seedCaptureWindows()
            root.seedAutoDarken()
        }
        onLoadFailed: function(error) {
            if (error === FileViewError.FileNotFound) writeAdapter()
        }

        JsonAdapter {
            id: configAdapter

            property JsonObject dock: JsonObject {
                property list<var> pinnedApps: [
                    { "name": "Launchpad", "cmd": "__launchpad__", "icon": "", "iconPath": "", "autostart": false },
                    { "name": "Finder",   "cmd": "dolphin", "icon": "system-file-manager", "iconPath": "", "autostart": false },
                    { "name": "Terminal", "cmd": "kitty",   "icon": "kitty",               "iconPath": "", "autostart": false },
                    { "name": "Browser",  "cmd": "brave",   "icon": "brave-browser",       "iconPath": "", "autostart": false },
                    { "name": "Settings", "cmd": "",        "icon": "preferences-system",  "iconPath": "", "autostart": false }
                ]
                property list<var> pinnedFiles: []
            }

            property JsonObject osk: JsonObject {
                property string layout: ""
            }

            property JsonObject battery: JsonObject {
                property string powerProfile: ""
            }

            property JsonObject topbar: JsonObject {
                property bool notchVisible:      true
                property string notchPosition:   "auto"
                property bool clockVisible:      true
                property bool clockTextVisible:  true
                property bool clockBadgeVisible: true

                property bool batteryVisible:      true
                property bool batteryTextVisible:  true
                property bool batteryIconVisible:  true

                property bool showMicrophone: true
                property bool showBluetooth:  true
                property bool showWifi:       true
                property bool showSystemTray: true
                property bool showControlCenter: true
                property bool showAI:            true
                property bool showSpotlight:     true
                property string clockFormat:  "ddd d MMM HH:mm"
                property int    barHeight:    30
                property string position:     "top"
                property string background:   "none"
                property bool   floating:     false
                property real   backgroundOpacity: 0.85
                property list<string> statusOrder:  []
                property list<string> statusHidden: ["focus", "mirror", "keyboard"]
                property list<string> trayHidden:   []
            }

            property JsonObject windowBars: JsonObject {
                property bool enabled:      true
                property bool buttonsRight: false
            }

            property JsonObject dockAppearance: JsonObject {
                property bool enable:            true
                property bool enabled:           true
                property string position:        "bottom"
                property real height:            52
                property bool hoverToReveal:     true
                property bool monochromeIcons:   false
                property bool iconTint:          false
                property string iconTintColor:   "#0a84ff"
                property real iconTintStrength:  1.0
                property int  iconSize:          46
                property real iconScale:         1.15
                property int  iconOverflow:      4
                property real magnification:     1.50
                property bool magnificationEnabled: true
                property string minimizeEffect:  "genie"
            }

            property JsonObject general: JsonObject {
                property string language: "auto"
                property string keyboardLayout: ""
            }

            property JsonObject menuBar: JsonObject {
                property bool autoHide: false
            }

            property JsonObject appearance: JsonObject {
                property string accentColor:  "#1C7AFF"
                property real   panelOpacity: 0.85
                property bool   reduceMotion: false
                property string windowAnimation: "genie"
                property string mode:         "glass"
                property string blurPreset:   ""
                property real   blurWindowOpacity: 0.80
                property real   blurWindowOpacityInactive: 0.80
                property bool   blurWindows:  false
                property var    blurParams:   ({})
                property var    glassElements: ({})
                property bool   blurLayers:   true
                property bool   blurLayerPopups: true
                property real   layerIgnoreAlpha: 0.05
                property real   blurSurfaceAlpha: 0.30
                property real   glassTintLight: 0.45
                property real   glassTintDark: 0.40
                property bool   glassAutoDarken: true
                property bool   glassAutoDarkenSeeded: false
                property real   glassDarkenThreshold: 0.70
                property real   glassDarkenStrength: 0.50
                property string accentOverride: ""
                property bool   tintedIcons:    false
                property bool   blurApplied:  false
                property string blurStatus:   ""
            }

            property JsonObject spotlight: JsonObject {
                property string hotkey: "Super"

                property JsonObject aliases: JsonObject {
                    property string calc:     "="
                    property string search:   "?"
                    property string wall:     "~"
                    property string emoji:    ":"
                    property string sh:       "$"
                    property string todo:     "+"
                }

                property JsonObject sources: JsonObject {
                    property bool applications: true
                    property bool files:        true
                    property bool actions:      true
                    property bool calculator:   true
                    property bool windows:      true
                }

                property JsonObject clipboard: JsonObject {
                    property bool enableText:  true
                    property bool enableImage: true
                    property int  maxEntries:  60
                }

                property JsonObject indexing: JsonObject {
                    property string wallpaperDir:       "~/Pictures/wallpapers"
                    property list<string> excludePaths: ["node_modules", "target", "dist", "build", "vendor", "venv", "__pycache__"]
                    property int fullReindexHours:       24
                    property int incrementalMinutes:     5
                }

                property list<string> disabledActions: []
            }

            property JsonObject notifications: JsonObject {
                property bool enable:      true
                property int  timeoutSecs: 5
            }

            property JsonObject sound: JsonObject {
                property bool  showOsd:    true
                property real  osdTimeout: 1.5
            }

            property JsonObject wallpaper: JsonObject {
                property string path: ""
                property string videoPath: ""
                property string pathDark: ""
                property string pathLight: ""

                property bool hourlyEnabled: false
                property JsonObject hourly: JsonObject {
                    property string h0: ""
                    property string h1: ""
                    property string h2: ""
                    property string h3: ""
                    property string h4: ""
                    property string h5: ""
                    property string h6: ""
                    property string h7: ""
                    property string h8: ""
                    property string h9: ""
                    property string h10: ""
                    property string h11: ""
                    property string h12: ""
                    property string h13: ""
                    property string h14: ""
                    property string h15: ""
                    property string h16: ""
                    property string h17: ""
                    property string h18: ""
                    property string h19: ""
                    property string h20: ""
                    property string h21: ""
                    property string h22: ""
                    property string h23: ""
                }

                property string lockscreenPath: ""
            }

            property JsonObject glass: JsonObject {
                property bool captureWindows: true
                property bool captureWindowsSeeded: false
                property int captureIntervalMs: 200
                property bool compositorScene: true
                property int captureScale: 1
                property int captureMaxFps: 0
                property bool antiStreakBlur: false
                property string waterStyle: ""
                property real windowOpacity: 1.0
                property var windowOpacityByClass: ({ "kitty": 0.3 })
            }

            property JsonObject lockscreen: JsonObject {
                property int    clockStyle:  0

                property real   clockWeight: 1.0
                property bool   clockLarge:  true

                property bool   showNotifications:         true
                property bool   showNotificationPreviews:  true
                property bool   showMediaPlayer:            true
                property bool   showControlCenter:          true
                property bool   lockAtStartup:              false
            }

            property JsonObject focus: JsonObject {
                property string mode: "dnd"
                property var rules: ({})
            }

            property JsonObject session: JsonObject {
                property bool focus: false
                property bool keepAwake: false
                property bool gameMode: false
                property bool nightShift: false
                property int nightTemperature: 4000
            }

            property JsonObject updates: JsonObject {
                property string channel: ""
            }

            property JsonObject controlCenter: JsonObject {
                property bool keepAwakeSeeded: true
                property list<var> items: [
                    { "uid": "wifiWidget", "type": "wifiWidget", "x": 0, "y": 0 },
                    { "uid": "musicWidget", "type": "musicWidget", "x": 2, "y": 0 },
                    { "uid": "adWidget", "type": "adWidget", "x": 0, "y": 1 },
                    { "uid": "btWidget", "type": "btWidget", "x": 1, "y": 1 },
                    { "uid": "focusWidget", "type": "focusWidget", "x": 0, "y": 2 },
                    { "uid": "stageWidget", "type": "stageWidget", "x": 2, "y": 2 },
                    { "uid": "shareWidget", "type": "shareWidget", "x": 3, "y": 2 },
                    { "uid": "darkWidget", "type": "darkWidget", "x": 0, "y": 3 },
                    { "uid": "calcWidget", "type": "calcWidget", "x": 2, "y": 3 },
                    { "uid": "gameModeWidget", "type": "gameModeWidget", "x": 3, "y": 3 },
                    { "uid": "displayWidget", "type": "displayWidget", "x": 0, "y": 4 },
                    { "uid": "volumeWidget", "type": "volumeWidget", "x": 0, "y": 5 }
                ]
            }

            property JsonObject hotCorners: JsonObject {
                property string topLeft: "none"
                property string topRight: "none"
                property string bottomLeft: "none"
                property string bottomRight: "none"
            }

            property JsonObject automations: JsonObject {
                property list<var> items: []
            }

            property JsonObject shortcuts: JsonObject {
                property list<var> items: []
            }
        }
    }

    readonly property var pinnedApps:  options.dock.pinnedApps
    readonly property var pinnedFiles: options.dock.pinnedFiles

    function ccWidgetVisible(type) {
        var list = root.options.controlCenter.items
        for (var i = 0; i < list.length; i++) {
            if (list[i].type === type) return true
        }
        return false
    }

    function seedAutoDarken() {
        if (root.options.appearance.glassAutoDarkenSeeded) return
        root.options.appearance.glassAutoDarken = true
        root.options.appearance.glassAutoDarkenSeeded = true
    }

    function seedCaptureWindows() {
        if (root.options.glass.captureWindowsSeeded) return
        root.options.glass.captureWindows = true
        root.options.glass.captureWindowsSeeded = true
    }

    function seedKeepAwake() {
        if (root.options.controlCenter.keepAwakeSeeded) return
        root.setCcWidgetVisible("keepAwakeWidget", true)
        root.options.controlCenter.keepAwakeSeeded = true
    }

    function setCcWidgetVisible(type, visible) {
        var list = root.options.controlCenter.items.slice()
        if (visible) {
            if (root.ccWidgetVisible(type)) return
            list.push({ uid: type + "_" + Date.now(), type: type })
        } else {
            list = list.filter(function(item) { return item.type !== type })
        }
        root.options.controlCenter.items = list
    }

    readonly property string powerProfile: options.battery.powerProfile

    function setPowerProfile(profileId) {
        root.options.battery.powerProfile = profileId
        _setProfileProc.command = ["powerprofilesctl", "set", profileId]
        _setProfileProc.running = true
    }

    Process {
        id: _setProfileProc
    }

    Process {
        id: _getProfileProc
        command: ["powerprofilesctl", "get"]
        stdout: SplitParser {
            onRead: function(data) {
                var val = data.trim()
                if (val.length > 0 && val !== root.options.battery.powerProfile) {
                    root.options.battery.powerProfile = val
                }
            }
        }
    }

    property var previousSample: ({})
    property double previousTimestamp: 0
    property double memTotalKb: 1
    property var topConsumers: []
    readonly property bool hasCollectedOnce: root.previousTimestamp > 0

    function formatMemory(mb) {
        if (mb >= 1024) return (mb / 1024).toFixed(1) + " GB"
        return Math.round(mb) + " MB"
    }

    Process {
        id: _memTotalProc
        command: ["bash", "-c", "awk '/^MemTotal:/{print $2}' /proc/meminfo"]
        stdout: SplitParser {
            onRead: function(data) {
                var v = parseFloat(data.trim())
                if (v > 0) root.memTotalKb = v
            }
        }
    }

    Process {
        id: _sampleProc
        command: ["bash", Quickshell.shellDir + "/tools/energy-usage/sample-processes.sh"]
        property var pending: ({})
        stdout: SplitParser {
            onRead: function(data) {
                var line = data.trim()
                if (line.length === 0) return
                var parts = line.split(";")
                if (parts.length === 4) {
                    _sampleProc.pending[parts[0]] = {
                        cpu:  parseFloat(parts[1]),
                        rss:  parseFloat(parts[2]),
                        swap: parseFloat(parts[3])
                    }
                }
            }
        }
        onExited: function() {
            var now = Date.now()
            var current = _sampleProc.pending
            _sampleProc.pending = ({})

            if (root.previousTimestamp > 0) {
                var elapsedSec = (now - root.previousTimestamp) / 1000
                if (elapsedSec > 0.2) {
                    var results = []
                    for (var key in current) {
                        var prev = root.previousSample[key]
                        if (prev) {
                            var deltaTicks = current[key].cpu - prev.cpu
                            if (deltaTicks < 0) deltaTicks = 0
                            var cpuPct = (deltaTicks / 100) / elapsedSec * 100
                            var rssMb  = current[key].rss / 1024
                            var swapMb = current[key].swap / 1024
                            if (cpuPct > 0.3 || rssMb > 50) {
                                results.push({
                                    name:  key,
                                    cpu:   cpuPct,
                                    rssMb: rssMb,
                                    swap:  swapMb,
                                    icon:  IconResolver.byName(key)
                                })
                            }
                        }
                    }
                    results.sort(function(a, b) { return b.rssMb - a.rssMb })
                    root.topConsumers = results.slice(0, 3)
                }
            }

            root.previousSample   = current
            root.previousTimestamp = now
        }
    }

    property int samplingUsers: 0

    function acquireSampling() { root.samplingUsers += 1 }
    function releaseSampling() {
        root.samplingUsers = Math.max(0, root.samplingUsers - 1)
        if (root.samplingUsers === 0) {
            root.previousSample = ({})
            root.previousTimestamp = 0
            root.topConsumers = []
        }
    }

    Timer {
        interval: 3000
        running: root.samplingUsers > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!_sampleProc.running) _sampleProc.running = true
        }
    }

    Component.onCompleted: {
        _memTotalProc.running = true
        _getProfileProc.running = true
    }
}
