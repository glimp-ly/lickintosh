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

    property string tool: "pen"
    property color strokeColor: "#ff453a"
    property real strokeWidth: 4
    property var strokes: []
    property var currentStroke: null

    readonly property var palette: ["#ff453a", "#ff9f0a", "#ffd60a", "#30d158", "#0a84ff", "#ffffff", "#000000"]

    screen: {
        var focused = Hyprland.focusedMonitor
        if (focused) {
            var s = Quickshell.screens.find(function(sc) { return sc.name === focused.name })
            if (s) return s
        }
        return Quickshell.screens[0]
    }

    anchors { top: true; left: true; right: true; bottom: true }
    color: "#cc000000"
    exclusiveZone: -1
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:screenshot-annotate"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function saveAnnotated() {
        canvasWrap.grabToImage(function(result) {
            if (result && result.saveToFile(ScreenshotState.lastPath)) {
                if (ScreenshotState.copyToClipboard) ClipboardState.copyImageFile(ScreenshotState.lastPath)
            }
            ScreenshotState.closeAnnotate()
        }, Qt.size(Math.max(1, Math.round(previewImg.sourceSize.width || canvasWrap.width)), Math.max(1, Math.round(previewImg.sourceSize.height || canvasWrap.height))))
    }

    function undo() {
        if (win.strokes.length === 0) return
        var next = win.strokes.slice(0, win.strokes.length - 1)
        win.strokes = next
        drawCanvas.requestPaint()
    }

    GlassBackdrop { element: "osd" }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: ScreenshotState.closeAnnotate()

        Item {
            id: toolbar
            width: _tRow.implicitWidth + 28
            height: 46
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 28
            z: 10

            BoxGlass {
                anchors.fill: parent
                radius: 16
                color: Qt.rgba(0.12, 0.12, 0.14, 0.85)
                rimStrength: 1.4
                light: "#24ffffff"
            }

            RowLayout {
                id: _tRow
                anchors.centerIn: parent
                spacing: 8

                Repeater {
                    model: [
                        { id: "pen",   icon: "notch/edit-2.svg" },
                        { id: "rect",  icon: "notch/square.svg" },
                        { id: "arrow", icon: "notch/arrow.svg" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        width: 32
                        height: 32
                        radius: 8
                        color: win.tool === modelData.id ? "#38ffffff" : "transparent"

                        CFVI {
                            anchors.centerIn: parent
                            size: 16
                            icon: modelData.icon
                            color: "#ffffff"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.tool = parent.modelData.id
                        }
                    }
                }

                Rectangle { width: 1; height: 22; color: "#30ffffff" }

                Repeater {
                    model: win.palette

                    delegate: Rectangle {
                        required property color modelData
                        width: 20
                        height: 20
                        radius: 10
                        color: modelData
                        border.width: win.strokeColor === modelData ? 2 : 1
                        border.color: win.strokeColor === modelData ? "#ffffff" : "#40ffffff"

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.strokeColor = parent.modelData
                        }
                    }
                }

                Rectangle { width: 1; height: 22; color: "#30ffffff" }

                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: 8
                    color: "#18ffffff"

                    CFVI {
                        anchors.centerIn: parent
                        size: 15
                        icon: "notch/rotate-ccw.svg"
                        color: win.strokes.length > 0 ? "#ffffff" : "#55ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.undo()
                    }
                }

                Rectangle {
                    implicitWidth: _saveLbl.implicitWidth + 22
                    implicitHeight: 30
                    radius: 10
                    color: "#0a84ff"

                    CFText {
                        id: _saveLbl
                        anchors.centerIn: parent
                        text: I18n.tr("Enregistrer")
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.saveAnnotated()
                    }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: "#24ffffff"

                    CFVI {
                        anchors.centerIn: parent
                        size: 13
                        icon: "notch/x.svg"
                        color: "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ScreenshotState.closeAnnotate()
                    }
                }
            }
        }

        Item {
            id: canvasWrap
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 24
            readonly property real maxW: win.width - 96
            readonly property real maxH: win.height - 140
            readonly property real imgAspect: previewImg.implicitHeight > 0 ? (previewImg.implicitWidth / previewImg.implicitHeight) : 1.6
            width: Math.min(maxW, maxH * imgAspect)
            height: width / imgAspect

            Image {
                id: previewImg
                anchors.fill: parent
                source: ScreenshotState.lastPath !== "" ? "file://" + ScreenshotState.lastPath : ""
                fillMode: Image.PreserveAspectFit
                cache: false
            }

            Canvas {
                id: drawCanvas
                anchors.fill: parent

                function drawOne(ctx, s) {
                    if (!s || !s.points || s.points.length === 0) return
                    ctx.strokeStyle = s.color
                    ctx.fillStyle = s.color
                    ctx.lineWidth = s.width
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    if (s.tool === "pen") {
                        ctx.beginPath()
                        ctx.moveTo(s.points[0].x, s.points[0].y)
                        for (var i = 1; i < s.points.length; i++) ctx.lineTo(s.points[i].x, s.points[i].y)
                        ctx.stroke()
                    } else if (s.tool === "rect" && s.points.length >= 2) {
                        var a = s.points[0]
                        var b = s.points[s.points.length - 1]
                        ctx.strokeRect(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(b.x - a.x), Math.abs(b.y - a.y))
                    } else if (s.tool === "arrow" && s.points.length >= 2) {
                        var p1 = s.points[0]
                        var p2 = s.points[s.points.length - 1]
                        ctx.beginPath()
                        ctx.moveTo(p1.x, p1.y)
                        ctx.lineTo(p2.x, p2.y)
                        ctx.stroke()
                        var ang = Math.atan2(p2.y - p1.y, p2.x - p1.x)
                        var head = 14
                        ctx.beginPath()
                        ctx.moveTo(p2.x, p2.y)
                        ctx.lineTo(p2.x - head * Math.cos(ang - 0.5), p2.y - head * Math.sin(ang - 0.5))
                        ctx.lineTo(p2.x - head * Math.cos(ang + 0.5), p2.y - head * Math.sin(ang + 0.5))
                        ctx.closePath()
                        ctx.fill()
                    }
                }

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    for (var i = 0; i < win.strokes.length; i++) drawOne(ctx, win.strokes[i])
                    if (win.currentStroke) drawOne(ctx, win.currentStroke)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.CrossCursor
                    onPressed: function(m) {
                        win.currentStroke = { tool: win.tool, color: win.strokeColor.toString(), width: win.strokeWidth, points: [{ x: m.x, y: m.y }] }
                        drawCanvas.requestPaint()
                    }
                    onPositionChanged: function(m) {
                        if (!win.currentStroke) return
                        win.currentStroke.points.push({ x: m.x, y: m.y })
                        drawCanvas.requestPaint()
                    }
                    onReleased: {
                        if (!win.currentStroke) return
                        var next = win.strokes.slice()
                        next.push(win.currentStroke)
                        win.strokes = next
                        win.currentStroke = null
                        drawCanvas.requestPaint()
                    }
                }
            }
        }
    }
}
