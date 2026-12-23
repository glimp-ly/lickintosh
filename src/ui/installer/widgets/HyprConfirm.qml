import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

Rectangle {
    id: root

    property string kind: ""
    property int step: 0
    property bool keep: false

    function answerHypr(keepMine) {
        keep = keepMine
        step = 1
    }

    function answerExtras(bars) {
        InstallerState.optHyprbars = bars
        step = 0
        InstallerState.confirmRun(keep)
    }
    onVisibleChanged: if (!visible) step = 0

    Layout.fillWidth: true
    visible: InstallerState.pendingRun === root.kind
    implicitHeight: _col.implicitHeight + 24
    radius: 10
    color: "#14ffffff"
    border.color: "#1Affffff"
    border.width: 1

    ColumnLayout {
        id: _col
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        CFText {
            text: root.step === 0 ? I18n.tr("Remplacer ta configuration Hyprland ?") : I18n.tr("Ajouter l'extra hyprbars ?")
            font.pixelSize: 13
            font.weight: Font.DemiBold
            Layout.fillWidth: true
        }

        CFText {
            text: root.step === 0 ? I18n.tr("Les raccourcis clavier de ~/.config/hypr seront remplacés par ceux de Lickintosh. Une sauvegarde est faite avant.") : I18n.tr("Barres de titre avec les boutons fermer, réduire et agrandir façon macOS.")
            font.pixelSize: 12
            gray: true
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: 8
            IButton { main: true; visible: root.step === 0; text: I18n.tr("Remplacer"); onClicked: root.answerHypr(false) }
            IButton { visible: root.step === 0; text: I18n.tr("Conserver la mienne"); onClicked: root.answerHypr(true) }
            IButton { main: true; visible: root.step === 1; text: I18n.tr("Ajouter hyprbars"); onClicked: root.answerExtras(true) }
            IButton { visible: root.step === 1; text: I18n.tr("Sans extra"); onClicked: root.answerExtras(false) }
            IButton { text: I18n.tr("Annuler"); onClicked: InstallerState.cancelRun() }
        }
    }
}
