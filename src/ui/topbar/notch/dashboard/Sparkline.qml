import QtQuick
import qs.services

Item {
    id: root

    property var values: []
    property color lineColor: Theme.accent

    implicitWidth: 120
    implicitHeight: 56
    onValuesChanged: canvas.requestPaint()
    onLineColorChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
    Component.onCompleted: canvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: "#141414"
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        anchors.margins: 4
        onAvailableChanged: if (available) requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var v = root.values
            if (!v || v.length === 0 || width <= 0 || height <= 0) return

            function yAt(raw) {
                var n = Number(raw)
                if (!isFinite(n)) n = 0
                return height - height * Math.min(1, Math.max(0, n / 100))
            }

            ctx.beginPath()
            if (v.length === 1) {
                var y0 = yAt(v[0])
                ctx.moveTo(0, y0)
                ctx.lineTo(width, y0)
            } else {
                var step = width / (v.length - 1)
                for (var i = 0; i < v.length; i++) {
                    var x = i * step
                    var y = yAt(v[i])
                    if (i === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
            }
            ctx.globalAlpha = 1.0
            ctx.strokeStyle = root.lineColor
            ctx.lineWidth = 1.5
            ctx.lineJoin = "round"
            ctx.stroke()
            ctx.lineTo(width, height)
            ctx.lineTo(0, height)
            ctx.closePath()
            ctx.globalAlpha = 0.18
            ctx.fillStyle = root.lineColor
            ctx.fill()
        }
    }
}
