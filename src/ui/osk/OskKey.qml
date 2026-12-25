import QtQuick
import QtQuick.Layouts
import qs.services

Rectangle {
    id: root

    property var keyData
    readonly property string kind: root.keyData.keytype
    readonly property int keycode: root.keyData.keycode !== undefined ? root.keyData.keycode : -1
    readonly property string shape: root.keyData.shape
    readonly property bool isShift: OskState.shiftKeys.indexOf(root.keycode) !== -1
    readonly property bool isBackspace: root.keyData.label.toLowerCase() === "backspace"
    readonly property bool isEnter: root.keyData.label.toLowerCase() === "enter" || root.keyData.label.toLowerCase() === "return"
    property bool modOn: false
    property bool down: false
    readonly property bool toggled: root.isShift ? OskState.shiftMode > 0 : (root.kind === "modkey" ? root.modOn : false)

    readonly property var widthFactors: ({ normal: 1, fn: 1, tab: 1.6, caps: 1.9, shift: 2.5, control: 1.3 })
    readonly property real baseSize: 46

    implicitWidth: root.baseSize * (root.widthFactors[root.shape] || 1)
    implicitHeight: root.shape === "fn" ? root.baseSize * 0.7 : root.baseSize
    Layout.fillWidth: root.shape === "space" || root.shape === "expand"
    radius: 9
    opacity: root.shape === "empty" ? 0.25 : 1
    color: root.toggled ? Theme.accent
         : (root.down ? (Theme.isLight ? "#45000000" : "#40ffffff")
                      : (Theme.isLight ? "#ccffffff" : "#20ffffff"))
    border.width: 1
    border.color: root.toggled ? "transparent" : (Theme.isLight ? "#1c000000" : "#18ffffff")

    function pressed() {
        if (root.keycode < 0) return
        root.down = true
        OskState.press(root.keycode)
        if (root.isShift && OskState.shiftMode === 0) OskState.shiftMode = 1
    }

    function released() {
        if (root.keycode < 0) return
        root.down = false
        if (root.kind === "normal") {
            OskState.release(root.keycode)
            if (OskState.shiftMode === 1) OskState.releaseShiftKeys()
        } else if (root.isShift) {
            if (OskState.shiftMode === 1) {
                if (!_caps.hasStarted) {
                    _caps.hasStarted = true
                    _caps.canCaps = true
                    _caps.start()
                } else if (_caps.canCaps) {
                    OskState.shiftMode = 2
                } else {
                    OskState.releaseShiftKeys()
                }
            } else if (OskState.shiftMode === 2) {
                OskState.releaseShiftKeys()
            }
        } else if (root.kind === "modkey") {
            root.modOn = !root.modOn
            if (!root.modOn) OskState.release(root.keycode)
        }
    }

    Timer {
        id: _caps
        property bool hasStarted: false
        property bool canCaps: false
        interval: 300
        onTriggered: _caps.canCaps = false
    }

    Connections {
        target: OskState
        enabled: root.isShift
        function onShiftModeChanged() {
            if (OskState.shiftMode === 0) _caps.hasStarted = false
        }
    }

    Text {
        anchors.centerIn: parent
        font.family: "SF Pro Text"
        font.pixelSize: root.shape === "fn" ? 12 : 17
        color: root.toggled ? "#ffffff" : (Theme.isLight ? "#1c1c1e" : "#ffffff")
        renderType: Text.NativeRendering
        text: root.isBackspace ? "\u232b"
            : root.isEnter ? "\u21b5"
            : OskState.shiftMode === 2 ? (root.keyData.labelCaps || root.keyData.labelShift || root.keyData.label)
            : OskState.shiftMode === 1 ? (root.keyData.labelShift || root.keyData.label)
            : root.keyData.label
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.shape !== "empty"
        onPressed: root.pressed()
        onReleased: root.released()
        onCanceled: root.released()
    }
}
