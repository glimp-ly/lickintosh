import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import qs.ui.topbar.menubar.globalmenu
import qs.components
import qs.services

RowLayout {
    id: root
    property bool vertical: false
    spacing: 16
    visible: GlobalMenuService.hasWindow
    property int openIndex: -1

    Connections {
        target: WorkspaceWatcher

        function onChanged() {
            root.openIndex = -1
        }
    }
    property int overflowStart: 999
    property int reservedLeft: 140
    property int reservedRight: 260

    function recomputeOverflow() {
        if (root.vertical) {
            root.overflowStart = 0
            return
        }
        var avail = Window.width - root.reservedLeft - root.reservedRight
        var used = 0
        var cut = repeaterMain.count
        for (var i = 0; i < repeaterMain.count; i++) {
            var it = repeaterMain.itemAt(i)
            if (!it) continue
            used += it.implicitWidth + root.spacing
            if (used > avail) {
                cut = i
                break
            }
        }
        root.overflowStart = cut
    }

    function openMenu(index, x, items) {
        root.openIndex = index
        popup.xPos = x
        popup.items = items
    }

    function openOverflow(x, y) {
        root.openIndex = -2
        overflowPopup.xPos = x
        overflowPopup.yPos = y
        var hidden = []
        var start = root.vertical ? 0 : root.overflowStart
        for (var i = start; i < GlobalMenuService.menus.length; i++) {
            hidden.push({ label: GlobalMenuService.menus[i].label, submenu: GlobalMenuService.menus[i].items })
        }
        overflowPopup.items = hidden
    }

    onWidthChanged: root.recomputeOverflow()
    Connections {
        target: GlobalMenuService
        function onMenusChanged() {
            root.recomputeOverflow()
            root.openIndex = -1
        }
        function onAppIdChanged() {
            root.openIndex = -1
        }
    }
    Component.onCompleted: root.recomputeOverflow()

    Repeater {
        id: repeaterMain
        model: GlobalMenuService.menus

        delegate: Text {
            id: menuLabel
            required property var modelData
            required property int index
            visible: !root.vertical && index < root.overflowStart
            text: modelData.label
            color: "#FFFFFF"
            font.pixelSize: 13
            renderType: Text.NativeRendering
            Layout.alignment: Qt.AlignVCenter

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    if (root.openIndex !== -1 && root.openIndex !== menuLabel.index) {
                        var p = menuLabel.mapToItem(null, 0, menuLabel.height)
                        root.openMenu(menuLabel.index, p.x, menuLabel.modelData.items)
                    }
                }
                onClicked: {
                    if (root.openIndex === menuLabel.index) {
                        root.openIndex = -1
                    } else {
                        var p = menuLabel.mapToItem(null, 0, menuLabel.height)
                        root.openMenu(menuLabel.index, p.x, menuLabel.modelData.items)
                    }
                }
            }
        }
    }

    Text {
        id: overflowBtn
        visible: !root.vertical && root.overflowStart < GlobalMenuService.menus.length
        text: "··"
        color: "#FFFFFF"
        font.pixelSize: 13
        renderType: Text.NativeRendering
        Layout.alignment: Qt.AlignVCenter

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: {
                if (root.openIndex !== -1) {
                    var p = overflowBtn.mapToItem(null, 0, overflowBtn.height)
                    root.openOverflow(p.x, p.y)
                }
            }
            onClicked: {
                if (root.openIndex === -2) {
                    root.openIndex = -1
                } else {
                    var p = overflowBtn.mapToItem(null, 0, overflowBtn.height)
                    root.openOverflow(p.x, p.y)
                }
            }
        }
    }

        Item {
            id: _menuWrap
            visible: root.vertical && GlobalMenuService.menus.length > 0
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            Layout.alignment: Qt.AlignCenter

            CFVI {
                anchors.centerIn: parent
                icon: "notch/list.svg"
                size: 16
                color: overflowIconMa.containsMouse ? "#AAAAAA" : "#FFFFFF"
            }

            MouseArea {
                id: overflowIconMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.openIndex === -2) {
                        root.openIndex = -1
                    } else {
                        var p = _menuWrap.mapToItem(null, _menuWrap.width / 2, _menuWrap.height / 2)
                        root.openOverflow(p.x, p.y)
                    }
                }
            }
        }

    PopupMenu {
        id: popup
        opened: root.openIndex >= 0
        onCloseRequested: root.openIndex = -1
    }

    PopupMenu {
        id: overflowPopup
        opened: root.openIndex === -2
        onCloseRequested: root.openIndex = -1
    }
}
