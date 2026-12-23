import QtQuick
import Quickshell
import qs.services

Item {
    id: root

    property real progress: 0
    property rect bar: Qt.rect(0, 0, 0, 0)
    property real barRadius: 30
    property real bubbleCenterY: 0
    property real rightEdge: 0
    property real bubbleRadius: 29
    property real bubbleGap: 10
    property real neckSmoothing: 26
    property real rimWidth: 1.6
    property color baseColor: "#c01e1e1e"
    property color rimColor: "#20ffffff"
    property vector2d lightDir: Qt.vector2d(1, 1)

    readonly property Item registered: GlassRegistry.lookup(QsWindow.window)
    readonly property string element: registered ? registered.element : ""
    property Item backdrop: Theme.useGlass(root) ? registered : null
    readonly property color effectiveBase: Theme.plainSurfaces && Theme.themed(root) ? Theme.surfaceFor(root.element) : root.baseColor
    readonly property bool glassOn: backdrop !== null && backdrop.ready && backdrop.captureSettled
    property point screenOrigin: Qt.point(0, 0)
    readonly property point screenPosition: root.screenOrigin
    readonly property real effectiveWidth: root.width
    readonly property real effectiveHeight: root.height
    property Item _registeredBackdrop: null

    function updateRegistration() {
        if (root._registeredBackdrop === root.backdrop)
            return
        if (root._registeredBackdrop)
            root._registeredBackdrop.unregisterQuad(root)
        root._registeredBackdrop = root.backdrop
        if (root._registeredBackdrop)
            root._registeredBackdrop.registerQuad(root)
    }

    function syncOrigin() {
        if (!root.backdrop)
            return
        var p = root.mapToItem(null, 0, 0)
        var wp = root.backdrop.windowPosition
        var nx = wp.x + p.x
        var ny = wp.y + p.y
        if (nx !== root.screenOrigin.x || ny !== root.screenOrigin.y) {
            root.screenOrigin = Qt.point(nx, ny)
            root.backdrop.invalidateRegion()
        }
    }

    onXChanged: syncOrigin()
    onYChanged: syncOrigin()
    onWidthChanged: {
        syncOrigin()
        if (root.backdrop)
            root.backdrop.invalidateRegion()
    }
    onHeightChanged: {
        syncOrigin()
        if (root.backdrop)
            root.backdrop.invalidateRegion()
    }
    onVisibleChanged: {
        if (root.backdrop)
            root.backdrop.invalidateRegion()
    }
    onBackdropChanged: {
        updateRegistration()
        syncOrigin()
    }
    Component.onCompleted: {
        updateRegistration()
        syncOrigin()
    }
    Component.onDestruction: {
        if (root._registeredBackdrop) {
            root._registeredBackdrop.unregisterQuad(root)
            root._registeredBackdrop = null
        }
    }

    Connections {
        target: root.Window.window
        ignoreUnknownSignals: true

        function onAfterAnimating() {
            root.syncOrigin()
        }
    }

    readonly property Item water: root.backdrop && root.backdrop.water ? root.backdrop.water : null
    readonly property bool watery: root.water !== null && root.glassOn

    HoverHandler {
        id: hover
        onPointChanged: {
            if (!hover.hovered || !root.water)
                return
            var gx = root.screenOrigin.x + hover.point.position.x
            var gy = root.screenOrigin.y + hover.point.position.y
            root.water.wake(gx / root.backdrop.screenSize.width, gy / root.backdrop.screenSize.height, 0.005, 0.012)
        }
    }

    readonly property real pad: 24
    readonly property real totalDuration: ShellMotion.split() + 3 * ShellMotion.stagger()

    function smooth(t) {
        const c = Math.max(0, Math.min(1, t))
        return c * c * (3 - 2 * c)
    }

    readonly property var buds: {
        const split = Math.max(1, ShellMotion.split())
        const stagger = ShellMotion.stagger()
        const out = []
        let edge = root.bar.x + root.bar.width
        for (let i = 0; i < 4; i++) {
            const t = Math.max(0, Math.min(1, (root.progress * root.totalDuration - i * stagger) / split))
            if (t <= 0) {
                out.push({ x: edge, y: root.bubbleCenterY, r: 0, k: 0, t: 0 })
                continue
            }
            const r = root.bubbleRadius * root.smooth(t / 0.55)
            const overlap = 0.55 * r + (-root.bubbleGap - 0.55 * r) * root.smooth(t)
            const cx = edge + r - overlap
            const k = root.neckSmoothing * (1 - root.smooth((t - 0.5) / 0.5))
            out.push({ x: cx, y: root.bubbleCenterY, r: r, k: k, t: t })
            edge = cx + r
        }
        return out
    }

    x: root.bar.x - root.pad
    y: root.bar.y - root.pad
    width: root.rightEdge - root.bar.x + 2 * root.pad
    height: root.bar.height + 2 * root.pad

    function budVector(i) {
        const b = root.buds[i]
        return Qt.vector4d(b.x - root.x, b.y - root.y, b.r, b.k)
    }

    ShaderEffect {
        anchors.fill: parent
        blending: true
        visible: !root.glassOn
        property vector2d itemSize: Qt.vector2d(root.width, root.height)
        property vector4d bar: Qt.vector4d(root.pad, root.pad, root.bar.width, root.bar.height)
        property real barRadius: root.barRadius
        property real rimWidth: root.rimWidth
        property vector2d lightDir: root.lightDir
        property vector4d baseColor: root.glassOn ? Qt.vector4d(0, 0, 0, 0) : Qt.vector4d(root.effectiveBase.r, root.effectiveBase.g, root.effectiveBase.b, root.effectiveBase.a)
        property vector4d rimColor: root.glassOn ? Qt.vector4d(0, 0, 0, 0) : Qt.vector4d(root.rimColor.r, root.rimColor.g, root.rimColor.b, root.rimColor.a)
        property vector4d bud0: root.budVector(0)
        property vector4d bud1: root.budVector(1)
        property vector4d bud2: root.budVector(2)
        property vector4d bud3: root.budVector(3)
        fragmentShader: Qt.resolvedUrl(Quickshell.shellDir + "/assets/shaders/splitglass.frag.qsb")
    }

    ShaderEffect {
        anchors.fill: parent
        blending: true
        visible: root.glassOn && root.backdrop !== null && !root.watery && !!backTex

        property variant backTex: root.backdrop ? root.backdrop.blurSource : null
        property vector2d itemSize: Qt.vector2d(root.width, root.height)
        property vector4d bar: Qt.vector4d(root.pad, root.pad, root.bar.width, root.bar.height)
        property real barRadius: root.barRadius
        property vector4d bud0: root.budVector(0)
        property vector4d bud1: root.budVector(1)
        property vector4d bud2: root.budVector(2)
        property vector4d bud3: root.budVector(3)
        property vector2d backgroundSize: root.backdrop ? Qt.vector2d(root.backdrop.screenSize.width, root.backdrop.screenSize.height) : Qt.vector2d(1, 1)
        property vector2d screenOrigin: Qt.vector2d(root.screenOrigin.x, root.screenOrigin.y)
        property vector2d halfpixel: root.backdrop ? Qt.vector2d(0.5 / root.backdrop.screenSize.width, 0.5 / root.backdrop.screenSize.height) : Qt.vector2d(0, 0)
        property real thickness: root.bar.height * 0.35
        property real refractionWidth: 18.0
        property real rgbDriftStrength: 2.88
        property real highlightWidth: 3.5
        property real highlightStrength: 0.1
        property real saturation: 1.33
        property real centerOpacity: 0.98
        property real darkThreshold: ShellConfig.options.appearance.glassAutoDarken ? ShellConfig.options.appearance.glassDarkenThreshold : 1.0
        property real darkStrength: ShellConfig.options.appearance.glassAutoDarken ? ShellConfig.options.appearance.glassDarkenStrength : 0.0

        vertexShader: Qt.resolvedUrl(Quickshell.shellDir + "/assets/shaders/liquidglass/SplitLiquidGlass.vert.qsb")
        fragmentShader: Qt.resolvedUrl(Quickshell.shellDir + "/assets/shaders/liquidglass/SplitLiquidGlass.frag.qsb")
    }

    ShaderEffect {
        anchors.fill: parent
        blending: true
        visible: root.watery && !!sceneTex && !!blurTex && !!heightTex

        property variant sceneTex: root.backdrop ? root.backdrop.sceneSource : null
        property variant blurTex: root.backdrop ? root.backdrop.blurSource : null
        property variant heightTex: root.water ? root.water.heightMap : null
        property vector4d cornerRadius: Qt.vector4d(0, 0, 0, 0)
        property vector2d blurSize: Qt.vector2d(root.width, root.height)
        property vector2d backgroundSize: root.backdrop ? Qt.vector2d(root.backdrop.screenSize.width, root.backdrop.screenSize.height) : Qt.vector2d(1, 1)
        property vector2d screenOrigin: Qt.vector2d(root.screenOrigin.x, root.screenOrigin.y)
        property vector2d simTexel: root.water ? Qt.vector2d(1 / root.water.simWidth, 1 / root.water.simHeight) : Qt.vector2d(0.01, 0.012)
        property real time: root.water ? root.water.time : 0
        property real swell: root.water ? root.water.preset.swell : 0
        property real causticGain: root.water ? root.water.preset.caustic : 1
        property real tintMode: root.water ? root.water.preset.tint : 0
        property real streak: root.water ? root.water.preset.streak : 0
        property real fallSpeed: root.water ? root.water.preset.fall : 0
        property real vortexAmount: root.water ? root.water.preset.vortex : 0
        property real spin: root.water ? root.water.preset.spin : 0
        property real waveGain: root.water ? root.water.preset.gain : 1
        property real sharpness: 0.72
        property real materialOpacity: Theme.glassValue(root.element, "materialOpacity")
        property real highlightWidth: 3.5
        property real highlightStrength: 0.1
        property real darkThreshold: ShellConfig.options.appearance.glassAutoDarken ? ShellConfig.options.appearance.glassDarkenThreshold : 1.0
        property real darkStrength: ShellConfig.options.appearance.glassAutoDarken ? ShellConfig.options.appearance.glassDarkenStrength : 0.0
        property vector4d vortex: root.water ? root.water.vortexInfo : Qt.vector4d(0, 0, 0, 0)
        property real shapeMode: 1
        property vector4d bar: Qt.vector4d(root.pad, root.pad, root.bar.width, root.bar.height)
        property real barRadius: root.barRadius
        property vector4d bud0: root.budVector(0)
        property vector4d bud1: root.budVector(1)
        property vector4d bud2: root.budVector(2)
        property vector4d bud3: root.budVector(3)

        vertexShader: Qt.resolvedUrl(Quickshell.shellDir + "/assets/shaders/watergl/WaterGlass.vert.qsb")
        fragmentShader: Qt.resolvedUrl(Quickshell.shellDir + "/assets/shaders/watergl/WaterGlass.frag.qsb")
    }
}
