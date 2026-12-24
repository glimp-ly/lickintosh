import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.components.glass
import qs.services

PanelWindow {
    id: win

    property rect sel: Qt.rect(0, 0, 0, 0)
    readonly property bool hasSel: win.sel.width > 4 && win.sel.height > 4
    property var windows: []
    property int hoverIndex: -1
    property bool optionsOpen: false
    property bool shooting: false
    property bool dragging: false
    property point dragStart: Qt.point(0, 0)
    readonly property real dpr: win.screen ? win.screen.devicePixelRatio : 1
    readonly property bool photo: ScreenshotState.kind === "photo"

    screen: {
        var focused = Hyprland.focusedMonitor
        if (focused) {
            var s = Quickshell.screens.find(function(sc) { return sc.name === focused.name })
            if (s) return s
        }
        return Quickshell.screens[0]
    }

    anchors { top: true; left: true; right: true; bottom: true }
    color: "transparent"
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:screenshot"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function rectFrom(a, b) {
        return Qt.rect(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(a.x - b.x), Math.abs(a.y - b.y))
    }

    function loadWindows() {
        var out = []
        var m = Hyprland.focusedMonitor
        if (m) {
            var vals = Hyprland.toplevels.values
            for (var i = 0; i < vals.length; i++) {
                var o = vals[i].lastIpcObject
                if (!o || !o.at || !o.size || !o.mapped || o.hidden) continue
                if (o.monitor !== m.id) continue
                if (!m.activeWorkspace || !o.workspace || o.workspace.id !== m.activeWorkspace.id) continue
                out.push({ x: o.at[0] - m.x, y: o.at[1] - m.y, w: o.size[0], h: o.size[1] })
            }
        }
        win.windows = out
    }

    function windowAt(px, py) {
        for (var i = win.windows.length - 1; i >= 0; i--) {
            var w = win.windows[i]
            if (px >= w.x && px <= w.x + w.w && py >= w.y && py <= w.y + w.h) return i
        }
        return -1
    }

    function shoot() {
        if (ScreenshotState.mode === "screen") win.sel = Qt.rect(0, 0, win.width, win.height)
        if (!win.hasSel) return
        win.shooting = true
        _hideWait.interval = Math.max(180, ScreenshotState.delay * 1000)
        _hideWait.restart()
    }

    function finishGrab(result) {
        var path = ScreenshotState.newPhotoPath()
        if (result.saveToFile(path)) ScreenshotState.finishPhoto(path)
        ScreenshotState.close()
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels()
        _winLoad.restart()
        stage.forceActiveFocus()
    }

    Timer {
        id: _winLoad
        interval: 250
        onTriggered: win.loadWindows()
    }

    Timer {
        id: _hideWait
        onTriggered: {
            if (win.photo) {
                frozen.captureFrame()
                _grab.restart()
            } else {
                var m = Hyprland.focusedMonitor
                var geom = ""
                var out = ""
                if (ScreenshotState.mode === "screen") {
                    out = m ? m.name : ""
                } else if (m) {
                    geom = Math.round(m.x + win.sel.x) + "," + Math.round(m.y + win.sel.y) + " " + Math.round(win.sel.width) + "x" + Math.round(win.sel.height)
                }
                ScreenshotState.close()
                ScreenshotState.startRecording(out, geom)
            }
        }
    }

    Timer {
        id: _grab
        interval: 260
        onTriggered: crop.grabToImage(function(result) { win.finishGrab(result) }, crop.textureSize)
    }

    GlassBackdrop { element: "osd" }

    ShaderEffectSource {
        id: crop
        x: win.width + 20
        width: Math.max(1, win.sel.width)
        height: Math.max(1, win.sel.height)
        sourceItem: frozen
        sourceRect: win.sel
        textureSize: Qt.size(Math.max(1, Math.round(win.sel.width * win.dpr)), Math.max(1, Math.round(win.sel.height * win.dpr)))
        live: win.shooting
    }

    Item {
        id: stage
        anchors.fill: parent
        focus: true
        opacity: win.shooting || !frozen.hasContent ? 0 : 1

        Keys.onEscapePressed: ScreenshotState.close()
        Keys.onReturnPressed: win.shoot()
        Keys.onEnterPressed: win.shoot()

        ScreencopyView {
            id: frozen
            anchors.fill: parent
            captureSource: win.screen
            live: false
        }

        Rectangle {
            anchors.fill: parent
            color: "#66000000"
            visible: !win.hasSel
        }

        Item {
            anchors.fill: parent
            visible: win.hasSel

            Rectangle { x: 0; y: 0; width: parent.width; height: win.sel.y; color: "#66000000" }
            Rectangle { x: 0; y: win.sel.y + win.sel.height; width: parent.width; height: parent.height - (win.sel.y + win.sel.height); color: "#66000000" }
            Rectangle { x: 0; y: win.sel.y; width: win.sel.x; height: win.sel.height; color: "#66000000" }
            Rectangle {
                x: win.sel.x + win.sel.width
                y: win.sel.y
                width: parent.width - (win.sel.x + win.sel.width)
                height: win.sel.height
                color: "#66000000"
            }

            Rectangle {
                x: win.sel.x
                y: win.sel.y
                width: win.sel.width
                height: win.sel.height
                color: "transparent"
                border.width: 1
                border.color: "#FFFFFF"
            }
        }

        Rectangle {
            visible: ScreenshotState.mode === "window" && win.hoverIndex >= 0 && !win.hasSel
            x: win.hoverIndex >= 0 ? win.windows[win.hoverIndex].x : 0
            y: win.hoverIndex >= 0 ? win.windows[win.hoverIndex].y : 0
            width: win.hoverIndex >= 0 ? win.windows[win.hoverIndex].w : 0
            height: win.hoverIndex >= 0 ? win.windows[win.hoverIndex].h : 0
            color: "#400a84ff"
            border.width: 2
            border.color: "#0a84ff"
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: function(m) {
                if (ScreenshotState.mode === "window") win.hoverIndex = win.windowAt(m.x, m.y)
                else if (win.dragging) win.sel = win.rectFrom(win.dragStart, Qt.point(m.x, m.y))
            }
            onPressed: function(m) {
                if (ScreenshotState.mode !== "region") return
                win.dragging = true
                win.dragStart = Qt.point(m.x, m.y)
                win.sel = Qt.rect(m.x, m.y, 0, 0)
            }
            onReleased: win.dragging = false
            onClicked: function(m) {
                if (ScreenshotState.mode === "window" && win.hoverIndex >= 0) {
                    var w = win.windows[win.hoverIndex]
                    win.sel = Qt.rect(w.x, w.y, w.w, w.h)
                    win.shoot()
                }
            }
        }

        Repeater {
            model: ScreenshotState.mode === "region" && win.hasSel && !win.dragging ? 4 : 0

            delegate: Rectangle {
                required property int index
                width: 12
                height: 12
                radius: 6
                color: "#FFFFFF"
                x: (index % 2 === 0 ? win.sel.x : win.sel.x + win.sel.width) - 6
                y: (index < 2 ? win.sel.y : win.sel.y + win.sel.height) - 6

                MouseArea {
                    property point anchorPt: Qt.point(0, 0)
                    anchors.fill: parent
                    anchors.margins: -6
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: {
                        var ox = parent.index % 2 === 0 ? win.sel.x + win.sel.width : win.sel.x
                        var oy = parent.index < 2 ? win.sel.y + win.sel.height : win.sel.y
                        anchorPt = Qt.point(ox, oy)
                    }
                    onPositionChanged: function(m) {
                        if (!pressed) return
                        var p = mapToItem(stage, m.x, m.y)
                        var cx = Math.max(0, Math.min(stage.width, p.x))
                        var cy = Math.max(0, Math.min(stage.height, p.y))
                        win.sel = win.rectFrom(anchorPt, Qt.point(cx, cy))
                    }
                }
            }
        }

        Item {
            id: bar
            width: _col.implicitWidth + 28
            height: _col.implicitHeight + 24
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 56

            MouseArea {
                anchors.fill: parent
                onClicked: function(e) { e.accepted = true }
                onPressed: function(e) { e.accepted = true }
            }

            BoxGlass {
                anchors.fill: parent
                radius: 22
                color: Qt.rgba(0.10, 0.10, 0.12, 0.72)
                light: Qt.rgba(1, 1, 1, 0.22)
                rimStrength: 1.4
            }

            ColumnLayout {
                id: _col
                anchors.centerIn: parent
                spacing: 10

                RowLayout {
                    spacing: 8

                    Chip {
                        label: I18n.tr("Écran entier")
                        on: ScreenshotState.mode === "screen"
                        onClicked: { win.sel = Qt.rect(0, 0, 0, 0); ScreenshotState.mode = "screen" }
                    }
                    Chip {
                        label: I18n.tr("Fenêtre")
                        on: ScreenshotState.mode === "window"
                        onClicked: { win.sel = Qt.rect(0, 0, 0, 0); ScreenshotState.mode = "window"; Hyprland.refreshToplevels(); _winLoad.restart() }
                    }
                    Chip {
                        label: I18n.tr("Zone")
                        on: ScreenshotState.mode === "region"
                        onClicked: { win.sel = Qt.rect(0, 0, 0, 0); ScreenshotState.mode = "region" }
                    }

                    Rectangle { width: 1; height: 20; color: "#40ffffff" }

                    Chip {
                        label: I18n.tr("Photo")
                        on: win.photo
                        onClicked: ScreenshotState.kind = "photo"
                    }
                    Chip {
                        label: I18n.tr("Vidéo")
                        on: !win.photo
                        onClicked: ScreenshotState.kind = "video"
                    }

                    Rectangle { width: 1; height: 20; color: "#40ffffff" }

                    Chip {
                        label: I18n.tr("Options")
                        on: win.optionsOpen
                        onClicked: win.optionsOpen = !win.optionsOpen
                    }
                    Chip {
                        label: win.photo ? I18n.tr("Capturer") : I18n.tr("Enregistrer")
                        accent: true
                        onClicked: win.shoot()
                    }
                    Chip {
                        label: "✕"
                        onClicked: ScreenshotState.close()
                    }
                }

                RowLayout {
                    visible: win.optionsOpen
                    spacing: 8

                    Chip {
                        label: I18n.tr("Minuteur : %1 s").split("%1").join(ScreenshotState.delay)
                        onClicked: {
                            var steps = [0, 3, 5, 10]
                            ScreenshotState.delay = steps[(steps.indexOf(ScreenshotState.delay) + 1) % steps.length]
                        }
                    }
                    Chip {
                        visible: win.photo
                        label: I18n.tr("Presse-papiers")
                        on: ScreenshotState.copyToClipboard
                        onClicked: ScreenshotState.copyToClipboard = !ScreenshotState.copyToClipboard
                    }
                    Chip {
                        visible: !win.photo
                        label: I18n.tr("Micro")
                        on: ScreenshotState.recordMic
                        onClicked: ScreenshotState.recordMic = !ScreenshotState.recordMic
                    }
                }
            }
        }
    }

    component Chip: Rectangle {
        id: chip

        property string label: ""
        property bool on: false
        property bool accent: false
        signal clicked()

        implicitWidth: _t.implicitWidth + 22
        implicitHeight: 28
        radius: 14
        color: chip.on || chip.accent ? "#0a84ff" : "#26ffffff"

        Text {
            id: _t
            anchors.centerIn: parent
            text: chip.label
            color: "#FFFFFF"
            font.family: "SF Pro Text"
            font.pixelSize: 13
            renderType: Text.NativeRendering
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }
}
