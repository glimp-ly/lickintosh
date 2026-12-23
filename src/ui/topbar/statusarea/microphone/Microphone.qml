import QtQuick
import QtQuick.VectorImage
import Quickshell
import Quickshell.Services.Pipewire
import qs.services

Item {
    id: root

    property int iconSize: 16

    readonly property var defaultSource: Pipewire.defaultAudioSource

    // Track all audio input nodes (sources + capture streams) so Quickshell binds
    // their properties (node.link-group, target.object) and audio mute state.
    readonly property var _trackedAudioInputs: {
        const out = []
        const nodes = Pipewire.nodes.values
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i]
            if (n && !n.isSink && n.audio) out.push(n)
        }
        return out
    }

    PwObjectTracker {
        objects: root._trackedAudioInputs
    }

    // Resolve the default source plus any upstream hardware sources feeding it
    // through PipeWire loopback/filter-chain virtual microphones.
    readonly property var _sourceChain: {
        const def = root.defaultSource
        if (!def) return { all: [], roots: [] }

        const nodes = Pipewire.nodes.values
        const linkGroups = Pipewire.linkGroups.values

        // Subscribe to ready/properties updates on tracked input nodes
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i]
            if (n && !n.isSink && n.audio) {
                void n.ready
                void n.properties
            }
        }

        function upstreamOf(node) {
            const found = []
            const seenLocal = {}
            function push(cand) {
                if (!cand || cand.id === node.id || seenLocal[cand.id]) return
                if (!cand.audio || cand.isSink || cand.isStream) return
                seenLocal[cand.id] = true
                found.push(cand)
            }

            const feeders = [node]
            const props = node.properties
            const lg = props ? props["node.link-group"] : ""
            if (lg) {
                for (let i = 0; i < nodes.length; i++) {
                    const n = nodes[i]
                    if (!n || n.id === node.id || n.isSink || !n.isStream) continue
                    const np = n.properties
                    if (np && np["node.link-group"] === lg) {
                        feeders.push(n)
                    }
                }
            }

            for (let f = 0; f < feeders.length; f++) {
                const feeder = feeders[f]
                for (let l = 0; l < linkGroups.length; l++) {
                    const link = linkGroups[l]
                    if (link && link.target && link.source && link.target.id === feeder.id) {
                        push(link.source)
                    }
                }
                const fp = feeder.properties
                const targetObj = fp ? (fp["target.object"] || fp["node.target"] || "") : ""
                if (targetObj) {
                    const tStr = String(targetObj)
                    for (let j = 0; j < nodes.length; j++) {
                        const cand = nodes[j]
                        if (!cand || cand.isSink || cand.isStream) continue
                        const cp = cand.properties
                        const serial = cp && cp["object.serial"] !== undefined ? String(cp["object.serial"]) : ""
                        if (cand.name === tStr || String(cand.id) === tStr || (serial && serial === tStr)) {
                            push(cand)
                        }
                    }
                }
            }
            return found
        }

        const all = []
        const roots = []
        const visited = {}
        let queue = [def]
        let depth = 0
        while (queue.length > 0 && depth < 6) {
            const nextQueue = []
            for (let q = 0; q < queue.length; q++) {
                const cur = queue[q]
                if (!cur || visited[cur.id]) continue
                visited[cur.id] = true
                all.push(cur)
                const ups = upstreamOf(cur)
                let hasUnvisited = false
                for (let u = 0; u < ups.length; u++) {
                    if (!visited[ups[u].id]) {
                        hasUnvisited = true
                        nextQueue.push(ups[u])
                    }
                }
                if (!hasUnvisited) {
                    roots.push(cur)
                }
            }
            queue = nextQueue
            depth++
        }
        return { all: all, roots: roots.length > 0 ? roots : all }
    }

    readonly property bool hasSource: _sourceChain.all.length > 0

    // Effectively muted if any source in the chain (virtual or underlying hardware) is muted.
    readonly property bool muted: {
        const list = root._sourceChain.all
        if (list.length === 0) return true
        for (let i = 0; i < list.length; i++) {
            const n = list[i]
            if (n && n.audio && n.audio.muted) return true
        }
        return false
    }

    function toggleMute() {
        const chain = root._sourceChain
        if (chain.all.length === 0) return
        if (root.muted) {
            // Unmute every node in the chain (hardware + virtual) so audio actually resumes
            for (let i = 0; i < chain.all.length; i++) {
                const n = chain.all[i]
                if (n && n.audio && n.audio.muted) n.audio.muted = false
            }
        } else {
            // Mute the underlying hardware root source(s) so external hardware shortcuts stay in sync
            for (let i = 0; i < chain.roots.length; i++) {
                const n = chain.roots[i]
                if (n && n.audio) n.audio.muted = true
            }
        }
    }

    implicitWidth: iconSize
    implicitHeight: iconSize

    VectorImage {
        anchors.centerIn: parent
        width: root.iconSize
        height: root.iconSize
        source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/notch/" + (root.muted ? "mic-off.svg" : "mic.svg"))
        preferredRendererType: VectorImage.CurveRenderer
        opacity: !root.hasSource ? 0.35 : (micMouse.containsMouse ? 0.75 : 1.0)

        Behavior on opacity {
            NumberAnimation {
                duration: ShellMotion.fade()
                easing.type: Easing.BezierSpline
                easing.bezierCurve: ShellMotion.effectsCurve
            }
        }
    }

    MouseArea {
        id: micMouse
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: root.hasSource ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.toggleMute()
    }
}
