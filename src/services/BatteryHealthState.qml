pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    reloadableId: "batteryHealthState"

    property real energyFull:       0
    property real energyFullDesign: 0
    readonly property real healthPercent: energyFullDesign > 0
                                           ? Math.round((energyFull / energyFullDesign) * 100)
                                           : 100
    readonly property string healthLabel: {
        if (energyFullDesign <= 0) return I18n.tr("Inconnu")
        if (healthPercent >= 80) return I18n.tr("Normal")
        if (healthPercent >= 60) return I18n.tr("Réduite")
        return I18n.tr("Service requis")
    }

    property string batteryDevicePath: ""

    Process {
        id: _findDevice
        running: true
        command: ["sh", "-c", "upower -e 2>/dev/null | grep -i BAT | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                var path = text.trim()
                if (path.length > 0) {
                    root.batteryDevicePath = path
                    _healthProc.running = true
                }
            }
        }
    }

    Process {
        id: _healthProc
        command: ["sh", "-c", "upower -i '" + root.batteryDevicePath.replace(/'/g, "'\\''") + "' 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim()
                    if (line.indexOf("energy-full:") === 0 && line.indexOf("energy-full-design") === -1) {
                        root.energyFull = parseFloat(line.replace("energy-full:", "").trim())
                    } else if (line.indexOf("energy-full-design:") === 0) {
                        root.energyFullDesign = parseFloat(line.replace("energy-full-design:", "").trim())
                    }
                }
            }
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            if (root.batteryDevicePath !== "") _healthProc.running = true
        }
    }

    property bool   chargeLimitSupported: false
    property string chargeLimitPath: ""
    property int    chargeLimitValue: 100

    Process {
        id: _findChargeLimitPath
        running: true
        command: ["sh", "-c",
            "for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do " +
            "if [ -r \"$f\" ]; then echo \"$f\"; break; fi; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var path = text.trim()
                if (path.length > 0) {
                    root.chargeLimitPath      = path
                    root.chargeLimitSupported = true
                    _readChargeLimit.running  = true
                }
            }
        }
    }

    Process {
        id: _readChargeLimit
        command: ["cat", root.chargeLimitPath]
        stdout: StdioCollector {
            onStreamFinished: {
                var v = parseInt(text.trim())
                if (!isNaN(v)) root.chargeLimitValue = v
            }
        }
    }

    property int _pendingChargeLimit: -1

    function setChargeLimit(percent) {
        if (!root.chargeLimitSupported) return
        var v = Math.max(1, Math.min(100, Math.round(percent)))
        root.chargeLimitValue = v
        root._pendingChargeLimit = v
        _chargeLimitDebounce.restart()
    }

    Timer {
        id: _chargeLimitDebounce
        interval: 400
        repeat: false
        onTriggered: {
            if (_writeChargeLimit.running || root._pendingChargeLimit < 0) return
            var v = root._pendingChargeLimit
            root._pendingChargeLimit = -1
            _writeChargeLimit.command = ["sh", "-c",
                "f=\"$1\"; v=\"$2\"; " +
                "if [ -w \"$f\" ]; then printf '%s\\n' \"$v\" > \"$f\"; " +
                "else printf '%s\\n' \"$v\" | pkexec tee \"$f\" >/dev/null; fi",
                "sh", root.chargeLimitPath, String(v)]
            _writeChargeLimit.running = true
        }
    }

    Process {
        id: _writeChargeLimit
        onExited: {
            if (root._pendingChargeLimit >= 0) _chargeLimitDebounce.restart()
        }
    }

    property string lowPowerRule: "never"
    property bool   onBattery: false

    Process {
        id: _acStateProc
        command: ["sh", "-c", "upower -i '" + root.batteryDevicePath.replace(/'/g, "'\\''") + "' 2>/dev/null | grep -i 'state:' | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                var isDischarging = text.toLowerCase().indexOf("discharging") !== -1
                if (isDischarging !== root.onBattery) {
                    root.onBattery = isDischarging
                    root._applyLowPowerRule()
                }
            }
        }
    }

    Timer {
        interval: 30000
        running: root.batteryDevicePath !== ""
        repeat: true
        onTriggered: if (!_acStateProc.running) _acStateProc.running = true
    }

    function setLowPowerRule(rule) {
        root.lowPowerRule = rule
        root._applyLowPowerRule()
    }

    function _applyLowPowerRule() {
        if (root.lowPowerRule === "never") return
        var wantPowerSaver = false
        switch (root.lowPowerRule) {
            case "always":       wantPowerSaver = true; break
            case "only-battery": wantPowerSaver = root.onBattery; break
            case "only-ac":      wantPowerSaver = !root.onBattery; break
            default:             return
        }
        _setProfileProc.command = ["powerprofilesctl", "set", wantPowerSaver ? "power-saver" : "balanced"]
        _setProfileProc.running = true
    }

    Process {
        id: _setProfileProc
    }
}
