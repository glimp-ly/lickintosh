import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

Item {
    id: root

    property string text: ""
    property bool checked: true
    property bool canMoveUp: true
    property bool canMoveDown: true
    property bool showMove: true
    signal toggled(bool value)
    signal moveUp()
    signal moveDown()

    Layout.fillWidth: true
    implicitHeight: Math.max(_label.implicitHeight, 28)

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        CFText {
            id: _label
            Layout.fillWidth: true
            text: root.text
            font.pixelSize: 14
            color: Theme.textPrimary
            elide: Text.ElideRight
        }

        Item {
            visible: root.showMove
            implicitWidth: 24
            implicitHeight: 24
            opacity: root.canMoveUp ? 1 : 0.3

            CFVI {
                anchors.centerIn: parent
                icon: "chevron-left.svg"
                size: 14
                rotation: 90
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.canMoveUp
                cursorShape: Qt.PointingHandCursor
                onClicked: root.moveUp()
            }
        }

        Item {
            visible: root.showMove
            implicitWidth: 24
            implicitHeight: 24
            opacity: root.canMoveDown ? 1 : 0.3

            CFVI {
                anchors.centerIn: parent
                icon: "chevron-left.svg"
                size: 14
                rotation: -90
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.canMoveDown
                cursorShape: Qt.PointingHandCursor
                onClicked: root.moveDown()
            }
        }

        CFSwitch {
            checked: root.checked
            onCheckedChanged: {
                if (checked !== root.checked) {
                    root.checked = checked
                    root.toggled(checked)
                }
            }
        }
    }
}
