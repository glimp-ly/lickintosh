pragma Singleton

import QtQuick
import Quickshell
import "StatusOrder.js" as O

Singleton {
    id: root

    readonly property var ids: O.DEFAULT_ORDER
    readonly property string configPos: ShellConfig.options.topbar.position || "top"
    property string barPos: "top"
    property bool barHidden: false
    property bool _settled: false
    readonly property bool isTopBar: root.barPos === "top"
    readonly property bool isBottomBar: root.barPos === "bottom"
    readonly property bool isLeftBar: root.barPos === "left"
    readonly property bool isRightBar: root.barPos === "right"
    readonly property bool isVerticalBar: root.isLeftBar || root.isRightBar
    readonly property int barThickness: root.isVerticalBar ? 44 : 32
    readonly property bool effectiveFloating: ShellConfig.options.topbar.floating && ShellConfig.options.topbar.background !== "none"
    readonly property int topBarOffset: root.effectiveFloating ? 6 : 0
    readonly property int edgeInset: root.barThickness + root.topBarOffset
    readonly property string notchPos: {
        var p = ShellConfig.options.topbar.notchPosition || "auto"
        return p === "auto" ? root.barPos : p
    }
    readonly property bool notchInBar: !root.isVerticalBar && root.notchPos === root.barPos
    readonly property bool notchVerticalInBar: root.isVerticalBar && root.notchPos === root.barPos
    readonly property bool notchSide: root.notchPos === "left" || root.notchPos === "right"
    readonly property real notchEdgeOffset: (root.notchPos === root.barPos) ? (root.edgeInset + 6) : 6

    Timer {
        interval: 1500
        running: true
        onTriggered: root._settled = true
    }

    Timer {
        id: _swap
        interval: ShellMotion.spatial()
        onTriggered: {
            root.barPos = root.configPos
            root.barHidden = false
        }
    }

    Component.onCompleted: root.barPos = root.configPos

    onConfigPosChanged: {
        if (root.configPos === root.barPos) return
        if (!root._settled) {
            root.barPos = root.configPos
            return
        }
        root.barHidden = true
        _swap.restart()
    }

    readonly property var controlIds: root.order.filter(function (id) { return id.indexOf("qc:") === 0 })

    function hasControl(id) {
        return root.order.indexOf("qc:" + id) !== -1 && !root.isHidden("qc:" + id)
    }

    function setControl(id, on) {
        var key = "qc:" + id
        if (on) {
            ShellConfig.options.topbar.statusOrder = O.addId(ShellConfig.options.topbar.statusOrder, key)
            ShellConfig.options.topbar.statusHidden = O.toggleHidden(ShellConfig.options.topbar.statusHidden, key, false)
        } else {
            ShellConfig.options.topbar.statusOrder = O.removeId(ShellConfig.options.topbar.statusOrder, key)
            ShellConfig.options.topbar.statusHidden = O.toggleHidden(ShellConfig.options.topbar.statusHidden, key, false)
        }
    }
    readonly property var order: O.normalize(ShellConfig.options.topbar.statusOrder)
    readonly property var visibleIds: O.visibleOrder(ShellConfig.options.topbar.statusOrder, ShellConfig.options.topbar.statusHidden)

    readonly property var flagKeys: ({
        tray: "showSystemTray", microphone: "showMicrophone", bluetooth: "showBluetooth", wifi: "showWifi",
        spotlight: "showSpotlight", controlcenter: "showControlCenter", ai: "showAI",
        clock: "clockVisible", battery: "batteryVisible"
    })

    function isShown(id) {
        var key = root.flagKeys[id]
        if (key) return ShellConfig.options.topbar[key]
        return !root.isHidden(id)
    }

    function setShown(id, on) {
        var key = root.flagKeys[id]
        if (key) ShellConfig.options.topbar[key] = on
        else root.setHidden(id, !on)
    }

    function isHidden(id) {
        return O.isHidden(ShellConfig.options.topbar.statusHidden, id)
    }

    function setHidden(id, hide) {
        ShellConfig.options.topbar.statusHidden = O.toggleHidden(ShellConfig.options.topbar.statusHidden, id, hide)
    }

    function move(id, delta) {
        ShellConfig.options.topbar.statusOrder = O.move(ShellConfig.options.topbar.statusOrder, id, delta)
    }

    function reset() {
        ShellConfig.options.topbar.statusOrder = []
        ShellConfig.options.topbar.statusHidden = O.DEFAULT_HIDDEN.slice()
    }

    function trayIsHidden(id) {
        return O.isHidden(ShellConfig.options.topbar.trayHidden, id)
    }

    function setTrayHidden(id, hide) {
        ShellConfig.options.topbar.trayHidden = O.toggleHidden(ShellConfig.options.topbar.trayHidden, id, hide)
    }
}
