pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || (home + "/.local/share")) + "/lickintosh"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/lickintosh"
    readonly property string shellInstallDir: home + "/.config/quickshell/lickintosh"
    readonly property string repoFromFile: repoFile.loaded ? repoFile.text().trim() : ""
    readonly property string script: Quickshell.env("LICKINTOSH_SETUP") || ((repoFromFile !== "" ? repoFromFile : Quickshell.shellDir + "/..") + "/setup.fish")
    readonly property string repoDir: script.substring(0, script.lastIndexOf("/"))
    readonly property string projectUrl: "https://github.com/kelian-4/lickintosh"

    property bool installed: false
    property bool busy: false
    property double runStartedMs: 0
    property double lastOutputMs: 0
    property int elapsedSecs: 0
    property int idleSecs: 0
    property string currentStep: ""
    property double stepStartMs: 0
    property int stepSecs: 0
    property int stepEstSecs: 0
    property int totalEstSecs: 0
    property string runKind: ""
    property string notice: ""
    property bool optLaunch: true
    property bool keepHypr: false
    property bool optHyprpm: true
    property bool optHyprbars: true
    property string chosenChannel: ""
    property string currentBranch: ""
    readonly property string savedChannel: ShellConfig.options.updates.channel
    readonly property string branch: root.chosenChannel !== "" ? root.chosenChannel
        : (root.channels.indexOf(root.savedChannel) >= 0 ? root.savedChannel
        : (root.channels.indexOf(root.currentBranch) >= 0 ? root.currentBranch : "main"))
    readonly property var channels: ["main", "dev", "liquidglass-recherche"]

    property string devMode: "branch"
    property string devValue: ""
    property string devCommit: ""
    property int devDirty: 0
    readonly property bool devValid: devMode === "local"
        || (devMode === "pr" && /^[0-9]{1,6}$/.test(devValue))
        || (devMode === "branch" && /^[A-Za-z0-9][A-Za-z0-9._\/-]{0,100}$/.test(devValue) && devValue.indexOf("..") < 0)

    function readDevInfo() {
        if (devInfoProc.running) return
        devInfoProc.buf = ""
        devInfoProc.command = ["sh", "-c", "c=$(git -C \"$1\" rev-parse --short HEAD) || exit 1; echo \"$c\"; git -C \"$1\" status --porcelain | wc -l", "sh", repoDir]
        devInfoProc.running = true
    }

    function devRun(kind, args) {
        var script = polkitAgent + "t=" + q(shellInstallDir + "/tools/lickintosh-dev") + "; [ -f \"$t\" ] || t=" + q(repoDir + "/src/tools/lickintosh-dev") + "; [ -f \"$t\" ] || { echo 'lickintosh-dev introuvable : mets a jour avec setup.fish'; exit 1; }; export LICKINTOSH_REPO=" + q(repoDir) + " LICKINTOSH_ROOT_CMD=pkexec; exec sh \"$t\" \"$@\""
        runMain(kind, ["sh", "-c", script, "sh"].concat(args))
    }

    function devInstall() {
        if (busy || !devValid) return
        var args = ["install", devMode]
        if (devMode !== "local") args.push(devValue)
        devRun("dev", args)
    }
    function devCtl(kind, action) { devRun(kind, [action]) }
    function devStart() { devCtl("devstart", "start") }
    function devStable() { devCtl("devstable", "stable") }
    function devPlugin() { devCtl("devplugin", "plugin") }

    function openShellLog() { openPath(stateDir + "/shell.log") }
    function openDevLog() { openPath(stateDir + "/shell-dev.log") }

    function setChannel(b) {
        root.chosenChannel = b
        ShellConfig.options.updates.channel = b
    }
    property string pendingRun: ""
    signal pageRequested(string page)
    function requestPage(page) { pageRequested(page) }

    property var plan: null
    property bool planBusy: false
    property string planError: ""
    property bool depsRunning: false
    property string depsLog: ""
    property string depsResult: ""

    property bool logEmpty: true
    readonly property ListModel logModel: ListModel {}
    property var pendingLines: []
    signal logChanged()

    readonly property var groups: [
        { name: "Le shell", about: "Quickshell, le moteur qui fait tourner toute l'interface",
          pkgs: ["quickshell"] },
        { name: "Images et liens", about: "Miniatures de fonds d'écran, images, liens et dossiers utilisateur",
          pkgs: ["imagemagick", "curl", "jq", "xdg-utils", "xdg-user-dirs"] },
        { name: "Captures et couleurs", about: "Captures d'écran, pipette à couleurs et presse-papiers",
          pkgs: ["grim", "slurp", "hyprpicker", "wl-clipboard"] },
        { name: "Contrôles système", about: "Son, luminosité, médias, Bluetooth, Wi-Fi, batterie et profils d'énergie",
          pkgs: ["pipewire", "wireplumber", "brightnessctl", "playerctl", "networkmanager", "bluez", "upower", "power-profiles-daemon"] }
    ]

    function stateOf(p) {
        if (!plan) return ""
        if (!plan.supported) return "manual"
        if (plan.have && plan.have.indexOf(p) >= 0) return "installed"
        var sk = plan.skipped || []
        for (var i = 0; i < sk.length; i++) if (String(sk[i]).split("|")[0] === p) return "skipped"
        if (plan.repo && plan.repo.indexOf(p) >= 0) return "install"
        return "installed"
    }

    function reasonOf(p) {
        var sk = plan ? (plan.skipped || []) : []
        for (var i = 0; i < sk.length; i++) {
            var r = String(sk[i]).split("|")
            if (r[0] === p) return r[1] || ""
        }
        return ""
    }

    readonly property var otherPkgs: {
        if (!plan || !plan.supported) return []
        var known = {}, out = [], g, i, j
        for (g = 0; g < groups.length; g++) for (j = 0; j < groups[g].pkgs.length; j++) known[groups[g].pkgs[j]] = true
        var lists = [plan.have || [], plan.repo || []]
        for (i = 0; i < lists.length; i++) for (j = 0; j < lists[i].length; j++) {
            if (!known[lists[i][j]]) { known[lists[i][j]] = true; out.push(lists[i][j]) }
        }
        return out
    }

    readonly property int missing: plan && plan.supported && plan.repo ? plan.repo.length : 0

    function clean(s) { return String(s).replace(/\x1b\[[0-9;]*[A-Za-z]/g, "").replace(/\r/g, "") }

    function classify(l) {
        if (/^==>/.test(l)) return "step"
        if (/^\s*\[ok\]/.test(l) || /Aucun probleme detecte|Quickshell lance|Termine\./.test(l)) return "ok"
        if (/^\s*\[!!\]/.test(l) || /probleme\(s\) a regler|problem\(s\) to fix|problema\(s\) por resolver|indisponible|unavailable|no disponible|manque :|missing:|falta:/.test(l)) return "warn"
        if (/^\s*\[\.\.\]/.test(l) || /^\s*-\s/.test(l)) return "dim"
        return "n"
    }

    function clearLog() {
        pendingLines = []
        logModel.clear()
        logEmpty = true
        logChanged()
    }

    function fmtDuration(secs) {
        var m = Math.floor(secs / 60)
        var r = secs % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }

    function onLine(d) {
        lastOutputMs = Date.now()
        pendingLines.push(d)
        if (!flushTimer.running) flushTimer.start()
    }

    function flushLog() {
        var raw = pendingLines
        pendingLines = []
        if (raw.length > 400) raw = raw.slice(-400)
        for (var i = 0; i < raw.length; i++) {
            var t = clean(raw[i])
            if (t.trim() === "") continue
            var est = /^@@est (\d+) (\d+)/.exec(t)
            if (est) {
                stepEstSecs = parseInt(est[1])
                totalEstSecs = parseInt(est[2])
                continue
            }
            if (/^==>/.test(t)) {
                currentStep = t.replace(/^==>\s*/, "").replace(/\s*\[\d+:\d+\]$/, "")
                stepStartMs = Date.now()
                stepSecs = 0
                stepEstSecs = 0
            }
            logModel.append({ line: t, kind: classify(t) })
        }
        var extra = logModel.count - 400
        if (extra > 0) logModel.remove(0, extra)
        logEmpty = logModel.count === 0
        logChanged()
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.busy
        onTriggered: {
            var now = Date.now()
            root.elapsedSecs = Math.floor((now - root.runStartedMs) / 1000)
            root.idleSecs = Math.floor((now - root.lastOutputMs) / 1000)
            root.stepSecs = Math.floor((now - root.stepStartMs) / 1000)
        }
    }

    Timer {
        id: flushTimer
        interval: 120
        repeat: false
        onTriggered: root.flushLog()
    }

    function sh(args) { return ["fish", script].concat(args) }
    function shRoot(args) { return ["sh", "-c", polkitAgent + "LICKINTOSH_ROOT_CMD=pkexec exec fish \"$@\"", "sh", script].concat(args) }
    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    function runMain(kind, cmd) {
        if (busy) return
        clearLog()
        notice = ""
        runKind = kind
        runStartedMs = Date.now()
        lastOutputMs = runStartedMs
        elapsedSecs = 0
        idleSecs = 0
        currentStep = ""
        stepStartMs = runStartedMs
        stepSecs = 0
        stepEstSecs = 0
        totalEstSecs = 0
        busy = true
        runner.command = ["setsid"].concat(cmd)
        runner.running = true
    }

    function stopRunning() {
        var groups = [runner, depsProc].filter(p => p.running).map(p => String(p.processId))
        if (groups.length > 0)
            Quickshell.execDetached(["sh", "-c", "for p; do kill -s TERM -- \"-$p\" 2>/dev/null; done", "sh"].concat(groups))
    }

    function installArgs() {
        var a = ["--cli", "-y"]
        if (!optLaunch) a.push("--no-launch")
        if (keepHypr) a.push("--no-hypr")
        if (!optHyprpm) a.push("--plugin-local")
        a.push(optHyprbars ? "--hyprbars" : "--no-hyprbars")
        return a
    }

    function readBranch() {
        if (branchProc.running) return
        branchProc.buf = ""
        branchProc.command = ["git", "-C", repoDir, "rev-parse", "--abbrev-ref", "HEAD"]
        branchProc.running = true
    }
    onRepoDirChanged: { readBranch(); readDevInfo() }

    function requestRun(kind) { if (!busy) pendingRun = kind }
    function cancelRun() { pendingRun = "" }
    function confirmRun(keep) {
        var k = pendingRun
        pendingRun = ""
        keepHypr = keep
        if (k === "install") install()
        else if (k === "update") update()
    }

    function install() { runMain("install", shRoot(installArgs().concat(["--reinstall"]))) }
    function update() {
        var b = branch !== "" ? branch : "main"
        runMain("update", ["sh", "-c", polkitAgent + "git -C \"$1\" fetch -q origin \"$2\" && git -C \"$1\" checkout -q \"$2\" && git -C \"$1\" pull -q --ff-only origin \"$2\" && LICKINTOSH_ROOT_CMD=pkexec fish \"$1/setup.fish\" --cli -y --no-launch" + (keepHypr ? " --no-hypr" : "") + (optHyprpm ? "" : " --plugin-local") + (optHyprbars ? " --hyprbars" : " --no-hyprbars"), "sh", repoDir, b])
    }
    function rebuildPlugin() { runMain("plugin", ["env", "LICKINTOSH_REPO=" + repoDir, "sh", repoDir + "/src/tools/lickintosh-plugin", "rebuild"]) }
    function doctor() { runMain("doctor", sh(["--doctor"])) }
    function uninstall() { runMain("uninstall", sh(["--uninstall", "-y"])) }

    function runPlan() {
        if (planBusy) return
        planBusy = true
        plan = null
        planProc.buf = ""
        planProc.command = sh(["--deps-plan"])
        planProc.running = true
    }

    readonly property string polkitAgent:
        "agent() { pgrep -f '^(/[^ ]*/)?(hyprpolkitagent|polkit-gnome-authentication-agent-1|polkit-kde-authentication-agent-1|lxqt-policykit-agent|polkit-mate-authentication-agent-1|xfce-polkit|lxpolkit)' >/dev/null; }; " +
        "agent || { systemctl --user start hyprpolkitagent >/dev/null 2>&1; sleep 1; }; " +
        "agent || for b in /usr/lib/hyprpolkitagent/hyprpolkitagent /usr/libexec/hyprpolkitagent /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 /usr/libexec/polkit-gnome-authentication-agent-1 /usr/lib/polkit-kde-authentication-agent-1 /usr/lib/x86_64-linux-gnu/libexec/polkit-kde-authentication-agent-1; do " +
        "if [ -x \"$b\" ]; then setsid \"$b\" >/dev/null 2>&1 & sleep 2; break; fi; done; "
    readonly property string polkitPrelude:
        polkitAgent +
        "agent || { echo \"Aucun agent polkit actif : installe hyprpolkitagent ou lance ./setup.fish dans un terminal\"; echo \"[exit 1]\"; exit 1; }; "

    function installDeps() {
        if (!plan || missing === 0 || depsRunning) return
        depsRunning = true
        depsResult = ""
        depsLog = ""
        depsProc.command = ["setsid", "sh", "-c", root.polkitPrelude + "LICKINTOSH_ROOT_CMD=pkexec fish \"$1\" --cli -y --deps-only 2>&1; echo \"[exit $?]\"", "sh", script]
        depsProc.running = true
    }

    function detached(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }
    readonly property string startCmd: "setsid sh " + q(shellInstallDir + "/tools/lickintosh-start") + " >/dev/null 2>&1 &"
    function startShell() { detached(startCmd) }
    function stopShell() { detached("pkill -f '[l]ickintosh-start'; qs -c lickintosh kill") }
    function restartShell() { detached("qs -c lickintosh kill >/dev/null 2>&1; sleep 1; " + startCmd) }
    function lockScreen() { detached("qs -c lickintosh ipc call lock lock") }
    function openPath(p) { Quickshell.execDetached(["xdg-open", p]) }

    Process {
        id: runner
        environment: ({ LICKINTOSH_LANG: I18n.lang, LICKINTOSH_PROGRESS: "1" })
        stdout: SplitParser { onRead: d => root.onLine(d) }
        stderr: SplitParser { onRead: d => root.onLine(d) }
        onExited: (code, status) => {
            root.elapsedSecs = Math.floor((Date.now() - root.runStartedMs) / 1000)
            root.busy = false
            var k = root.runKind
            if (k === "install" || k === "update" || k === "uninstall") {
                root.onLine(code === 0 ? I18n.tr("✓ Terminé") : I18n.tr("! Terminé avec le code %1").replace("%1", code))
                root.notice = code === 0 ? (k === "uninstall" ? I18n.tr("Lickintosh a été entièrement supprimé.") : I18n.tr("Terminé.")) : I18n.tr("Une erreur est survenue : voir la sortie ci-dessous.")
                stateWatch.reload()
                if (k === "install" || k === "update") root.runPlan()
                if (k === "update") root.readBranch()
                if (k === "update" && code === 0 && root.optLaunch) root.restartShell()
            }
            if (k.indexOf("dev") === 0) {
                root.onLine(code === 0 ? I18n.tr("✓ Terminé") : I18n.tr("! Terminé avec le code %1").replace("%1", code))
                root.notice = code === 0 ? I18n.tr("Terminé.") : I18n.tr("Une erreur est survenue : voir la sortie ci-dessous.")
                if (k === "dev" && code === 0) Qt.callLater(root.devStart)
                root.readDevInfo()
            }
        }
    }

    Process {
        id: planProc
        property string buf: ""
        stdout: SplitParser { onRead: d => planProc.buf += root.clean(d) + "\n" }
        stderr: SplitParser { onRead: d => planProc.buf += root.clean(d) + "\n" }
        onExited: (code, status) => {
            root.planBusy = false
            var lines = planProc.buf.split("\n")
            root.planError = ""
            for (var i = lines.length - 1; i >= 0; i--) {
                if (lines[i].charAt(0) === "{") {
                    try { root.plan = JSON.parse(lines[i]) } catch (e) { root.plan = null }
                    break
                }
            }
            if (!root.plan) {
                var tail = lines.filter(function(l) { return l.trim() !== "" })
                root.planError = tail.length > 0 ? tail[tail.length - 1] : "code " + code
            }
        }
    }

    Process {
        id: devInfoProc
        property string buf: ""
        stdout: SplitParser { onRead: d => devInfoProc.buf += d.trim() + "\n" }
        onExited: (code, status) => {
            var l = devInfoProc.buf.trim().split("\n")
            root.devCommit = code === 0 && l.length > 0 ? l[0] : ""
            root.devDirty = code === 0 && l.length > 1 ? parseInt(l[1]) || 0 : 0
        }
    }

    Process {
        id: branchProc
        property string buf: ""
        stdout: SplitParser { onRead: d => branchProc.buf += d.trim() }
        onExited: (code, status) => {
            root.currentBranch = code === 0 ? branchProc.buf : ""
        }
    }

    Process {
        id: depsProc
        environment: ({ LICKINTOSH_LANG: I18n.lang })
        stdout: SplitParser {
            onRead: line => {
                var m = /^\[exit (\d+)\]$/.exec(line)
                if (m) {
                    root.depsRunning = false
                    root.depsResult = m[1] === "0" ? "ok" : (m[1] === "126" || m[1] === "127" ? "cancelled" : "failed")
                    root.runPlan()
                    return
                }
                root.depsLog += root.clean(line) + "\n"
                if (root.depsLog.length > 12000) root.depsLog = root.depsLog.slice(-12000)
            }
        }
    }

    FileView {
        id: stateWatch
        path: root.shellInstallDir + "/shell.qml"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.installed = true
        onLoadFailed: root.installed = false
    }

    FileView {
        id: repoFile
        path: root.dataDir + "/repo"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    Component.onCompleted: runPlan()
}
