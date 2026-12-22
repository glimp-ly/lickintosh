import QtQuick
import qs.components

Item {
    id: root

    signal closeRequested()
    property bool needsKeyboard: false
    property var menuHandle: null

    implicitHeight: list.implicitHeight

    TrayMenuList {
        id: list
        anchors.left: parent.left
        anchors.right: parent.right
        menu: root.menuHandle
        flyoutLeft: root.mapToItem(null, 0, 0).x + root.width + 310 > Window.width
        onCloseRequested: root.closeRequested()
    }
}
