import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.ui.settings.widgets
import qs.ui.installer.widgets

ContentPage {
    id: root

    Component.onCompleted: { InstallerState.readBranch(); InstallerState.readDevInfo() }

    ContentSection {
        title: I18n.tr("Source à installer")
        IRow {
            icon: "settings/launchpad.svg"; title: I18n.tr("Clone actuel")
            subtitle: InstallerState.repoDir
                + (InstallerState.currentBranch !== "" ? "  ·  " + InstallerState.currentBranch : "")
                + (InstallerState.devCommit !== "" ? " @ " + InstallerState.devCommit : "")
                + (InstallerState.devDirty > 0 ? "  ·  " + I18n.tr("%1 fichier(s) modifié(s)").replace("%1", InstallerState.devDirty) : "")
        }
        IRow {
            icon: "settings/update.svg"; title: I18n.tr("Type de source")
            subtitle: InstallerState.devMode === "branch" ? I18n.tr("Une branche du dépôt distant, quel que soit son nom.")
                : InstallerState.devMode === "pr" ? I18n.tr("Une pull request, par son numéro.")
                : I18n.tr("Le clone tel qu'il est, avec tes modifications locales, sans toucher à Git.")
            IButton { main: InstallerState.devMode === "branch"; text: I18n.tr("Branche"); enabled: !InstallerState.busy; onClicked: { InstallerState.devMode = "branch"; InstallerState.devValue = "" } }
            IButton { main: InstallerState.devMode === "pr"; text: I18n.tr("Pull request"); enabled: !InstallerState.busy; onClicked: { InstallerState.devMode = "pr"; InstallerState.devValue = "" } }
            IButton { main: InstallerState.devMode === "local"; text: I18n.tr("Local"); enabled: !InstallerState.busy; onClicked: { InstallerState.devMode = "local"; InstallerState.devValue = "" } }
        }
        IRow {
            visible: InstallerState.devMode !== "local"
            icon: "settings/general.svg"
            title: InstallerState.devMode === "pr" ? I18n.tr("Numéro de la pull request") : I18n.tr("Nom de la branche")
            subtitle: InstallerState.devValue !== "" && !InstallerState.devValid ? I18n.tr("Valeur invalide") : ""
            Rectangle {
                width: 220
                height: 30
                radius: 7
                color: "#18ffffff"
                border.color: _devInput.activeFocus ? "#3478f6" : "#14ffffff"
                border.width: 1

                TextInput {
                    id: _devInput
                    anchors.fill: parent
                    anchors.margins: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    clip: true
                    text: InstallerState.devValue
                    onTextEdited: InstallerState.devValue = text
                }
            }
        }
        IRow {
            icon: "settings/update.svg"; title: I18n.tr("Installer cette source")
            subtitle: I18n.tr("Récupère le dépôt complet de la branche ou de la pull request, installe son shell à côté de la version de base (dossier lickintosh-dev) puis le lance. Ton clone, ta version de base et ta configuration Hyprland ne sont pas modifiés.")
            IButton {
                main: true
                text: InstallerState.busy && InstallerState.runKind === "dev" ? I18n.tr("Installation…") : I18n.tr("Installer")
                enabled: !InstallerState.busy && InstallerState.devValid
                onClicked: InstallerState.devInstall()
            }
        }
    }

    BarProgress { running: InstallerState.busy && InstallerState.runKind.indexOf("dev") === 0 }
    CFText { visible: InstallerState.notice !== "" && InstallerState.runKind.indexOf("dev") === 0; text: InstallerState.notice; font.pixelSize: 12; gray: true }
    LogView { visible: InstallerState.runKind.indexOf("dev") === 0; viewHeight: 240 }

    ContentSection {
        title: I18n.tr("Outils de développement")
        IRow { icon: "settings/launchpad.svg"; title: I18n.tr("Lancer la version de test"); subtitle: I18n.tr("Arrête le shell en cours et lance la version de test déjà installée"); IButton { text: I18n.tr("Lancer"); enabled: !InstallerState.busy; onClicked: InstallerState.devStart() } }
        IRow { icon: "settings/lockscreen.svg"; title: I18n.tr("Revenir à la version de base"); subtitle: I18n.tr("Arrête la version de test et relance le shell installé normalement"); IButton { main: true; text: I18n.tr("Revenir"); enabled: !InstallerState.busy; onClicked: InstallerState.devStable() } }
        IRow { icon: "settings/update.svg"; title: I18n.tr("Redémarrer le shell"); subtitle: I18n.tr("Arrête le shell puis le relance"); IButton { text: I18n.tr("Redémarrer"); onClicked: InstallerState.restartShell() } }
        IRow { icon: "settings/launchpad.svg"; title: I18n.tr("Compiler le plugin de cette source"); subtitle: I18n.tr("Pour une source qui modifie le plugin Hyprland. Le plugin de base est recompilé au retour à la version de base."); IButton { text: I18n.tr("Compiler"); enabled: !InstallerState.busy; onClicked: InstallerState.devPlugin() } }
        IRow { icon: "settings/accessibility.svg"; title: I18n.tr("Journal de la version de test"); subtitle: InstallerState.stateDir + "/shell-dev.log"; IButton { text: I18n.tr("Ouvrir"); onClicked: InstallerState.openDevLog() } }
        IRow { icon: "settings/accessibility.svg"; title: I18n.tr("Journal du shell"); subtitle: InstallerState.stateDir + "/shell.log"; IButton { text: I18n.tr("Ouvrir"); onClicked: InstallerState.openShellLog() } }
        IRow { icon: "settings/general.svg"; title: I18n.tr("Dossier du clone"); subtitle: InstallerState.repoDir; IButton { text: I18n.tr("Ouvrir"); onClicked: InstallerState.openPath(InstallerState.repoDir) } }
    }
}
