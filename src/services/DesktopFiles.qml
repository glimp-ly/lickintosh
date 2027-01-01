pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    reloadableId: "desktopFiles"

    property string dir: Quickshell.env("HOME") + "/Desktop"
    property bool dirOk: false
    property alias model: folderModel
    property var selection: []
    property var layout: []
    property string renaming: ""
    property var infoTarget: null
    property var customizeTarget: null
    property var quickLookTarget: null
    property string quickLookKind: ""
    property string quickLookText: ""
    property string quickLookImage: ""
    property string quickLookMeta: ""
    property var renameConflict: null
    property var folderStyles: ({})

    readonly property var tagColors: ["#ff453a", "#ff9f0a", "#ffd60a", "#30d158", "#0a84ff", "#bf5af2", "#8e8e93"]
    readonly property string stylesPath: Quickshell.env("HOME") + "/.config/lickintosh/desktop-folders.json"

    FileView {
        id: stylesFile
        path: root.stylesPath
        printErrors: false
        onLoaded: {
            try {
                var parsed = JSON.parse(stylesFile.text())
                if (parsed && typeof parsed === "object") root.folderStyles = parsed
            } catch (e) {}
        }
    }

    function saveStyles() {
        stylesFile.setText(JSON.stringify(root.folderStyles, null, 2))
    }

    function styleOf(name) {
        return root.folderStyles[name] || ({ tag: "", emblem: "" })
    }

    function setFolderStyle(name, tag, emblem) {
        var next = Object.assign({}, root.folderStyles)
        if ((!tag || tag === "") && (!emblem || emblem === "")) delete next[name]
        else next[name] = { tag: tag || "", emblem: emblem || "" }
        root.folderStyles = next
        root.saveStyles()
    }

    function toggleTag(name, color) {
        var cur = root.styleOf(name)
        var nextTag = cur.tag === color ? "" : color
        root.setFolderStyle(name, nextTag, cur.emblem || "")
    }

    function isSelected(path) {
        return root.selection.indexOf(path) >= 0
    }

    function selectOnly(path) {
        root.selection = [path]
    }

    function selectMany(paths) {
        root.selection = paths
    }

    function toggleSelected(path) {
        var index = root.selection.indexOf(path)
        var next = root.selection.slice()
        if (index >= 0) next.splice(index, 1)
        else next.push(path)
        root.selection = next
    }

    function clearSelection() {
        root.selection = []
    }

    function targetsOf(target) {
        return root.isSelected(target.path) ? root.selection.slice() : [target.path]
    }

    function nameOfPath(path) {
        return path.slice(path.lastIndexOf("/") + 1)
    }

    Process {
        id: _dirProc
        running: true
        command: ["sh", "-c", "d=$(command -v xdg-user-dir >/dev/null 2>&1 && xdg-user-dir DESKTOP 2>/dev/null); if [ -z \"$d\" ] || [ \"$d\" = \"$HOME\" ]; then d=\"$HOME/Desktop\"; fi; [ -d \"$d\" ] && printf '%s\\n' \"$d\""]
        stdout: StdioCollector {
            onStreamFinished: {
                var path = text.trim()
                root.dirOk = path !== ""
                if (path !== "") root.dir = path
            }
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: !root.dirOk
        onTriggered: _dirProc.running = true
    }

    FolderListModel {
        id: folderModel
        folder: "file://" + root.dir
        showFiles: root.dirOk
        showDirs: root.dirOk
        nameFilters: root.dirOk ? ["*"] : ["\u0001aucun"]
        showDirsFirst: true
        showHidden: WidgetState.showHidden
        showDotAndDotDot: false
        sortField: root.sortFieldFor(WidgetState.desktopSort)
        sortReversed: WidgetState.desktopSort === "date" || WidgetState.desktopSort === "size"
    }

    function sortFieldFor(key) {
        if (key === "kind") return FolderListModel.Type
        if (key === "date") return FolderListModel.Time
        if (key === "size") return FolderListModel.Size
        return FolderListModel.Name
    }

    function run(script, args) {
        Quickshell.execDetached(["sh", "-c", script, "sh"].concat(args))
    }

    function isImage(name) {
        return /\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(name)
    }

    function extensionOf(name) {
        return name.indexOf(".") > 0 ? name.split(".").pop().toLowerCase() : ""
    }

    function entryFor(name) {
        if (!name.endsWith(".desktop")) return null
        return DesktopEntries.byId(name.slice(0, -8))
    }

    property var launcherIcons: ({})

    function scanLaunchers() {
        launcherDebounce.restart()
    }

    Timer {
        id: launcherDebounce
        interval: 300
        onTriggered: launcherScan.running = true
    }

    Process {
        id: launcherScan
        running: true
        command: ["sh", "-c",
            'for f in "$1"/*.desktop "$1"/.[!.]*.desktop; do [ -f "$f" ] || continue; ' +
            'printf "%s\\t%s\\n" "${f##*/}" "$(sed -n "s/^Icon=//p" "$f" | head -n 1)"; done',
            "sh", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                var icons = {}
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var parts = lines[i].split("\t")
                    if (parts.length >= 2 && parts[1].trim() !== "") icons[parts[0]] = parts[1].trim()
                }
                root.launcherIcons = icons
            }
        }
    }

    onDirChanged: root.scanLaunchers()

    Connections {
        target: folderModel
        function onCountChanged() { root.scanLaunchers() }
    }

    function iconPathFor(name, isDir) {
        if (isDir) return IconResolver.forFolder()
        if (name.endsWith(".desktop")) {
            var fromEntry = IconResolver.forApp(root.entryFor(name))
            if (fromEntry !== "") return fromEntry
            var fromFile = IconResolver.resolve(root.launcherIcons[name] || "")
            return fromFile !== "" ? fromFile : IconResolver.generic()
        }
        var path = IconResolver.forFile(name)
        return path !== "" ? path : IconResolver.generic()
    }

    function labelFor(name) {
        if (!name.endsWith(".desktop")) return name
        var entry = root.entryFor(name)
        return entry ? entry.name : name.slice(0, -8)
    }

    function kindFor(name, isDir) {
        if (isDir) return I18n.tr("Dossier")
        if (name.endsWith(".desktop")) return I18n.tr("Application")
        var ext = root.extensionOf(name)
        return ext === "" ? I18n.tr("Document") : I18n.tr("Fichier %1").split("%1").join(ext.toUpperCase())
    }

    function formatSize(bytes) {
        if (bytes < 1024) return bytes + " o"
        var units = ["Ko", "Mo", "Go", "To"]
        var value = bytes / 1024
        var i = 0
        while (value >= 1024 && i < units.length - 1) {
            value /= 1024
            i++
        }
        return value.toFixed(value < 10 ? 1 : 0) + " " + units[i]
    }

    function open(path, name) {
        var entry = root.entryFor(name)
        if (entry) {
            entry.execute()
            return
        }
        root.run(
            'if [ -d "$1" ]; then ' +
            '  def=$(xdg-mime query default inode/directory 2>/dev/null); ' +
            '  if [ "$def" = "lickintosh-finder.desktop" ] && [ ! -x "$HOME/.config/quickshell/lickintosh/tools/lickintosh-finder" ]; then ' +
            '    for fm in dolphin nautilus thunar pcmanfm-qt pcmanfm nemo caja; do ' +
            '      command -v "$fm" >/dev/null 2>&1 && exec "$fm" "$1"; ' +
            '    done; ' +
            '  fi; ' +
            'fi; ' +
            'if [ "${1%.desktop}" != "$1" ] && [ -f "$1" ]; then ' +
            '  if command -v gio >/dev/null 2>&1 && gio launch "$1" >/dev/null 2>&1; then exit 0; fi; ' +
            'fi; ' +
            'if [ -f "$1" ] && [ ! -s "$1" ]; then ' +
            '  edef=$(xdg-mime query default inode/x-empty 2>/dev/null); ' +
            '  if [ -z "$edef" ]; then ' +
            '    tdef=$(xdg-mime query default text/plain 2>/dev/null); ' +
            '    if [ -n "$tdef" ] && command -v gtk-launch >/dev/null 2>&1; then exec gtk-launch "$tdef" "$1"; fi; ' +
            '    for ed in kate kwrite code codium gedit gnome-text-editor mousepad featherpad leafpad pluma xed geany; do ' +
            '      command -v "$ed" >/dev/null 2>&1 && exec "$ed" "$1"; ' +
            '    done; ' +
            '  fi; ' +
            'fi; ' +
            'if command -v gio >/dev/null 2>&1 && gio open "$1" >/dev/null 2>&1; then exit 0; fi; ' +
            'if command -v xdg-open >/dev/null 2>&1 && xdg-open "$1" >/dev/null 2>&1; then exit 0; fi; ' +
            'for ed in kate kwrite code codium gedit gnome-text-editor mousepad featherpad leafpad pluma xed geany; do ' +
            '  command -v "$ed" >/dev/null 2>&1 && exec "$ed" "$1"; ' +
            'done',
            [path]
        )
    }

    Process {
        id: creator
        stdout: StdioCollector {
            onStreamFinished: {
                var path = text.trim()
                if (path === "") return
                root.selectOnly(path)
                root.renaming = path
            }
        }
    }

    function create(script) {
        if (creator.running) return
        creator.command = ["sh", "-c", script, "sh", root.dir]
        creator.running = true
    }

    function newFolder() {
        root.create('d="$1/nouveau dossier"; n=2; while [ -e "$d" ]; do d="$1/nouveau dossier $n"; n=$((n+1)); done; mkdir -- "$d" && printf "%s" "$d"')
    }

    function newFile() {
        root.create('d="$1/nouveau fichier"; n=2; while [ -e "$d" ]; do d="$1/nouveau fichier $n"; n=$((n+1)); done; : > "$d" && printf "%s" "$d"')
    }

    function pathOfUrl(url) {
        return decodeURIComponent(String(url).replace(/^file:\/\//, ""))
    }

    function linkNames(urls) {
        var names = []
        var paths = []
        for (var i = 0; i < urls.length; i++) {
            var path = root.pathOfUrl(urls[i])
            if (path === "" || path.indexOf(root.dir + "/") === 0) continue
            paths.push(path)
            names.push(path.split("/").filter(function(part) { return part !== "" }).pop())
        }
        if (paths.length > 0) {
            root.run('d="$1"; shift; for f in "$@"; do b="$(basename -- "$f")"; [ -e "$d/$b" ] || [ -L "$d/$b" ] || ln -s -- "$f" "$d/$b"; done', [root.dir].concat(paths))
        }
        return names
    }

    function duplicate(path) {
        root.run('d="$1 copie"; n=2; while [ -e "$d" ]; do d="$1 copie $n"; n=$((n+1)); done; cp -a -- "$1" "$d"', [path])
    }

    function makeAlias(path) {
        root.run('d="$1 alias"; n=2; while [ -e "$d" ] || [ -L "$d" ]; do d="$1 alias $n"; n=$((n+1)); done; ln -s -- "$1" "$d"', [path])
    }

    function compress(path) {
        root.run('cd "$(dirname "$1")" && if command -v zip >/dev/null 2>&1; then zip -qr "$(basename "$1").zip" -- "$(basename "$1")"; else tar -czf "$(basename "$1").tar.gz" -- "$(basename "$1")"; fi', [path])
    }

    function compressTar(path) {
        root.run('cd "$(dirname "$1")" && tar -czf "$(basename "$1").tar.gz" -- "$(basename "$1")"', [path])
    }

    function trash(path) {
        root.run('gio trash -- "$1" || trash-put -- "$1" || rm -rf -- "$1"', [path])
    }

    function copyFiles(paths) {
        var uris = paths.map(function(p) { return "file://" + encodeURI(p) }).join("\n")
        root.run('printf "%s\\n" "$1" | wl-copy -t text/uri-list', [uris])
    }

    function copyPath(text) {
        Quickshell.execDetached(["wl-copy", text])
    }

    function openTerminal(dirPath) {
        root.run('cd "$1" || exit 0; for t in "$TERMINAL" kitty alacritty foot wezterm konsole gnome-terminal xterm; do [ -n "$t" ] && command -v "$t" >/dev/null 2>&1 && exec "$t"; done', [dirPath])
    }

    property string localSend: ""

    Process {
        running: true
        command: ["sh", "-c", "command -v localsend_app || command -v localsend"]
        stdout: StdioCollector { onStreamFinished: root.localSend = text.trim() }
    }

    function sharePath(path) {
        root.copyFiles([path])
        root.run('command -v notify-send >/dev/null 2>&1 && notify-send "$1" "$2"', [I18n.tr("Partager"), I18n.tr("Lien copié dans le presse-papiers")])
    }

    function reveal(path) {
        root.open(path.slice(0, path.lastIndexOf("/")), "")
    }

    function popupPos(target, cw, ch, pw, ph) {
        if (target && target.anchor) {
            var a = target.anchor
            var side = a.edge === "left" || a.edge === "right"
            var ax = a.edge === "left" ? a.x + 48 : a.edge === "right" ? a.x - cw - 48 : a.x - cw / 2
            var ay = a.edge === "top" ? a.y + 48 : side ? a.y - ch / 2 : a.y - ch - 48
            return Qt.point(Math.round(Math.max(12, Math.min(ax, pw - cw - 12))), Math.round(Math.max(12, Math.min(ay, ph - ch - 12))))
        }
        if (!target || !target.rect) return Qt.point(Math.round((pw - cw) / 2), Math.round((ph - ch) / 2))
        var r = target.rect
        var x = r.x - cw - 12
        if (x < 12) x = r.x + r.w + 12
        x = Math.max(12, Math.min(x, pw - cw - 12))
        var y = Math.max(12, Math.min(r.y, ph - ch - 12))
        return Qt.point(Math.round(x), Math.round(y))
    }

    function isArchive(name) {
        return /\.(zip|tar(\.(gz|xz|bz2|zst))?|tgz|tbz2|txz)$/i.test(name)
    }

    function isPdf(name) {
        return /\.pdf$/i.test(name)
    }

    function isTextLike(name) {
        return /\.(txt|md|markdown|json|ya?ml|toml|ini|conf|cfg|log|csv|tsv|xml|html?|css|scss|js|ts|tsx|jsx|py|sh|fish|lua|qml|c|cc|cpp|h|hpp|rs|go|java|rb|php|sql|desktop|service)$/i.test(name)
    }

    function openQuickLook(target) {
        root.quickLookTarget = target
        root.quickLookKind = "loading"
        root.quickLookText = ""
        root.quickLookImage = ""
        root.quickLookMeta = ""
        if (!target) return
        if (!target.isDir && root.isImage(target.name)) {
            root.quickLookKind = "image"
            root.quickLookImage = "file://" + target.path
            root.quickLookMeta = root.kindFor(target.name, false) + " · " + root.formatSize(target.size)
            return
        }
        if (target.isDir) {
            root.quickLookKind = "folder"
            _qlProc.running = false
            _qlProc.command = ["sh", "-c",
                'd="$1"; total=$(ls -A "$d" 2>/dev/null | wc -l); ' +
                'printf "ITEMS=%s\\n" "$total"; ' +
                'ls -1Ap --group-directories-first "$d" 2>/dev/null | head -n 80',
                "sh", target.path]
            _qlProc.running = true
            return
        }
        if (root.isPdf(target.name)) {
            root.quickLookKind = "pdf"
            root.quickLookMeta = "PDF · " + root.formatSize(target.size)
            _qlPdf.running = false
            _qlPdf.command = ["sh", "-c",
                'out="/tmp/lickintosh-ql-$$"; ' +
                'if command -v pdftoppm >/dev/null 2>&1 && pdftoppm -png -f 1 -l 1 -singlefile -scale-to 900 "$1" "$out" >/dev/null 2>&1; then ' +
                'printf "%s.png" "$out"; fi',
                "sh", target.path]
            _qlPdf.running = true
            return
        }
        if (root.isArchive(target.name)) {
            root.quickLookKind = "archive"
            root.quickLookMeta = root.kindFor(target.name, false) + " · " + root.formatSize(target.size)
            _qlProc.running = false
            _qlProc.command = ["sh", "-c",
                'f="$1"; case "$f" in ' +
                '*.zip) unzip -Z1 "$f" 2>/dev/null | head -n 80 ;; ' +
                '*) tar -tf "$f" 2>/dev/null | head -n 80 ;; ' +
                'esac',
                "sh", target.path]
            _qlProc.running = true
            return
        }
        if (root.isTextLike(target.name)) {
            root.quickLookKind = "text"
            root.quickLookMeta = root.kindFor(target.name, false) + " · " + root.formatSize(target.size)
            _qlProc.running = false
            _qlProc.command = ["sh", "-c", 'head -c 24000 "$1" 2>/dev/null | head -n 200', "sh", target.path]
            _qlProc.running = true
            return
        }
        root.quickLookKind = "probe"
        root.quickLookMeta = root.kindFor(target.name, false) + " · " + root.formatSize(target.size)
        _qlProc.running = false
        _qlProc.command = ["sh", "-c",
            'if command -v file >/dev/null 2>&1 && file -b --mime-type "$1" 2>/dev/null | grep -q "^text/"; then ' +
            'printf "__TEXT__\\n"; head -c 24000 "$1" 2>/dev/null | head -n 200; ' +
            'else printf "__BIN__\\n"; file -b "$1" 2>/dev/null; fi',
            "sh", target.path]
        _qlProc.running = true
    }

    function closeQuickLook() {
        root.quickLookTarget = null
        root.quickLookKind = ""
        root.quickLookText = ""
        root.quickLookImage = ""
        root.quickLookMeta = ""
    }

    Process {
        id: _qlPdf
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim()
                if (p !== "") {
                    root.quickLookImage = "file://" + p
                    root.quickLookKind = "image"
                } else {
                    root.quickLookKind = "meta"
                }
            }
        }
    }

    Process {
        id: _qlProc
        stdout: StdioCollector {
            onStreamFinished: {
                var out = text
                if (root.quickLookKind === "folder") {
                    var lines = out.split("\n")
                    var countLine = lines[0] || ""
                    var count = countLine.indexOf("ITEMS=") === 0 ? countLine.slice(6).trim() : "0"
                    var body = lines.slice(1).filter(function(l) { return l.trim() !== "" }).join("\n")
                    root.quickLookMeta = I18n.tr("%1 élément(s)").split("%1").join(count)
                    root.quickLookText = body !== "" ? body : I18n.tr("Dossier vide")
                } else if (root.quickLookKind === "probe") {
                    if (out.indexOf("__TEXT__\n") === 0) {
                        root.quickLookKind = "text"
                        root.quickLookText = out.slice(9)
                    } else {
                        root.quickLookKind = "meta"
                        root.quickLookText = out.replace(/^__BIN__\n/, "").trim()
                    }
                } else if (root.quickLookKind === "archive") {
                    root.quickLookText = out.trim() !== "" ? out.trim() : I18n.tr("Archive vide")
                } else {
                    root.quickLookText = out
                }
            }
        }
    }

    Process {
        id: _renameCheck
        property string srcPath: ""
        property string dstPath: ""
        property string oldName: ""
        property string newName: ""
        property bool isDir: false
        property var rect: null
        onExited: function(code) {
            if (code === 0) {
                root.renameConflict = {
                    srcPath: _renameCheck.srcPath,
                    dstPath: _renameCheck.dstPath,
                    oldName: _renameCheck.oldName,
                    newName: _renameCheck.newName,
                    isDir: _renameCheck.isDir,
                    rect: _renameCheck.rect
                }
            } else {
                root._commitRename(_renameCheck.srcPath, _renameCheck.dstPath, _renameCheck.oldName, _renameCheck.newName, false)
            }
        }
    }

    Process {
        id: _keepBothProc
        property string oldName: ""
        stdout: StdioCollector {
            onStreamFinished: {
                var finalName = text.trim()
                if (finalName === "") return
                WidgetState.renameIcon(_keepBothProc.oldName, finalName)
                if (root.folderStyles[_keepBothProc.oldName]) {
                    var next = Object.assign({}, root.folderStyles)
                    next[finalName] = next[_keepBothProc.oldName]
                    delete next[_keepBothProc.oldName]
                    root.folderStyles = next
                    root.saveStyles()
                }
            }
        }
    }

    function _commitRename(srcPath, dstPath, oldName, newName, replace) {
        if (replace) {
            root.run('rm -rf -- "$2" && mv -T -- "$1" "$2"', [srcPath, dstPath])
        } else {
            root.run('mv -T -- "$1" "$2"', [srcPath, dstPath])
        }
        WidgetState.renameIcon(oldName, newName)
        if (root.folderStyles[oldName]) {
            var next = Object.assign({}, root.folderStyles)
            next[newName] = next[oldName]
            delete next[oldName]
            root.folderStyles = next
            root.saveStyles()
        }
    }

    function confirmReplaceRename() {
        var c = root.renameConflict
        root.renameConflict = null
        if (!c) return
        root._commitRename(c.srcPath, c.dstPath, c.oldName, c.newName, true)
    }

    function keepBothRename() {
        var c = root.renameConflict
        root.renameConflict = null
        if (!c || _keepBothProc.running) return
        var base = c.newName
        var ext = ""
        if (!c.isDir) {
            var dot = c.newName.lastIndexOf(".")
            if (dot > 0) {
                base = c.newName.slice(0, dot)
                ext = c.newName.slice(dot)
            }
        }
        var dir = c.dstPath.slice(0, c.dstPath.lastIndexOf("/"))
        _keepBothProc.oldName = c.oldName
        _keepBothProc.command = [
            "sh", "-c",
            'src="$1"; dir="$2"; base="$3"; ext="$4"; n=2; ' +
            'while [ -e "$dir/$base $n$ext" ] || [ -L "$dir/$base $n$ext" ]; do n=$((n+1)); done; ' +
            'mv -T -- "$src" "$dir/$base $n$ext" && printf "%s" "$base $n$ext"',
            "sh", c.srcPath, dir, base, ext
        ]
        _keepBothProc.running = true
    }

    function cancelRenameConflict() {
        root.renameConflict = null
    }

    function rename(path, newName, isDir, rect) {
        var name = newName.trim()
        if (name === "" || name.indexOf("/") >= 0) return
        var oldName = path.slice(path.lastIndexOf("/") + 1)
        if (name === oldName) return
        var dst = path.slice(0, path.lastIndexOf("/") + 1) + name
        if (_renameCheck.running) return
        _renameCheck.srcPath = path
        _renameCheck.dstPath = dst
        _renameCheck.oldName = oldName
        _renameCheck.newName = name
        _renameCheck.isDir = !!isDir
        _renameCheck.rect = rect || null
        _renameCheck.command = ["sh", "-c", '[ -e "$1" ] || [ -L "$1" ]', "sh", dst]
        _renameCheck.running = true
    }

    function cleanUp() {
        WidgetState.iconPositions = []
    }

    function setSort(key) {
        WidgetState.desktopSort = key
        root.cleanUp()
    }

    function openSettings() {
        SettingsLauncher.open("WallpaperPage")
    }

    function desktopMenu() {
        var s = WidgetState.desktopSort
        return [
            { label: I18n.tr("Nouveau dossier"), action: "new-folder", icon: "notch/folder-plus.svg" },
            { label: I18n.tr("Nouveau fichier"), action: "new-file", icon: "notch/file-plus.svg" },
            { separator: true },
            { label: I18n.tr("Lire les informations"), action: "desktop-info", icon: "notch/info.svg" },
            { label: I18n.tr("Changer le fond d'écran…"), action: "wallpaper", icon: "notch/image.svg" },
            { label: I18n.tr("Modifier les widgets…"), action: "edit", icon: "notch/sliders.svg" },
            { separator: true },
            { label: I18n.tr("Trier par"), icon: "notch/list.svg", children: [
                { label: I18n.tr("Nom"), action: "sort:name", checkable: true, checked: s === "name" },
                { label: I18n.tr("Type"), action: "sort:kind", checkable: true, checked: s === "kind" },
                { label: I18n.tr("Date de modification"), action: "sort:date", checkable: true, checked: s === "date" },
                { label: I18n.tr("Taille"), action: "sort:size", checkable: true, checked: s === "size" }
            ] },
            { label: I18n.tr("Ranger"), action: "cleanup", icon: "notch/grid.svg" },
            { label: I18n.tr("Afficher les fichiers cachés"), action: "hidden", icon: "notch/eye.svg", checkable: true, checked: WidgetState.showHidden },
            { separator: true },
            { label: I18n.tr("Ouvrir dans un terminal"), action: "terminal-desktop", icon: "notch/terminal.svg" }
        ]
    }

    function fileMenu(target, count) {
        if (count > 1) return [
            { label: I18n.tr("Ouvrir"), action: "open", icon: "notch/external-link.svg" },
            { label: I18n.tr("Placer %1 éléments dans la corbeille").split("%1").join(count), action: "trash", icon: "notch/trash-2.svg", danger: true },
            { separator: true },
            { label: I18n.tr("Dupliquer"), action: "duplicate", icon: "notch/layers.svg" },
            { label: I18n.tr("Compresser"), action: "compress", icon: "notch/package.svg" },
            { separator: true },
            { label: I18n.tr("Copier"), action: "copy", icon: "notch/copy.svg" },
            { label: I18n.tr("Copier les chemins"), action: "copy-path", icon: "notch/clipboard.svg" }
        ]
        var name = target ? target.name : ""
        var isDir = target ? target.isDir === true : false
        var activeTag = name !== "" ? (root.styleOf(name).tag || "") : ""
        var items = [
            { label: I18n.tr("Ouvrir"), action: "open", icon: "notch/external-link.svg" },
            { label: I18n.tr("Placer dans la corbeille"), action: "trash", icon: "notch/trash-2.svg", danger: true },
            { separator: true },
            { label: I18n.tr("Lire les informations"), action: "info", icon: "notch/info.svg" },
            { label: I18n.tr("Renommer"), action: "rename", icon: "notch/edit-2.svg" },
            { label: I18n.tr("Compresser « %1 »").split("%1").join(root.labelFor(name)), action: "compress", icon: "notch/package.svg" },
            { label: I18n.tr("Dupliquer"), action: "duplicate", icon: "notch/layers.svg" },
            { label: I18n.tr("Créer un alias"), action: "alias", icon: "notch/corner-down-right.svg" },
            { label: I18n.tr("Coup d'œil"), action: "quicklook", icon: "notch/eye.svg" },
            { separator: true },
            { label: I18n.tr("Copier"), action: "copy", icon: "notch/copy.svg" },
            { label: I18n.tr("Partager…"), action: "share", icon: "notch/share.svg" },
            { separator: true },
            { tags: true, colors: root.tagColors, activeTag: activeTag }
        ]
        if (root.localSend !== "" && !isDir) {
            items.splice(items.length - 2, 0, { label: I18n.tr("Envoyer avec LocalSend"), action: "localsend", icon: "notch/share.svg" })
        }
        if (isDir) {
            items.push({ label: I18n.tr("Personnaliser le dossier…"), action: "customize", icon: "notch/tag.svg" })
        }
        items.push({ separator: true })
        items.push({ label: I18n.tr("Actions rapides"), icon: "notch/zap.svg", children: [
            { label: I18n.tr("Ouvrir dans un terminal"), action: "terminal", icon: "notch/terminal.svg" },
            { label: I18n.tr("Afficher dans le gestionnaire"), action: "reveal", icon: "notch/folder.svg" },
            { label: I18n.tr("Copier le chemin"), action: "copy-path", icon: "notch/clipboard.svg" }
        ] })
        items.push({ label: I18n.tr("Services"), icon: "notch/settings.svg", children: [
            { label: I18n.tr("Copier le nom"), action: "copy-name", icon: "notch/copy.svg" },
            { label: I18n.tr("Archive tar.gz"), action: "compress-tar", icon: "notch/package.svg" }
        ] })
        return items
    }

    function handle(action, target) {
        if (action === "new-folder") root.newFolder()
        else if (action === "new-file") root.newFile()
        else if (action === "wallpaper") root.openSettings()
        else if (action === "cleanup") root.cleanUp()
        else if (action === "hidden") WidgetState.showHidden = !WidgetState.showHidden
        else if (action === "edit") WidgetState.openGallery("desktop")
        else if (action === "terminal-desktop") root.openTerminal(root.dir)
        else if (action === "desktop-info") root.infoTarget = { name: I18n.tr("Bureau"), path: root.dir, isDir: true, size: 0, modified: new Date() }
        else if (action.indexOf("sort:") === 0) root.setSort(action.slice(5))
        else if (action === "reveal") root.reveal(target.path)
        else if (action === "rename") root.renaming = target.path
        else if (action === "info") root.infoTarget = target
        else if (action === "customize") root.customizeTarget = target
        else if (action === "quicklook") root.openQuickLook(target)
        else if (action === "alias") root.targetsOf(target).forEach(function(p) { root.makeAlias(p) })
        else if (action === "copy") root.copyFiles(root.targetsOf(target))
        else if (action === "copy-path") root.copyPath(root.targetsOf(target).join("\n"))
        else if (action === "copy-name") root.copyPath(target.name)
        else if (action === "share") root.sharePath(target.path)
        else if (action === "localsend") Quickshell.execDetached([root.localSend].concat(root.targetsOf(target)))
        else if (action === "terminal") root.openTerminal(target.isDir ? target.path : target.path.slice(0, target.path.lastIndexOf("/")))
        else if (action === "open") root.targetsOf(target).forEach(function(path) { root.open(path, root.nameOfPath(path)) })
        else if (action === "duplicate") root.targetsOf(target).forEach(function(path) { root.duplicate(path) })
        else if (action === "compress") root.targetsOf(target).forEach(function(path) { root.compress(path) })
        else if (action === "compress-tar") root.targetsOf(target).forEach(function(path) { root.compressTar(path) })
        else if (action === "trash") root.targetsOf(target).forEach(function(path) { root.trash(path) })
        else if (action.indexOf("tag:") === 0) root.toggleTag(target.name, action.slice(4))
    }
}
