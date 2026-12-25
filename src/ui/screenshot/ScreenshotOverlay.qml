import QtQuick
import QtQuick.Layouts
import QtQuick.VectorImage
import QtQuick.Effects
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
    property bool hidingForCapture: false
    property bool cropReady: false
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
        var x1 = Math.max(0, Math.min(win.width, Math.round(Math.min(a.x, b.x))))
        var y1 = Math.max(0, Math.min(win.height, Math.round(Math.min(a.y, b.y))))
        var x2 = Math.max(0, Math.min(win.width, Math.round(Math.max(a.x, b.x))))
        var y2 = Math.max(0, Math.min(win.height, Math.round(Math.max(a.y, b.y))))
        return Qt.rect(x1, y1, Math.max(0, x2 - x1), Math.max(0, y2 - y1))
    }

    function selectTool(kind, mode) {
        ScreenshotState.kind = kind
        ScreenshotState.mode = mode
        win.sel = Qt.rect(0, 0, 0, 0)
        if (mode === "window") {
            Hyprland.refreshToplevels()
            _winLoad.restart()
        }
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
        if (ScreenshotState.mode === "screen") win.sel = Qt.rect(0, 0, Math.round(win.width), Math.round(win.height))
        if (!win.hasSel) return
        win.optionsOpen = false
        win.shooting = true
        win.hidingForCapture = true
        win.cropReady = false
        _hideWait.interval = Math.max(160, ScreenshotState.delay * 1000)
        _hideWait.restart()
    }

    function finishGrab(result) {
        var path = ScreenshotState.newPhotoPath()
        if (result && result.saveToFile(path)) ScreenshotState.finishPhoto(path)
        ScreenshotState.close()
    }

    function unlockSubmap() {
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"reset\")"])
    }

    Component.onCompleted: {
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.submap(\"lickintosh_capture\")"])
        Hyprland.refreshToplevels()
        _winLoad.restart()
        stage.forceActiveFocus()
    }

    Component.onDestruction: win.unlockSubmap()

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
                _revealForGrab.restart()
            } else {
                var m = Hyprland.focusedMonitor
                var geom = ""
                var out = ""
                if (ScreenshotState.mode === "screen") {
                    out = m ? m.name : ""
                } else if (m) {
                    var gw = Math.max(2, Math.round(win.sel.width) & ~1)
                    var gh = Math.max(2, Math.round(win.sel.height) & ~1)
                    geom = Math.round(m.x + win.sel.x) + "," + Math.round(m.y + win.sel.y) + " " + gw + "x" + gh
                }
                ScreenshotState.close()
                ScreenshotState.startRecording(out, geom)
            }
        }
    }

    Timer {
        id: _revealForGrab
        interval: 220
        onTriggered: {
            win.hidingForCapture = false
            win.cropReady = true
            crop.scheduleUpdate()
            _grab.restart()
        }
    }

    Timer {
        id: _grab
        interval: 120
        onTriggered: crop.grabToImage(function(result) { win.finishGrab(result) }, crop.textureSize)
    }

    GlassBackdrop { element: "osd" }

    Item {
        id: stage
        anchors.fill: parent
        focus: true
        opacity: win.hidingForCapture || !frozen.hasContent ? 0 : 1

        Keys.onEscapePressed: ScreenshotState.close()
        Keys.onReturnPressed: win.shoot()
        Keys.onEnterPressed: win.shoot()

        ScreencopyView {
            id: frozen
            anchors.fill: parent
            captureSource: win.screen
            live: false
        }

        ShaderEffectSource {
            id: crop
            visible: win.cropReady
            x: Math.round(win.sel.x)
            y: Math.round(win.sel.y)
            width: Math.max(1, Math.round(win.sel.width))
            height: Math.max(1, Math.round(win.sel.height))
            sourceItem: frozen
            sourceRect: win.sel
            textureSize: Qt.size(Math.max(1, Math.round(win.sel.width * win.dpr)), Math.max(1, Math.round(win.sel.height * win.dpr)))
            live: win.cropReady
        }

        Item {
            id: chrome
            anchors.fill: parent
            visible: !win.shooting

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
                id: optionsPopover
                visible: win.optionsOpen
                width: _optCol.implicitWidth + 24
                height: _optCol.implicitHeight + 20
                anchors.bottom: bar.top
                anchors.bottomMargin: 10
                anchors.right: bar.right
                anchors.rightMargin: 96

                MouseArea {
                    anchors.fill: parent
                    onClicked: function(e) { e.accepted = true }
                    onPressed: function(e) { e.accepted = true }
                }

                BoxGlass {
                    anchors.fill: parent
                    radius: 14
                    color: Qt.rgba(0.10, 0.10, 0.12, 0.82)
                    light: Qt.rgba(1, 1, 1, 0.22)
                    rimStrength: 1.4
                }

                ColumnLayout {
                    id: _optCol
                    anchors.centerIn: parent
                    spacing: 4

                    OptRow {
                        label: I18n.tr("Minuteur : %1 s").split("%1").join(ScreenshotState.delay)
                        checked: ScreenshotState.delay > 0
                        onClicked: {
                            var steps = [0, 3, 5, 10]
                            ScreenshotState.delay = steps[(steps.indexOf(ScreenshotState.delay) + 1) % steps.length]
                        }
                    }
                    OptRow {
                        visible: win.photo
                        label: I18n.tr("Presse-papiers")
                        checked: ScreenshotState.copyToClipboard
                        onClicked: ScreenshotState.copyToClipboard = !ScreenshotState.copyToClipboard
                    }
                    OptRow {
                        visible: !win.photo
                        label: I18n.tr("Micro")
                        checked: ScreenshotState.recordMic
                        onClicked: ScreenshotState.recordMic = !ScreenshotState.recordMic
                    }
                }
            }

            Item {
                id: bar
                width: _barRow.implicitWidth + 24
                height: _barRow.implicitHeight + 16
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 48

                MouseArea {
                    anchors.fill: parent
                    onClicked: function(e) { e.accepted = true }
                    onPressed: function(e) { e.accepted = true }
                }

                BoxGlass {
                    anchors.fill: parent
                    radius: 18
                    color: Qt.rgba(0.12, 0.12, 0.14, 0.78)
                    light: Qt.rgba(1, 1, 1, 0.24)
                    rimStrength: 1.5
                }

                RowLayout {
                    id: _barRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: _closeMa.containsMouse ? "#48ffffff" : "#30ffffff"
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: 4

                        CFVI {
                            anchors.centerIn: parent
                            size: 13
                            icon: "notch/x.svg"
                            color: "#FFFFFF"
                        }

                        MouseArea {
                            id: _closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ScreenshotState.close()
                        }
                    }

                    ToolBtn {
                        icon: "screenshot/capture-screen.svg"
                        label: I18n.tr("Écran")
                        active: win.photo && ScreenshotState.mode === "screen"
                        onClicked: win.selectTool("photo", "screen")
                    }
                    ToolBtn {
                        icon: "screenshot/capture-window.svg"
                        label: I18n.tr("Fenêtre")
                        active: win.photo && ScreenshotState.mode === "window"
                        onClicked: win.selectTool("photo", "window")
                    }
                    ToolBtn {
                        icon: "screenshot/capture-region.svg"
                        label: I18n.tr("Zone")
                        active: win.photo && ScreenshotState.mode === "region"
                        onClicked: win.selectTool("photo", "region")
                    }

                    Rectangle { width: 1; height: 30; color: "#35ffffff"; Layout.leftMargin: 4; Layout.rightMargin: 4 }

                    ToolBtn {
                        icon: "screenshot/record-screen.svg"
                        label: I18n.tr("Vidéo écran")
                        active: !win.photo && ScreenshotState.mode === "screen"
                        onClicked: win.selectTool("video", "screen")
                    }
                    ToolBtn {
                        icon: "screenshot/record-window.svg"
                        label: I18n.tr("Vidéo fenêtre")
                        active: !win.photo && ScreenshotState.mode === "window"
                        onClicked: win.selectTool("video", "window")
                    }
                    ToolBtn {
                        icon: "screenshot/record-region.svg"
                        label: I18n.tr("Vidéo zone")
                        active: !win.photo && ScreenshotState.mode === "region"
                        onClicked: win.selectTool("video", "region")
                    }

                    Rectangle { width: 1; height: 30; color: "#35ffffff"; Layout.leftMargin: 4; Layout.rightMargin: 4 }

                    Rectangle {
                        implicitWidth: _optRow.implicitWidth + 18
                        implicitHeight: 34
                        radius: 10
                        color: win.optionsOpen ? "#30ffffff" : (_optMa.containsMouse ? "#1cffffff" : "transparent")
                        Layout.alignment: Qt.AlignVCenter

                        RowLayout {
                            id: _optRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: I18n.tr("Options")
                                color: "#FFFFFF"
                                font.family: "SF Pro Text"
                                font.pixelSize: 13
                                renderType: Text.NativeRendering
                            }

                            CFVI {
                                size: 12
                                icon: "notch/chevron-down.svg"
                                color: "#ccffffff"
                            }
                        }

                        MouseArea {
                            id: _optMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.optionsOpen = !win.optionsOpen
                        }
                    }

                    Rectangle {
                        implicitWidth: _actTxt.implicitWidth + 28
                        implicitHeight: 36
                        radius: 12
                        color: _actMa.containsMouse ? "#2090ff" : "#0a84ff"
                        Layout.alignment: Qt.AlignVCenter
                        Layout.leftMargin: 4

                        Text {
                            id: _actTxt
                            anchors.centerIn: parent
                            text: win.photo ? I18n.tr("Capturer") : I18n.tr("Enregistrer")
                            color: "#FFFFFF"
                            font.family: "SF Pro Text"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            renderType: Text.NativeRendering
                        }

                        MouseArea {
                            id: _actMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.shoot()
                        }
                    }
                }
            }
        }
    }

    component ToolBtn: Rectangle {
        id: tb

        property string icon: ""
        property string label: ""
        property bool active: false
        signal clicked()

        implicitWidth: Math.max(54, _tbLbl.implicitWidth + 14)
        implicitHeight: 48
        radius: 10
        color: tb.active ? "#38ffffff" : (_tbMa.containsMouse ? "#1cffffff" : "transparent")

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 3

            VectorImage {
                Layout.alignment: Qt.AlignHCenter
                width: 24
                height: 24
                source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/" + tb.icon)
                preferredRendererType: VectorImage.CurveRenderer
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: tb.active ? "#FFFFFF" : "#ccffffff"
                }
            }

            Text {
                id: _tbLbl
                Layout.alignment: Qt.AlignHCenter
                text: tb.label
                color: tb.active ? "#FFFFFF" : "#b8ffffff"
                font.family: "SF Pro Text"
                font.pixelSize: 10
                renderType: Text.NativeRendering
            }
        }

        MouseArea {
            id: _tbMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tb.clicked()
        }
    }

    component OptRow: Rectangle {
        id: orow

        property string label: ""
        property bool checked: false
        signal clicked()

        Layout.fillWidth: true
        implicitWidth: _orRow.implicitWidth + 20
        implicitHeight: 30
        radius: 7
        color: _orMa.containsMouse ? "#20ffffff" : "transparent"

        RowLayout {
            id: _orRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8

            Text {
                width: 14
                text: orow.checked ? "\u2713" : ""
                color: "#FFFFFF"
                font.pixelSize: 12
                renderType: Text.NativeRendering
            }

            Text {
                text: orow.label
                color: "#FFFFFF"
                font.family: "SF Pro Text"
                font.pixelSize: 13
                renderType: Text.NativeRendering
                Layout.fillWidth: true
            }
        }

        MouseArea {
            id: _orMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: orow.clicked()
        }
    }
}
