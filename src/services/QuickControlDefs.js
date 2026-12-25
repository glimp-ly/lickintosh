.pragma library

function sq(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'"
}

function defs(tr) {
    var kbd = "brightnessctl -d '*kbd_backlight*'"
    return {
        airplaneWidget: {
            title: "Mode avion", icon: "notch/airplane-mode.svg", category: "connectivity",
            avail: "command -v rfkill",
            state: "rfkill list wifi 2>/dev/null | grep -q 'Soft blocked: yes' && rfkill list bluetooth 2>/dev/null | grep -q 'Soft blocked: yes'",
            on: "rfkill block all", off: "rfkill unblock all"
        },
        hotspotWidget: {
            title: "Partage de connexion", icon: "notch/share.svg", category: "connectivity",
            avail: "command -v nmcli",
            state: "nmcli -t -f NAME,TYPE connection show --active | grep -q '^Hotspot:'",
            on: "f=\"$HOME/.config/lickintosh/hotspot.psk\"; mkdir -p \"$(dirname \"$f\")\"; " +
                "[ -s \"$f\" ] || { tr -dc 'A-Za-z0-9' </dev/urandom | head -c 12 > \"$f\"; chmod 600 \"$f\"; }; " +
                "ssid=\"$(uname -n 2>/dev/null || cat /etc/hostname 2>/dev/null)\"; ssid=\"${ssid:-Lickintosh}\"; psk=\"$(cat \"$f\")\"; " +
                "dev=\"$(nmcli -t -f DEVICE,TYPE device | awk -F: '$2==\"wifi\"{print $1; exit}')\"; " +
                "nmcli connection delete Hotspot >/dev/null 2>&1; " +
                "if [ -n \"$dev\" ] && nmcli device wifi hotspot ifname \"$dev\" con-name Hotspot ssid \"$ssid\" password \"$psk\" >/dev/null 2>&1; then " +
                "nmcli connection modify Hotspot connection.autoconnect no >/dev/null 2>&1; " +
                "notify-send " + sq(tr("Partage de connexion")) + " \"$ssid / $psk\"; " +
                "else notify-send " + sq(tr("Partage de connexion")) + " " + sq(tr("Impossible d'activer le point d'accès")) + "; fi",
            off: "nmcli connection down Hotspot"
        },
        vpnWidget: {
            title: "VPN", icon: "notch/shield.svg", category: "connectivity",
            avail: "command -v nmcli",
            state: "nmcli -t -f TYPE,STATE connection show --active | grep -Eq '^(vpn|wireguard):'",
            on: "n=$(nmcli -t -f NAME,TYPE connection show | grep -E ':(vpn|wireguard)$' | head -1 | cut -d: -f1); if [ -n \"$n\" ]; then nmcli connection up \"$n\"; else notify-send VPN " + sq(tr("Aucune connexion VPN configurée dans NetworkManager")) + "; fi",
            off: "nmcli -t -f NAME,TYPE connection show --active | grep -E ':(vpn|wireguard)$' | cut -d: -f1 | while read -r n; do nmcli connection down \"$n\"; done"
        },
        kbdLightWidget: {
            title: "Luminosité du clavier", icon: "notch/type.svg", category: "display",
            avail: "brightnessctl -l 2>/dev/null | grep -q kbd_backlight",
            state: "[ \"$(" + kbd + " -m 2>/dev/null | cut -d, -f4)\" != 0% ]",
            on: kbd + " set 100%", off: kbd + " set 0"
        },
        zoomWidget: {
            title: "Zoom", icon: "notch/zoom-in.svg", category: "display",
            avail: "command -v hyprctl",
            state: "hyprctl getoption cursor:zoom_factor -j 2>/dev/null | grep -Eq '\"float\": *([2-9]|1\\.[1-9])'",
            on: "hyprctl eval 'hl.config({ cursor = { zoom_factor = 2.0 } })'",
            off: "hyprctl eval 'hl.config({ cursor = { zoom_factor = 1.0 } })'"
        },
        displaySleepWidget: {
            title: "Mettre l'écran en veille", icon: "notch/monitor.svg", category: "display", kind: "action",
            avail: "command -v hyprctl",
            cmd: "sleep 0.4; hyprctl dispatch dpms off >/dev/null 2>&1; hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })' >/dev/null 2>&1"
        },
        lockWidget: {
            title: "Verrouiller", icon: "notch/key.svg", category: "utilities", kind: "action",
            avail: "command -v hyprctl",
            cmd: "hyprctl dispatch 'hl.dsp.global(\"lickintosh:lock\")'"
        },
        screenReaderWidget: {
            title: "Lecteur d'écran", icon: "notch/eye.svg", category: "utilities",
            avail: "command -v orca",
            state: "pgrep -x orca",
            on: "setsid orca >/dev/null 2>&1 &", off: "pkill -x orca"
        },
        onScreenKeyboardWidget: {
            title: "Clavier visuel", icon: "notch/type.svg", category: "utilities", kind: "action", internal: "osk",
            avail: "command -v ydotool",
            cmd: "true"
        },
        switchUserWidget: {
            title: "Changer d'utilisateur", icon: "notch/users.svg", category: "utilities", kind: "action",
            avail: "command -v dm-tool",
            cmd: "dm-tool switch-to-greeter"
        },
        voiceMemoWidget: {
            title: "Dictaphone", icon: "notch/mic.svg", category: "utilities", kind: "memo",
            avail: "command -v pw-record",
            cmd: "mkdir -p \"$HOME/Music/Dictaphone\" && exec pw-record --rate 48000 --channels 1 \"$HOME/Music/Dictaphone/memo-$(date +%F_%H-%M-%S).wav\""
        },
        clipboardWidget: {
            title: "Presse-papiers", icon: "notch/clipboard.svg", category: "utilities", kind: "action", internal: "clipboard",
            avail: "true",
            cmd: "true"
        },
        mirrorScreenWidget: {
            title: "Recopie d'écran", icon: "notch/monitor.svg", category: "display", kind: "action", internal: "monitors",
            avail: "command -v hyprctl",
            cmd: "true"
        },
        remoteShareWidget: {
            title: "Partage d'écran à distance", icon: "notch/share-2.svg", category: "screen",
            avail: "command -v wayvnc",
            state: "pgrep -x wayvnc",
            on: "setsid wayvnc 0.0.0.0 >/dev/null 2>&1 &",
            off: "pkill -x wayvnc"
        },
        windowLayoutWidget: {
            title: "Disposition des fenêtres", icon: "notch/layout.svg", category: "display", kind: "action",
            avail: "command -v hyprctl",
            cmd: "cur=$(hyprctl getoption general:layout -j 2>/dev/null | jq -r '.str // \"dwindle\"'); if [ \"$cur\" = master ]; then hyprctl eval 'hl.config({ general = { layout = \"dwindle\" } })'; else hyprctl eval 'hl.config({ general = { layout = \"master\" } })'; fi"
        },
        musicRecogWidget: {
            title: "Reconnaissance musicale", icon: "notch/music.svg", category: "media", kind: "action",
            avail: "command -v songrec || command -v mousai",
            cmd: "if command -v mousai >/dev/null 2>&1; then setsid mousai >/dev/null 2>&1 & elif command -v songrec >/dev/null 2>&1; then setsid songrec >/dev/null 2>&1 & fi"
        },
        micMuteWidget: {
            title: "Micro", icon: "notch/mic-off.svg", category: "media",
            avail: "command -v wpctl",
            state: "wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | grep -q MUTED",
            on: "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 1",
            off: "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0"
        },
        colorFilterWidget: {
            title: "Filtres de couleur", icon: "notch/droplet.svg", category: "display",
            avail: "command -v hyprshade",
            state: "test -n \"$(hyprshade current 2>/dev/null)\"",
            on: "hyprshade on vibrance >/dev/null 2>&1 || hyprshade auto >/dev/null 2>&1",
            off: "hyprshade off"
        },
        liveCaptionsWidget: {
            title: "Sous-titres en direct", icon: "notch/message-square.svg", category: "utilities",
            avail: "command -v livecaptions",
            state: "pgrep -x livecaptions",
            on: "setsid livecaptions >/dev/null 2>&1 &",
            off: "pkill -x livecaptions"
        },
        quickNoteWidget: {
            title: "Note rapide", icon: "notch/edit-3.svg", category: "utilities", kind: "action", internal: "note",
            avail: "true",
            cmd: "true"
        },
        shortcutsWidget: {
            title: "Raccourcis", icon: "notch/command.svg", category: "utilities", kind: "action", internal: "shortcuts",
            avail: "true",
            cmd: "true"
        },
        weatherTileWidget: {
            title: "Météo", icon: "notch/cloud.svg", category: "utilities", kind: "action", internal: "weather",
            avail: "true",
            cmd: "true"
        },
        translateTileWidget: {
            title: "Traduction", icon: "notch/globe.svg", category: "utilities", kind: "action", internal: "translate",
            avail: "true",
            cmd: "true"
        },
        airpodsWidget: {
            title: "Audio Bluetooth", icon: "notch/headphones.svg", category: "connectivity", kind: "action", internal: "bluetooth",
            avail: "command -v bluetoothctl",
            cmd: "true"
        }
    }
}

function statusScript(d) {
    var out = []
    for (var id in d) {
        var c = d[id]
        if (c.kind === "action" || c.kind === "memo") {
            out.push("if { " + c.avail + "; } >/dev/null 2>&1; then echo " + id + "=ok; else echo " + id + "=na; fi")
        } else {
            out.push("if { " + c.avail + "; } >/dev/null 2>&1; then if { " + c.state + "; } >/dev/null 2>&1; then echo " + id + "=on; else echo " + id + "=off; fi; else echo " + id + "=na; fi")
        }
    }
    return out.join("\n")
}

function parseLine(line) {
    var i = String(line).indexOf("=")
    if (i < 1) return null
    return { id: line.slice(0, i), state: line.slice(i + 1).trim() }
}
