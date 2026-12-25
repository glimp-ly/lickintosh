import QtQuick
import Quickshell
import qs.services

Item {
    id: root

    property string wallpaperPath: ""
    property string element: ""
    property color tint: Theme.glassTintFor(root.element)
    property size screenSize: Qt.size(1920, 1080)
    property point windowPosition: Qt.point(0, 0)

    property bool captureWindows: true
    property bool showDesktopItems: root.monitorName === "" || (Quickshell.screens.length > 0 && root.monitorName === Quickshell.screens[0].name)
    property bool showDesktopWidgets: true
    property real windowOpacity: 1.0
    property var windowOpacityByClass: ({})
    property string monitorName: ""
    property rect captureRegion: glassRegion
    property rect glassRegion: Qt.rect(0, 0, 0, 0)
    property var quads: []
    property bool ready: true
    property bool warm: false
    property bool instantReveal: false
    property int captureInterval: 400

    // Scène exportée par le plugin Hyprland (niveau de layer sous lequel le verre est affiché :
    // "bottom", "top" ou "overlay"). Sans plugin ni module, la chaîne d'origine est utilisée.
    property bool useCompositorScene: ShellConfig.options.glass.compositorScene
    property string sceneLevel: {
        if (!captureWindows && !showDesktopWidgets)
            return "bottom"
        if (element === "dock" || element === "osd")
            return "top"
        return "overlay"
    }
    readonly property bool compositorScene: pluginLoader.item !== null && pluginLoader.item.ok
    // Raison du repli (vide si la scène du plugin est utilisée ou désactivée par la config)
    readonly property string sceneIssue: {
        if (!root.ready || !root.useCompositorScene || root.monitorName === "" || GlassTracker.sessionLocked) return ""
        if (pluginLoader.status === Loader.Error) return "module QML Lickintosh.Blur introuvable"
        if (pluginLoader.item !== null) return pluginLoader.item.ok ? "" : (pluginLoader.item.error !== "" ? pluginLoader.item.error : "connexion au plugin en cours")
        return pluginLoader.status === Loader.Loading ? "" : "module QML Lickintosh.Blur introuvable"
    }
    onSceneIssueChanged: GlassSceneStatus.report(String(root), root.sceneIssue)
    Component.onCompleted: GlassSceneStatus.report(String(root), root.sceneIssue)
    Component.onDestruction: GlassSceneStatus.forget(String(root))

    property real blurRadius: Theme.glassValue(root.element, "blurRadius")
    property real blurDownscale: 0.5
    property real aa: GlassTracker.backdropScale

    readonly property Item blurSource: root.blurRadius > 0.01 ? blurFinal : fb
    readonly property Item sceneSource: fb
    readonly property Item water: waterLoader.item
    readonly property bool captureSettled: warm && (compositorScene || !captureWindows || (windowsLoader.item !== null && windowsLoader.item.latched))
    readonly property string shaderDir: Quickshell.shellDir + "/assets/shaders/liquidglass/"

    function registerQuad(q) {
        if (root.quads.indexOf(q) === -1)
            root.quads.push(q)
        regionTimer.restart()
    }

    function unregisterQuad(q) {
        var i = root.quads.indexOf(q)
        if (i !== -1)
            root.quads.splice(i, 1)
        regionTimer.restart()
    }

    function invalidateRegion() {
        regionTimer.restart()
    }

    function recomputeRegion() {
        var x0 = 1e9
        var y0 = 1e9
        var x1 = -1e9
        var y1 = -1e9
        var any = false
        for (var i = 0; i < root.quads.length; i++) {
            var q = root.quads[i]
            if (!q || !q.visible)
                continue
            var qw = q.effectiveWidth !== undefined ? q.effectiveWidth : q.width
            var qh = q.effectiveHeight !== undefined ? q.effectiveHeight : q.height
            if (qw <= 0 || qh <= 0)
                continue
            any = true
            x0 = Math.min(x0, q.screenPosition.x)
            y0 = Math.min(y0, q.screenPosition.y)
            x1 = Math.max(x1, q.screenPosition.x + qw)
            y1 = Math.max(y1, q.screenPosition.y + qh)
        }
        var r = any ? Qt.rect(x0, y0, x1 - x0, y1 - y0) : Qt.rect(0, 0, 0, 0)
        if (r.x !== root.glassRegion.x || r.y !== root.glassRegion.y || r.width !== root.glassRegion.width || r.height !== root.glassRegion.height)
            root.glassRegion = r
    }

    onReadyChanged: {
        warm = false
        if (ready)
            warmTimer.restart()
    }

    Timer {
        id: regionTimer
        interval: 16
        onTriggered: root.recomputeRegion()
    }

    Timer {
        id: warmTimer
        interval: 50
        running: root.ready
        onTriggered: root.warm = true
    }

    width: 0
    height: 0

    Item {
        id: scene
        width: root.screenSize.width
        height: root.screenSize.height

        Loader {
            id: pluginLoader
            anchors.fill: parent
            active: root.ready && root.useCompositorScene && root.monitorName !== "" && !GlassTracker.sessionLocked
            source: "PluginScene.qml"
            onLoaded: {
                item.output = Qt.binding(function () { return root.monitorName })
                item.level = Qt.binding(function () { return root.sceneLevel })
            }
        }

        Loader {
            id: wallpaperLoader
            anchors.fill: parent
            active: root.ready && !root.compositorScene
            sourceComponent: WallpaperCrossfade {
                path: root.wallpaperPath
                targetSize: fb.textureSize
            }
        }

        Loader {
            id: desktopSnapshotLoader
            anchors.fill: parent
            active: root.ready && !root.compositorScene
            sourceComponent: DesktopSnapshot {
                shown: root.showDesktopItems
                widgetsShown: root.showDesktopWidgets
            }
        }

        Loader {
            id: windowsLoader
            anchors.fill: parent
            active: root.ready && root.captureWindows && !root.compositorScene && !GlassTracker.sessionLocked
            sourceComponent: GlassWindows {
                monitorName: root.monitorName
                region: root.captureRegion
                windowOpacity: root.windowOpacity
                opacityByClass: root.windowOpacityByClass
                captureInterval: root.captureInterval
            }
        }

        Rectangle {
            anchors.fill: parent
            color: root.tint
        }
    }

    Loader {
        id: waterLoader
        active: Theme.waterStyle !== "" && !Theme.plainSurfaces && root.ready
        sourceComponent: WaterField {
            backdrop: root
            screenSize: root.screenSize
            style: Theme.waterStyle
        }
    }

    ShaderEffectSource {
        id: fb
        visible: false
        live: root.ready
        sourceItem: scene
        hideSource: true
        textureSize: Qt.size(Math.max(1, Math.round(root.screenSize.width * root.aa)), Math.max(1, Math.round(root.screenSize.height * root.aa)))
        // mipmaps so the downscale below averages pixels instead of skipping them
        mipmap: true
    }

    // The 13-tap blur spaces its taps by u_radius: above 1 the gaps copy sharp details (text, window
    // edges) into streaks. Keep the taps dense and get the strength from downscaling instead.
    readonly property real blurScale: root.blurDownscale / Math.max(1, root.blurRadius)
    readonly property size blurSize: Qt.size(Math.max(1, Math.round(root.screenSize.width * root.aa * root.blurScale)),
                                             Math.max(1, Math.round(root.screenSize.height * root.aa * root.blurScale)))

    ShaderEffect {
        id: blurH
        visible: false
        width: root.blurSize.width
        height: root.blurSize.height
        property variant u_in: fb
        property vector2d u_direction: Qt.vector2d(1.0, 0.0)
        property vector2d u_resolution: Qt.vector2d(root.blurSize.width, root.blurSize.height)
        property real u_radius: Math.min(1, root.blurRadius)
        vertexShader: Qt.resolvedUrl(root.shaderDir + "LiquidGlassBlur.vert.qsb")
        fragmentShader: Qt.resolvedUrl(root.shaderDir + "LiquidGlassBlur.frag.qsb")
    }

    ShaderEffectSource {
        id: blurIntermediate
        visible: false
        live: root.ready && root.blurRadius > 0.01
        sourceItem: blurH
        textureSize: Qt.size(Math.max(1, Math.round(blurH.width)), Math.max(1, Math.round(blurH.height)))
    }

    ShaderEffect {
        id: blurV
        visible: false
        width: blurH.width
        height: blurH.height
        property variant u_in: blurIntermediate
        property vector2d u_direction: Qt.vector2d(0.0, 1.0)
        property vector2d u_resolution: Qt.vector2d(root.blurSize.width, root.blurSize.height)
        property real u_radius: Math.min(1, root.blurRadius)
        vertexShader: Qt.resolvedUrl(root.shaderDir + "LiquidGlassBlur.vert.qsb")
        fragmentShader: Qt.resolvedUrl(root.shaderDir + "LiquidGlassBlur.frag.qsb")
    }

    ShaderEffectSource {
        id: blurFinal
        visible: false
        live: root.ready && root.blurRadius > 0.01
        sourceItem: blurV
        textureSize: Qt.size(Math.max(1, Math.round(blurV.width)), Math.max(1, Math.round(blurV.height)))
    }
}
