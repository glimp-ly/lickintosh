import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import qs.components
import qs.services
import qs.ui.settings.widgets

ContentPage {
    id: root

    function statusLabel(id) {
        switch (id) {
        case "tray":          return I18n.tr("Icônes système (tray)")
        case "btdevices":     return I18n.tr("Appareils Bluetooth")
        case "volume":        return I18n.tr("Volume")
        case "microphone":    return I18n.tr("Microphone")
        case "battery":       return I18n.tr("Batterie")
        case "bluetooth":     return I18n.tr("Bluetooth")
        case "wifi":          return I18n.tr("Wi-Fi")
        case "spotlight":     return I18n.tr("Spotlight")
        case "controlcenter": return I18n.tr("Control Center")
        case "ai":            return I18n.tr("IA")
        case "clock":         return I18n.tr("Horloge")
        case "display":       return I18n.tr("Luminosité")
        case "keyboard":      return I18n.tr("Clavier visuel")
        case "focus":         return I18n.tr("Focus")
        case "mirror":        return I18n.tr("Recopie d'écran")
        case "record":        return I18n.tr("Enregistrement d'écran")
        default:
            if (id.indexOf("qc:") === 0 && QuickControls.table[id.slice(3)])
                return I18n.tr(QuickControls.table[id.slice(3)].title)
            return id
        }
    }

    ContentSection {
        title: I18n.tr("Notch")

        ConfigSwitch {
            text: I18n.tr("Afficher la notch")
            checked: ShellConfig.options.topbar.notchVisible
            onToggled: function(v) { ShellConfig.options.topbar.notchVisible = v }
        }

        CFText {
            Layout.fillWidth: true
            visible: ShellConfig.options.topbar.notchVisible
            text: I18n.tr("Position du notch")
            font.pixelSize: 13
            color: Theme.textPrimary
        }

        Flow {
            Layout.fillWidth: true
            visible: ShellConfig.options.topbar.notchVisible
            spacing: 8

            Repeater {
                model: [
                    { id: "auto",   name: I18n.tr("Automatique (suit la barre)") },
                    { id: "top",    name: I18n.tr("Haut") },
                    { id: "bottom", name: I18n.tr("Bas") },
                    { id: "left",   name: I18n.tr("Gauche") },
                    { id: "right",  name: I18n.tr("Droite") }
                ]

                Rectangle {
                    required property var modelData
                    readonly property bool active: (ShellConfig.options.topbar.notchPosition || "auto") === modelData.id
                    width: _nPosTxt.implicitWidth + 24
                    height: 28
                    radius: 14
                    color: active ? "#0a84ff" : Theme.fillRow

                    CFText {
                        id: _nPosTxt
                        anchors.centerIn: parent
                        text: parent.modelData.name
                        font.pixelSize: 13
                        color: parent.active ? "#ffffff" : Theme.textPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellConfig.options.topbar.notchPosition = parent.modelData.id
                    }
                }
            }
        }
    }

    ContentSection {
        title: I18n.tr("Position de la barre")

        Flow {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { id: "top",    name: I18n.tr("Haut") },
                    { id: "bottom", name: I18n.tr("Bas") },
                    { id: "left",   name: I18n.tr("Gauche") },
                    { id: "right",  name: I18n.tr("Droite") }
                ]

                Rectangle {
                    required property var modelData
                    readonly property bool active: (ShellConfig.options.topbar.position || "top") === modelData.id
                    width: _tbPosTxt.implicitWidth + 24
                    height: 28
                    radius: 14
                    color: active ? "#0a84ff" : Theme.fillRow

                    CFText {
                        id: _tbPosTxt
                        anchors.centerIn: parent
                        text: parent.modelData.name
                        font.pixelSize: 13
                        color: parent.active ? "#ffffff" : Theme.textPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellConfig.options.topbar.position = parent.modelData.id
                    }
                }
            }
        }
    }

    ContentSection {
        title: I18n.tr("Fond de la barre")

        Flow {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    { id: "none",  name: I18n.tr("Aucun") },
                    { id: "solid", name: I18n.tr("Translucide uni") },
                    { id: "glass", name: "Liquid Glass" }
                ]

                Rectangle {
                    required property var modelData
                    readonly property bool active: ShellConfig.options.topbar.background === modelData.id

                    width: _bgText.implicitWidth + 24
                    height: 28
                    radius: 14
                    color: active ? "#0a84ff" : Theme.fillRow

                    CFText {
                        id: _bgText
                        anchors.centerIn: parent
                        text: parent.modelData.name
                        font.pixelSize: 13
                        color: parent.active ? "#ffffff" : Theme.textPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ShellConfig.options.topbar.background = parent.modelData.id
                            if (parent.modelData.id === "none") ShellConfig.options.topbar.floating = false
                        }
                    }
                }
            }
        }
    }

    ContentSection {
        title: I18n.tr("Apparence de la barre")

        ConfigSwitch {
            text: I18n.tr("Barre flottante")
            enabled: ShellConfig.options.topbar.background !== "none"
            checked: StatusLayout.effectiveFloating
            onToggled: function(v) { ShellConfig.options.topbar.floating = v && ShellConfig.options.topbar.background !== "none" }
        }

        ConfigSlider {
            text: I18n.tr("Opacité du fond")
            enabled: ShellConfig.options.topbar.background !== "none"
            from: 0
            to: 100
            decimals: 0
            valueSuffix: " %"
            value: ShellConfig.options.topbar.backgroundOpacity * 100
            onMoved: function(v) { ShellConfig.options.topbar.backgroundOpacity = v / 100 }
        }
    }

    ContentSection {
        title: I18n.tr("Horloge")

        ConfigSwitch {
            text: I18n.tr("Afficher l'horloge")
            checked: ShellConfig.options.topbar.clockVisible
            onToggled: function(v) { ShellConfig.options.topbar.clockVisible = v }
        }

        ConfigSwitch {
            text: I18n.tr("Afficher la date")
            enabled: ShellConfig.options.topbar.clockVisible
            checked: ShellConfig.options.topbar.clockTextVisible
            onToggled: function(v) { ShellConfig.options.topbar.clockTextVisible = v }
        }

        ConfigSwitch {
            text: I18n.tr("Afficher le badge de notification")
            enabled: ShellConfig.options.topbar.clockVisible
            checked: ShellConfig.options.topbar.clockBadgeVisible
            onToggled: function(v) { ShellConfig.options.topbar.clockBadgeVisible = v }
        }
    }

    ContentSection {
        title: I18n.tr("Batterie")

        ConfigSwitch {
            text: I18n.tr("Afficher la batterie")
            checked: ShellConfig.options.topbar.batteryVisible
            onToggled: function(v) { ShellConfig.options.topbar.batteryVisible = v }
        }

        ConfigSwitch {
            text: I18n.tr("Afficher le texte")
            enabled: ShellConfig.options.topbar.batteryVisible
            checked: ShellConfig.options.topbar.batteryTextVisible
            onToggled: function(v) { ShellConfig.options.topbar.batteryTextVisible = v }
        }

        ConfigSwitch {
            text: I18n.tr("Afficher l'icône")
            enabled: ShellConfig.options.topbar.batteryVisible
            checked: ShellConfig.options.topbar.batteryIconVisible
            onToggled: function(v) { ShellConfig.options.topbar.batteryIconVisible = v }
        }
    }

    ContentSection {
        title: I18n.tr("Éléments de la barre")

        CFText {
            Layout.fillWidth: true
            text: I18n.tr("Les icônes s'affichent de gauche à droite, la dernière est la plus à droite.")
            font.pixelSize: 12
            gray: true
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: StatusLayout.order

            delegate: ConfigOrderRow {
                required property string modelData
                required property int index
                text: root.statusLabel(modelData)
                checked: StatusLayout.isShown(modelData)
                canMoveUp: index > 0
                canMoveDown: index < StatusLayout.order.length - 1
                onToggled: function(v) { StatusLayout.setShown(modelData, v) }
                onMoveUp: StatusLayout.move(modelData, -1)
                onMoveDown: StatusLayout.move(modelData, 1)
            }
        }

        CFText {
            Layout.fillWidth: true
            text: I18n.tr("Réinitialiser l'ordre")
            font.pixelSize: 14
            color: "#0a84ff"

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: StatusLayout.reset()
            }
        }
    }

    ContentSection {
        title: I18n.tr("Contrôles du Control Center dans la barre")

        Repeater {
            model: QuickControls.ids

            delegate: ConfigOrderRow {
                required property string modelData
                showMove: false
                text: I18n.tr(QuickControls.table[modelData].title)
                checked: StatusLayout.hasControl(modelData)
                onToggled: function(v) { StatusLayout.setControl(modelData, v) }
            }
        }
    }

    ContentSection {
        title: I18n.tr("Icônes des applications")
        visible: SystemTray.items.values.length > 0

        Repeater {
            model: SystemTray.items.values

            delegate: ConfigOrderRow {
                required property var modelData
                showMove: false
                text: modelData.title && modelData.title.length > 0 ? modelData.title
                    : modelData.tooltipTitle && modelData.tooltipTitle.length > 0 ? modelData.tooltipTitle
                    : modelData.id
                checked: !StatusLayout.trayIsHidden(modelData.id)
                onToggled: function(v) { StatusLayout.setTrayHidden(modelData.id, !v) }
            }
        }
    }

    ContentSection {
        title: I18n.tr("Comportement")

        ConfigSwitch {
            text: I18n.tr("Masquer et afficher automatiquement la barre")
            checked: ShellConfig.options.menuBar.autoHide
            onToggled: function(v) { ShellConfig.options.menuBar.autoHide = v }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 20
    }
}
