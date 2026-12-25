import QtQuick
import qs.components

Item {
    id: root

    signal closeRequested()
    property bool needsKeyboard: false
    property var menuHandle: null

    readonly property real hostX: root.parent ? root.parent.x : 0
    readonly property real hostW: root.Window.window ? root.Window.window.width : 0

    implicitHeight: list.implicitHeight

    TrayMenuList {
        id: list
        anchors.left: parent.left
        anchors.right: parent.right
        menu: root.menuHandle
        flyoutLeft: root.hostW > 0 && (root.hostX + root.width + 310 > root.hostW)
        onCloseRequested: root.closeRequested()
    }
}
