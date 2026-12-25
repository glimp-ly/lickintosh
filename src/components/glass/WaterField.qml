import QtQuick
import Quickshell
import qs.services

Item {
    id: root

    property Item backdrop: null
    property size screenSize: Qt.size(1920, 1080)
    property string style: "calme"

    readonly property var presets: ({
        calme: { swell: 0.45, caustic: 0, tint: 0, streak: 0, fall: 0, vortex: 0, spin: 0, gain: 1.0, flow: 0, rain: 0, cascade: 0 },
        pluie: { swell: 0.3, caustic: 1.0, tint: 0, streak: 0, fall: 0, vortex: 0, spin: 0, gain: 0.55, flow: 0, rain: 22, cascade: 0 },
        cascade: { swell: 0.25, caustic: 0, tint: 0, streak: 1.0, fall: 0.9, vortex: 0, spin: 0, gain: 1.0, flow: 0, rain: 0, cascade: 0 },
        tourbillon: { swell: 0.2, caustic: 0.5, tint: 0, streak: 0, fall: 0, vortex: 1.0, spin: 1.0, gain: 1.0, flow: 0, rain: 0, cascade: 0 },
        lagon: { swell: 0.8, caustic: 2.5, tint: 2, streak: 0, fall: 0, vortex: 0, spin: 0, gain: 1.0, flow: 0, rain: 0, cascade: 0 }
    })
    readonly property var preset: root.presets[root.style] || root.presets.calme

    readonly property int simWidth: 640
    readonly property int simHeight: Math.max(64, Math.round(root.simWidth * root.screenSize.height / Math.max(1, root.screenSize.width)))
    readonly property Item heightMap: simSource
    property real time: 0
    readonly property bool running: root.backdrop !== null && root.backdrop.glassRegion.width > 0 && root.backdrop.ready && !GameMode.enabled && !GlassTracker.sessionLocked
    property int _clearFrames: 2

    onSimWidthChanged: root._clearFrames = 2
    onSimHeightChanged: root._clearFrames = 2
    Component.onCompleted: root._clearFrames = 2

    property var queue: []
    property real accumulator: 0
    property real stepCounter: 0
    property var pending: []

    readonly property rect region: root.backdrop ? root.backdrop.glassRegion : Qt.rect(0, 0, 0, 0)
    readonly property vector4d vortexInfo: Qt.vector4d(root.region.x + root.region.width / 2, root.region.y + root.region.height / 2,
        root.region.width > 0 ? Math.max(70, Math.min(420, Math.min(root.region.width, root.region.height) * 0.5)) : 0, 0)

    property real lastX: -1
    property real lastY: -1

    readonly property real stepSeconds: 1 / 60

    function enqueue(x, y, radius, strength) {
        if (root.queue.length > 96)
            return
        root.queue.push(Qt.vector4d(x, y, radius, strength))
    }

    function raindrop(x, y, radius, strength) {
        root.enqueue(x, y, radius, strength)
        root.pending.push({ t: 4, v: Qt.vector4d(x, y, radius, -strength * 0.7) })
        root.pending.push({ t: 9, v: Qt.vector4d(x, y, radius * 1.2, strength * 0.4) })
        root.pending.push({ t: 15, v: Qt.vector4d(x, y, radius * 1.4, -strength * 0.22) })
    }

    function splash(nx, ny, radius, strength) {
        root.enqueue(nx, ny, radius, strength)
    }

    function wake(nx, ny, radius, strength) {
        var W = root.screenSize.width
        var H = root.screenSize.height
        var px = root.lastX
        var py = root.lastY
        var dpx = px >= 0 ? Math.hypot((nx - px) * W, (ny - py) * H) : 0
        wakeReset.restart()
        if (px >= 0 && dpx < 2)
            return
        root.lastX = nx
        root.lastY = ny
        if (px < 0 || dpx > 160)
            return
        var spacing = Math.max(2, radius * W * 0.7)
        var n = Math.max(1, Math.min(8, Math.ceil(dpx / spacing)))
        var k = strength * Math.min(1, dpx / 12) / Math.sqrt(n)
        for (var i = 1; i <= n; i++) {
            var f = i / n
            root.enqueue(px + (nx - px) * f, py + (ny - py) * f, radius, k)
        }
    }

    function rects() {
        var out = []
        if (!root.backdrop)
            return out
        var qs = root.backdrop.quads
        for (var i = 0; i < qs.length; i++) {
            var q = qs[i]
            if (!q || !q.visible || q.effectiveWidth <= 0 || q.effectiveHeight <= 0)
                continue
            out.push({
                x: q.screenPosition.x / root.screenSize.width,
                y: q.screenPosition.y / root.screenSize.height,
                w: q.effectiveWidth / root.screenSize.width,
                h: q.effectiveHeight / root.screenSize.height
            })
        }
        return out
    }

    function emit(dt) {
        var p = root.preset
        if (p.rain <= 0 && p.cascade <= 0)
            return
        var all = root.rects()
        var rs = all
        if (rs.length === 0)
            return
        var area = 0
        for (var i = 0; i < rs.length; i++)
            area += rs[i].w * rs[i].h
        function pick() {
            var t = Math.random() * area
            for (var k = 0; k < rs.length; k++) {
                t -= rs[k].w * rs[k].h
                if (t <= 0)
                    return rs[k]
            }
            return rs[rs.length - 1]
        }
        var density = Math.max(area, 0.06)
        if (p.rain > 0 && Math.random() < p.rain * density * dt) {
            var r = pick()
            var md = Math.min(r.w * root.screenSize.width, r.h * root.screenSize.height)
            var k = Math.max(0, Math.min(1, (md - 40) / 200))
            root.raindrop(r.x + Math.random() * r.w, r.y + Math.random() * r.h, (0.0022 + 0.0033 * k) * (0.8 + Math.random() * 0.5), (0.022 + Math.random() * 0.03) * (0.6 + 0.4 * k))
        }
        if (p.cascade > 0) {
            if (Math.random() < 8 * density * dt) {
                var b = pick()
                root.enqueue(b.x + Math.random() * b.w, b.y + b.h - 0.004, 0.014, 0.16)
            }
        }
    }

    function advanceStep() {
        if (root._clearFrames > 0) {
            root._clearFrames--
            var zero = Qt.vector4d(0, 0, 0.01, 0)
            sim.drop0 = zero
            sim.drop1 = zero
            sim.drop2 = zero
            sim.drop3 = zero
            sim.advance = 0
            simSource.scheduleUpdate()
            return
        }
        root.emit(root.stepSeconds)
        var keep = []
        for (var j = 0; j < root.pending.length; j++) {
            var it = root.pending[j]
            it.t -= 1
            if (it.t <= 0)
                root.enqueue(it.v.x, it.v.y, it.v.z, it.v.w)
            else
                keep.push(it)
        }
        root.pending = keep
        var d = []
        for (var i = 0; i < 4; i++)
            d.push(root.queue.length > 0 ? root.queue.shift() : Qt.vector4d(0, 0, 0.01, 0))
        sim.drop0 = d[0]
        sim.drop1 = d[1]
        sim.drop2 = d[2]
        sim.drop3 = d[3]
        root.stepCounter = root.stepCounter >= 1000000 ? 1 : root.stepCounter + 1
        sim.advance = root.stepCounter
        simSource.scheduleUpdate()
    }

    Timer {
        id: wakeReset
        interval: 120
        onTriggered: {
            root.lastX = -1
            root.lastY = -1
        }
    }

    FrameAnimation {
        running: root.running
        onTriggered: {
            var dt = Math.min(frameTime, 0.1)
            root.time += dt
            root.accumulator += dt
            if (root.accumulator < root.stepSeconds)
                return
            root.accumulator -= root.stepSeconds
            if (root.accumulator > root.stepSeconds)
                root.accumulator = 0
            root.advanceStep()
        }
    }

    ShaderEffect {
        id: sim
        visible: false
        blending: false
        width: root.simWidth
        height: root.simHeight

        property variant prevState: simSource
        property vector4d drop0: Qt.vector4d(0, 0, 0.01, 0)
        property vector4d drop1: Qt.vector4d(0, 0, 0.01, 0)
        property vector4d drop2: Qt.vector4d(0, 0, 0.01, 0)
        property vector4d drop3: Qt.vector4d(0, 0, 0.01, 0)
        property vector2d texel: Qt.vector2d(1 / root.simWidth, 1 / root.simHeight)
        property vector2d flow: Qt.vector2d(0, root.preset.flow)
        property real aspect: root.screenSize.width / Math.max(1, root.screenSize.height)
        property real damping: 0.985
        property real advance: 0

        vertexShader: Qt.resolvedUrl(Quickshell.shellDir + "/assets/shaders/watergl/WaterSim.vert.qsb")
        fragmentShader: Qt.resolvedUrl(Quickshell.shellDir + "/assets/shaders/watergl/WaterSim.frag.qsb")
    }

    ShaderEffectSource {
        id: simSource
        visible: false
        live: false
        recursive: true
        hideSource: true
        smooth: true
        format: ShaderEffectSource.RGBA16F
        sourceItem: sim
        textureSize: Qt.size(root.simWidth, root.simHeight)
    }
}
