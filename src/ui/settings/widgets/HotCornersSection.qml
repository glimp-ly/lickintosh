import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

ContentSection {
    id: root

    title: I18n.tr("Coins actifs")

    property string corner: "topLeft"

    readonly property var corners: [
        { id: "topLeft",     name: I18n.tr("En haut à gauche") },
        { id: "topRight",    name: I18n.tr("En haut à droite") },
        { id: "bottomLeft",  name: I18n.tr("En bas à gauche") },
        { id: "bottomRight", name: I18n.tr("En bas à droite") }
    ]

    readonly property var actions: [
        { id: "none",           name: I18n.tr("Aucune") },
        { id: "missionControl", name: "Mission Control" },
        { id: "allWindows",     name: I18n.tr("Toutes les fenêtres") },
        { id: "stageManager",   name: "Stage Manager" },
        { id: "desktop",        name: I18n.tr("Afficher le bureau") },
        { id: "launchpad",      name: I18n.tr("Applications") },
        { id: "spotlight",      name: "Spotlight" },
        { id: "controlCenter",  name: I18n.tr("Centre de contrôle") },
        { id: "notifications",  name: I18n.tr("Centre de notifications") },
        { id: "screenshot",     name: I18n.tr("Capture d'écran") },
        { id: "lock",           name: I18n.tr("Verrouiller") },
        { id: "screenOff",      name: I18n.tr("Éteindre l'écran") }
    ]

    function actionName(id) {
        var a = root.actions.find(function(e) { return e.id === id })
        return a ? a.name : root.actions[0].name
    }

    CFText {
        Layout.fillWidth: true
        text: I18n.tr("Pousse la souris dans un coin de l'écran pour lancer une action. Choisis un coin, puis son action.")
        wrapMode: Text.WordWrap
        font.pixelSize: 12
        gray: true
    }

    Rectangle {
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 380
        Layout.preferredHeight: 190
        radius: 12
        color: Theme.fillRow

        Repeater {
            model: root.corners

            Rectangle {
                id: _spot
                required property var modelData
                readonly property bool selected: root.corner === modelData.id
                x: modelData.id.indexOf("Left") > 0 ? 10 : parent.width - width - 10
                y: modelData.id.indexOf("top") === 0 ? 10 : parent.height - height - 10
                width: 170
                height: 40
                radius: 10
                color: selected ? "#0a84ff" : Theme.fillRow

                CFText {
                    anchors.fill: parent
                    anchors.margins: 6
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    text: root.actionName(ShellConfig.options.hotCorners[_spot.modelData.id])
                    font.pixelSize: 12
                    color: _spot.selected ? "#ffffff" : Theme.textPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.corner = _spot.modelData.id
                }
            }
        }
    }

    CFText {
        text: root.corners.find(function(c) { return c.id === root.corner }).name
        font.pixelSize: 13
        font.weight: Font.Bold
        color: Theme.textPrimary
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8

        Repeater {
            model: root.actions

            Rectangle {
                id: _chip
                required property var modelData
                readonly property bool active: ShellConfig.options.hotCorners[root.corner] === modelData.id
                width: _chipText.implicitWidth + 24
                height: 28
                radius: 14
                color: active ? "#0a84ff" : Theme.fillRow

                CFText {
                    id: _chipText
                    anchors.centerIn: parent
                    text: _chip.modelData.name
                    font.pixelSize: 12
                    color: _chip.active ? "#ffffff" : Theme.textPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellConfig.options.hotCorners[root.corner] = _chip.modelData.id
                }
            }
        }
    }
}
