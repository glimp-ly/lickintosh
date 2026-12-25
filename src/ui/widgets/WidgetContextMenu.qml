import QtQuick
import QtQuick.Layouts
import qs.components
import qs.components.glass
import qs.services

Item {
    id: root

    property var entries: []
    property var subEntries: []
    property real subY: 0
    readonly property int rowHeight: 28
    readonly property int tagRowHeight: 34
    readonly property int separatorHeight: 9
    signal chosen(string action)

    anchors.fill: parent
    visible: false
    z: 1000

    function heightOf(list) {
        var h = 12
        for (var i = 0; i < list.length; i++) {
            if (list[i].separator) h += root.separatorHeight
            else if (list[i].tags) h += root.tagRowHeight
            else h += root.rowHeight
        }
        return h
    }

    function openAt(px, py, list) {
        root.subEntries = []
        root.entries = list
        panel.x = Math.max(8, Math.min(px, root.width - panel.width - 8))
        panel.y = Math.max(8, Math.min(py, root.height - root.heightOf(list) - 8))
        root.visible = true
    }

    function close() {
        root.visible = false
        root.subEntries = []
    }

    component MenuPanel: Item {
        id: menuPanel

        property var items: []
        signal picked(string action)
        signal rowHovered(var item, real rowY)

        width: 242
        height: root.heightOf(menuPanel.items)

        BoxGlass {
            anchors.fill: parent
            radius: 13
            color: Qt.rgba(0.11, 0.11, 0.13, 0.84)
            rimStrength: 1.4
            light: "#24ffffff"
        }

        Rectangle {
            anchors.fill: parent
            radius: 13
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)
        }

        Column {
            x: 6
            y: 6
            width: parent.width - 12

            Repeater {
                model: menuPanel.items

                delegate: Item {
                    id: row
                    required property var modelData

                    readonly property bool isSeparator: row.modelData.separator === true
                    readonly property bool isTags: row.modelData.tags === true
                    readonly property bool isDisabled: row.modelData.disabled === true
                    readonly property bool hasChildren: row.modelData.children !== undefined
                    readonly property bool hasIcon: row.modelData.icon !== undefined && row.modelData.icon !== ""

                    width: parent.width
                    height: row.isSeparator ? root.separatorHeight : (row.isTags ? root.tagRowHeight : root.rowHeight)

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.12)
                        visible: row.isSeparator
                    }

                    Row {
                        visible: row.isTags
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        spacing: 11

                        Repeater {
                            model: row.isTags ? (row.modelData.colors || []) : []

                            delegate: Item {
                                required property string modelData
                                readonly property bool isActive: row.modelData.activeTag === modelData
                                width: 18
                                height: 18

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: dotMa.containsMouse ? 17 : 15
                                    height: width
                                    radius: width / 2
                                    color: modelData
                                    border.width: isActive ? 2 : 1
                                    border.color: isActive ? "#ffffff" : Qt.rgba(1, 1, 1, 0.25)

                                    Behavior on width { NumberAnimation { duration: 100 } }
                                }

                                MouseArea {
                                    id: dotMa
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: menuPanel.picked("tag:" + modelData)
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 7
                        color: Theme.accent
                        visible: !row.isSeparator && !row.isTags && !row.isDisabled && area.containsMouse
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !row.isSeparator && !row.isTags && row.modelData.checked === true && !row.hasIcon
                        text: "\u2713"
                        color: "#ffffff"
                        font.pixelSize: 12
                        font.family: "SF Pro Text"
                        renderType: Text.NativeRendering
                    }

                    CFVI {
                        anchors.left: parent.left
                        anchors.leftMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !row.isSeparator && !row.isTags && row.hasIcon
                        size: 14
                        icon: row.hasIcon ? row.modelData.icon : ""
                        color: row.isDisabled ? Qt.rgba(1, 1, 1, 0.35)
                             : (row.modelData.danger === true && !area.containsMouse ? "#ff6961" : "#e6ffffff")
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: (row.hasIcon || row.modelData.checkable === true) ? 31 : 10
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !row.isSeparator && !row.isTags
                        text: row.modelData.label !== undefined ? row.modelData.label : ""
                        elide: Text.ElideRight
                        color: row.isDisabled ? Qt.rgba(1, 1, 1, 0.35) : (row.modelData.danger === true && !area.containsMouse ? "#ff6961" : "#ffffff")
                        font.pixelSize: 13
                        font.family: "SF Pro Text"
                        renderType: Text.NativeRendering
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !row.isSeparator && !row.isTags && row.hasIcon && row.modelData.checked === true
                        text: "\u2713"
                        color: "#ffffff"
                        font.pixelSize: 12
                        font.family: "SF Pro Text"
                        renderType: Text.NativeRendering
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.hasChildren
                        text: "\u203a"
                        color: "#ccffffff"
                        font.pixelSize: 16
                        font.family: "SF Pro Text"
                        renderType: Text.NativeRendering
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !row.isSeparator && !row.isTags
                        cursorShape: !row.isSeparator && !row.isTags && !row.isDisabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onEntered: menuPanel.rowHovered(row.modelData, row.y)
                        onClicked: {
                            if (row.isDisabled || row.hasChildren) return
                            menuPanel.picked(row.modelData.action)
                        }
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: root.close()
    }

    MenuPanel {
        id: panel
        items: root.entries
        onPicked: function(action) {
            root.close()
            root.chosen(action)
        }
        onRowHovered: function(item, rowY) {
            root.subEntries = item.children !== undefined ? item.children : []
            root.subY = panel.y + 6 + rowY
        }
    }

    MenuPanel {
        id: subPanel
        visible: root.subEntries.length > 0
        items: root.subEntries
        x: panel.x + panel.width + subPanel.width + 14 > root.width ? panel.x - subPanel.width - 6 : panel.x + panel.width + 6
        y: Math.max(8, Math.min(root.subY, root.height - subPanel.height - 8))
        onPicked: function(action) {
            root.close()
            root.chosen(action)
        }
    }
}
