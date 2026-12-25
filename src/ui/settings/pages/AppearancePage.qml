pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import QtQuick.Layouts
import qs.components
import qs.services
import qs.ui.settings.widgets

ContentPage {
    id: root

    property string glassTarget: "*"

    readonly property var accents: [
        { name: I18n.tr("Bleu"),     hex: "#0088ff" },
        { name: I18n.tr("Violet"),   hex: "#cb30e0" },
        { name: I18n.tr("Rose"),     hex: "#ff2d55" },
        { name: I18n.tr("Rouge"),    hex: "#ff383c" },
        { name: I18n.tr("Orange"),   hex: "#ff8d28" },
        { name: I18n.tr("Jaune"),    hex: "#ffcc00" },
        { name: I18n.tr("Vert"),     hex: "#34c759" },
        { name: I18n.tr("Graphite"), hex: "#8e8e93" }
    ]

    component StyleTile: Item {
        id: tile

        required property string label
        required property bool selected
        property string palette: "glass"
        property color windowTint: tile.pal.window
        property color sidebarTint: tile.pal.panel
        signal picked()

        readonly property var pal: Theme.palettes[tile.palette]

        implicitWidth: 132
        implicitHeight: 84 + 8 + _label.implicitHeight

        Rectangle {
            id: _preview
            width: 132
            height: 84
            radius: 10
            clip: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#3a6fd8" }
                GradientStop { position: 0.55; color: "#8a5bd0" }
                GradientStop { position: 1.0; color: "#e0728a" }
            }

            Rectangle {
                x: 10
                y: 10
                width: 84
                height: 52
                radius: 6
                color: tile.windowTint
                border.width: 1
                border.color: tile.pal.panelRim
                clip: true

                Rectangle {
                    width: 22
                    height: parent.height
                    color: tile.sidebarTint
                }

                Rectangle { x: 28; y: 8;  width: 40; height: 4; radius: 2; color: tile.pal.textSecondary }
                Rectangle { x: 28; y: 18; width: 52; height: 3; radius: 1.5; color: tile.pal.textTertiary }
                Rectangle { x: 28; y: 25; width: 46; height: 3; radius: 1.5; color: tile.pal.textTertiary }
                Rectangle { x: 28; y: 36; width: 20; height: 7; radius: 3.5; color: tile.pal.accent }
            }

            Rectangle {
                width: 38
                height: 5
                radius: 2.5
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                color: "#66ffffff"
            }
        }

        Rectangle {
            anchors.fill: _preview
            anchors.margins: -4
            radius: 14
            color: "transparent"
            border.width: 3
            border.color: Theme.accent
            visible: tile.selected
        }

        CFText {
            id: _label
            anchors.top: _preview.bottom
            anchors.topMargin: 8
            anchors.horizontalCenter: _preview.horizontalCenter
            text: I18n.tr(tile.label)
            font.pixelSize: 12
            font.weight: tile.selected ? Font.DemiBold : Font.Normal
            gray: !tile.selected
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.picked()
        }
    }

    component ParamSlider: ConfigSlider {
        id: ps

        property real source: 0
        signal committed(real v)

        Binding {
            target: ps
            property: "value"
            value: ps.source
        }

        onMoved: function(v) { ps.committed(v) }
    }

    component ParamSwitch: ConfigSwitch {
        id: pw

        property bool source: false
        signal committed(bool v)

        Binding {
            target: pw
            property: "checked"
            value: pw.source
        }

        onToggled: function(v) { pw.committed(v) }
    }

    component BlurParam: Loader {
        id: param

        required property var spec

        Layout.fillWidth: true
        sourceComponent: param.spec.type === "bool" ? _boolComp : _numComp

        Component {
            id: _numComp

            ParamSlider {
                text: I18n.tr(param.spec.label)
                from: param.spec.min
                to: param.spec.max
                decimals: param.spec.type === "int" ? 0 : (param.spec.max <= 2 ? 3 : 1)
                source: Number(Theme.blurValue(param.spec.key))
                onCommitted: function(v) {
                    Theme.setBlurParam(param.spec.key, param.spec.type === "int" ? Math.round(v) : v)
                }
            }
        }

        Component {
            id: _boolComp

            ParamSwitch {
                text: I18n.tr(param.spec.label)
                source: Theme.blurValue(param.spec.key) === true
                onCommitted: function(v) { Theme.setBlurParam(param.spec.key, v) }
            }
        }
    }

    function applyWindowBars() {
        const bars = ShellConfig.options.windowBars
        Quickshell.execDetached(["sh", "-c",
            "mkdir -p \"$HOME/.config/lickintosh\" && printf 'enabled=%s\\nright=%s\\n' \"$1\" \"$2\" > \"$HOME/.config/lickintosh/bars.conf\" && hyprctl reload",
            "sh", bars.enabled ? "1" : "0", bars.buttonsRight ? "1" : "0"])
    }

    ContentSection {
        title: I18n.tr("Barres de titre")

        ConfigSwitch {
            text: I18n.tr("Afficher les barres de titre")
            description: I18n.tr("Les applications retrouvent leurs propres boutons quand c'est désactivé, après leur redémarrage.")
            checked: ShellConfig.options.windowBars.enabled
            onToggled: function(v) {
                ShellConfig.options.windowBars.enabled = v
                root.applyWindowBars()
            }
        }

        ConfigSwitch {
            text: I18n.tr("Boutons à droite")
            description: I18n.tr("Désactivé : à gauche, comme sur macOS.")
            enabled: ShellConfig.options.windowBars.enabled
            checked: ShellConfig.options.windowBars.buttonsRight
            onToggled: function(v) {
                ShellConfig.options.windowBars.buttonsRight = v
                root.applyWindowBars()
            }
        }
    }

    function applyCapture() {
        const glass = ShellConfig.options.glass
        Quickshell.execDetached(["sh", "-c",
            "mkdir -p \"$HOME/.config/lickintosh\" && printf 'scale=%s\\nmax_fps=%s\\n' \"$1\" \"$2\" > \"$HOME/.config/lickintosh/capture.conf\" && hyprctl reload",
            "sh", String(glass.captureScale), String(glass.captureMaxFps)])
    }

    ContentSection {
        title: I18n.tr("Capture du verre")

        ConfigSlider {
            text: I18n.tr("Réduction de la capture (1/n)")
            from: 1
            to: 8
            value: ShellConfig.options.glass.captureScale
            onMoved: function(v) {
                if (Math.round(v) === ShellConfig.options.glass.captureScale) return
                ShellConfig.options.glass.captureScale = Math.round(v)
                captureApply.restart()
            }
        }

        ConfigSlider {
            text: I18n.tr("Images par seconde maximum (0 : sans limite)")
            from: 0
            to: 120
            value: ShellConfig.options.glass.captureMaxFps
            onMoved: function(v) {
                if (Math.round(v) === ShellConfig.options.glass.captureMaxFps) return
                ShellConfig.options.glass.captureMaxFps = Math.round(v)
                captureApply.restart()
            }
        }

        ConfigSwitch {
            text: I18n.tr("Flou sans traînées")
            description: I18n.tr("Évite les traînées sur les détails nets, avec un flou moins précis.")
            checked: ShellConfig.options.glass.denseBlur
            onToggled: function(v) {
                ShellConfig.options.glass.denseBlur = v
            }
        }
    }

    Timer {
        id: captureApply
        interval: 500
        onTriggered: root.applyCapture()
    }

    ContentSection {
        title: I18n.tr("Style de l'interface")

        Flow {
            Layout.fillWidth: true
            spacing: 20

            StyleTile {
                label: I18n.tr("Liquid Glass")
                selected: Theme.mode === "glass"
                palette: "glass"
                windowTint: "#40ffffff"
                sidebarTint: "#30ffffff"
                onPicked: Theme.setMode("glass")
            }

            StyleTile {
                label: I18n.tr("Clair")
                selected: Theme.mode === "light"
                palette: "light"
                windowTint: "#99ffffff"
                sidebarTint: "#66ffffff"
                onPicked: Theme.setMode("light")
            }

            StyleTile {
                label: I18n.tr("Sombre")
                selected: Theme.mode === "dark"
                palette: "dark"
                windowTint: "#99000000"
                sidebarTint: "#66000000"
                onPicked: Theme.setMode("dark")
            }
        }
    }

    ContentSection {
        title: I18n.tr("Personnalisation du style")

        ParamSlider {
            text: I18n.tr("Intensité de la teinte du verre")
            from: 0
            to: 0.9
            decimals: 2
            source: Theme.isLight ? ShellConfig.options.appearance.glassTintLight : ShellConfig.options.appearance.glassTintDark
            onCommitted: function(v) {
                if (Theme.isLight)
                    ShellConfig.options.appearance.glassTintLight = v
                else
                    ShellConfig.options.appearance.glassTintDark = v
            }
        }

        ConfigSwitch {
            text: I18n.tr("Assombrir le verre sur fond clair")
            description: I18n.tr("Teinte plus sombrement le verre quand ce qui se trouve derrière lui (fond, vidéo, fenêtre) est trop lumineux")
            checked: ShellConfig.options.appearance.glassAutoDarken
            onToggled: function(v) { ShellConfig.options.appearance.glassAutoDarken = v }
        }

        ParamSlider {
            visible: ShellConfig.options.appearance.glassAutoDarken
            text: I18n.tr("Seuil de luminosité")
            from: 0.3
            to: 0.95
            decimals: 2
            source: ShellConfig.options.appearance.glassDarkenThreshold
            onCommitted: function(v) { ShellConfig.options.appearance.glassDarkenThreshold = v }
        }

        ParamSlider {
            visible: ShellConfig.options.appearance.glassAutoDarken
            text: I18n.tr("Force de l'assombrissement")
            from: 0
            to: 0.8
            decimals: 2
            source: ShellConfig.options.appearance.glassDarkenStrength
            onCommitted: function(v) { ShellConfig.options.appearance.glassDarkenStrength = v }
        }

        Column {
            Layout.fillWidth: true
            spacing: 10

            CFText {
                text: I18n.tr("Couleur d'accentuation")
                font.pixelSize: 14
            }

            Flow {
                width: parent.width
                spacing: 10

                Rectangle {
                    width: Math.max(54, _defaultLabel.implicitWidth + 20)
                    height: 26
                    radius: 13
                    color: Theme.fillControl
                    border.width: ShellConfig.options.appearance.accentOverride === "" ? 2 : 0
                    border.color: Theme.accent

                    CFText {
                        id: _defaultLabel
                        anchors.centerIn: parent
                        text: I18n.tr("Défaut")
                        font.pixelSize: 12
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Theme.setAccent("")
                    }
                }

                Repeater {
                    model: root.accents

                    Rectangle {
                        id: swatch

                        required property var modelData

                        width: 26
                        height: 26
                        radius: 13
                        color: swatch.modelData.hex
                        border.width: ShellConfig.options.appearance.accentOverride === swatch.modelData.hex ? 3 : 0
                        border.color: Theme.textPrimary

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Theme.setAccent(swatch.modelData.hex)
                        }
                    }
                }
            }
        }
    }

    ContentSection {
        title: I18n.tr("Liquid Glass par élément")

        CFText {
            Layout.fillWidth: true
            text: I18n.tr("Chaque réglage s'applique à l'élément choisi. « Tous » sert de base : un élément sans réglage propre en hérite.")
            font.pixelSize: 12
            gray: true
            wrapMode: Text.WordWrap
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: Theme.glassElements

                Rectangle {
                    id: chip

                    required property var modelData

                    width: _chipText.implicitWidth + 24
                    height: 28
                    radius: 14
                    color: root.glassTarget === chip.modelData.id ? Theme.accent : Theme.fillControl

                    CFText {
                        id: _chipText
                        anchors.centerIn: parent
                        text: I18n.tr(chip.modelData.name)
                        font.pixelSize: 12
                        color: root.glassTarget === chip.modelData.id ? Theme.onAccent : Theme.textPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.glassTarget = chip.modelData.id
                    }
                }
            }
        }

        Repeater {
            model: Theme.elementSpecs

            ParamSlider {
                id: gs

                required property var modelData

                Layout.fillWidth: true
                text: I18n.tr(gs.modelData.label)
                from: gs.modelData.min
                to: gs.modelData.max
                decimals: gs.modelData.max <= 2 ? 2 : 1
                source: Theme.glassValue(root.glassTarget, gs.modelData.key)
                onCommitted: function(v) { Theme.setGlassParam(root.glassTarget, gs.modelData.key, v) }
            }
        }

        Rectangle {
            Layout.preferredWidth: Math.max(190, _resetElementLabel.implicitWidth + 24)
            Layout.preferredHeight: 32
            radius: 16
            color: Theme.accent

            CFText {
                id: _resetElementLabel
                anchors.centerIn: parent
                text: I18n.tr("Réinitialiser cet élément")
                font.pixelSize: 13
                color: Theme.onAccent
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Theme.resetGlassElement(root.glassTarget)
            }
        }
    }

    ContentSection {
        visible: Theme.mode === "glass"
        title: I18n.tr("Poséidon")

        CFText {
            Layout.fillWidth: true
            text: I18n.tr("Un verre qui se comporte comme de l'eau. Désactivé avec un thème de flou Hyprland.")
            font.pixelSize: 12
            gray: true
            wrapMode: Text.WordWrap
        }

        Flow {
            Layout.fillWidth: true
            spacing: 20

            Repeater {
                model: [
                    { id: "", label: "Verre standard", tint: "#40ffffff" },
                    { id: "calme", label: "Calme", tint: "#40ffffff" },
                    { id: "pluie", label: "Pluie", tint: "#40ffffff" },
                    { id: "cascade", label: "Cascade", tint: "#40ffffff" },
                    { id: "tourbillon", label: "Tourbillon", tint: "#40ffffff" },
                    { id: "lagon", label: "Lagon", tint: "#40ffffff" }
                ]

                delegate: StyleTile {
                    required property var modelData

                    label: I18n.tr(modelData.label)
                    selected: Theme.waterStyle === modelData.id
                    palette: "glass"
                    windowTint: modelData.tint
                    sidebarTint: modelData.tint
                    onPicked: {
                        if (modelData.id !== "" && Theme.compositorBlur)
                            Theme.setBlurPreset("")
                        ShellConfig.options.glass.waterStyle = modelData.id
                    }
                }
            }
        }
    }

    ContentSection {
        title: I18n.tr("Thème de flou Hyprland")

        CFText {
            Layout.fillWidth: true
            text: I18n.tr("Applique le flou choisi à toutes les fenêtres et aux couches Quickshell, quel que soit le style de l'interface.")
            font.pixelSize: 12
            gray: true
            wrapMode: Text.WordWrap
        }

        Flow {
            Layout.fillWidth: true
            spacing: 20

            StyleTile {
                label: I18n.tr("Aucun")
                selected: !Theme.compositorBlur
                palette: "glass"
                windowTint: "#40ffffff"
                sidebarTint: "#30ffffff"
                onPicked: Theme.setBlurPreset("")
            }

            Repeater {
                model: Theme.blurPresets

                StyleTile {
                    id: presetTile

                    required property var modelData

                    label: I18n.tr(presetTile.modelData.name)
                    selected: Theme.blurPreset === presetTile.modelData.id
                    palette: "glass"
                    windowTint: "#a0101010"
                    sidebarTint: "#50101010"
                    onPicked: Theme.setBlurPreset(presetTile.modelData.id)
                }
            }
        }

        CFText {
            Layout.fillWidth: true
            visible: Theme.compositorBlur && Theme.blurPresetData !== null
            text: Theme.blurPresetData ? I18n.tr(Theme.blurPresetData.description) : ""
            font.pixelSize: 12
            gray: true
            wrapMode: Text.WordWrap
        }

        CFText {
            Layout.fillWidth: true
            visible: Theme.compositorBlur && ShellConfig.options.appearance.blurStatus.length > 0
            text: ShellConfig.options.appearance.blurStatus === "ok" ? I18n.tr("Hyprland a accepté le préréglage et les règles de couches.") : I18n.tr("Hyprland a répondu : %1").replace("%1", ShellConfig.options.appearance.blurStatus)
            font.pixelSize: 12
            color: ShellConfig.options.appearance.blurStatus === "ok" ? Theme.textSecondary : "#ff453a"
            wrapMode: Text.WordWrap
        }
    }

    ContentSection {
        title: I18n.tr("Fenêtres et couches")

        ParamSwitch {
            text: I18n.tr("Appliquer le flou aux fenêtres")
            description: I18n.tr("Rend les fenêtres translucides avec le flou choisi. Désactivé : seules les couches Quickshell reçoivent le flou.")
            source: ShellConfig.options.appearance.blurWindows
            onCommitted: function(v) { ShellConfig.options.appearance.blurWindows = v }
        }

        ParamSlider {
            visible: ShellConfig.options.appearance.blurWindows
            text: I18n.tr("Opacité des fenêtres actives")
            from: 0.3
            to: 1.0
            decimals: 2
            source: Theme.blurWindowOpacity
            onCommitted: function(v) { ShellConfig.options.appearance.blurWindowOpacity = v }
        }

        ParamSlider {
            visible: ShellConfig.options.appearance.blurWindows
            text: I18n.tr("Opacité des fenêtres inactives")
            from: 0.3
            to: 1.0
            decimals: 2
            source: Theme.blurWindowOpacityInactive
            onCommitted: function(v) { ShellConfig.options.appearance.blurWindowOpacityInactive = v }
        }

        ParamSwitch {
            text: I18n.tr("Appliquer le flou aux couches Quickshell")
            description: I18n.tr("Barre, dock, panneaux, Spotlight, notifications et OSD.")
            source: ShellConfig.options.appearance.blurLayers
            onCommitted: function(v) { ShellConfig.options.appearance.blurLayers = v }
        }

        ParamSwitch {
            text: I18n.tr("Flou des menus des couches")
            source: ShellConfig.options.appearance.blurLayerPopups
            onCommitted: function(v) { ShellConfig.options.appearance.blurLayerPopups = v }
        }

        ParamSlider {
            text: I18n.tr("Seuil de transparence des couches")
            from: 0
            to: 1
            decimals: 2
            source: ShellConfig.options.appearance.layerIgnoreAlpha
            onCommitted: function(v) { ShellConfig.options.appearance.layerIgnoreAlpha = v }
        }

        ParamSlider {
            text: I18n.tr("Opacité des surfaces du shell")
            from: 0
            to: 1
            decimals: 2
            source: ShellConfig.options.appearance.blurSurfaceAlpha
            onCommitted: function(v) { ShellConfig.options.appearance.blurSurfaceAlpha = v }
        }
    }

    ContentSection {
        title: I18n.tr("Réglages du flou")

        Repeater {
            model: Theme.blurGeneral

            BlurParam {
                required property var modelData
                spec: modelData
            }
        }
    }

    ContentSection {
        title: Theme.blurPresetData ? I18n.tr("Réglages %1").replace("%1", I18n.tr(Theme.blurPresetData.name)) : ""
        visible: Theme.variantSpecList.length > 0

        Repeater {
            model: Theme.variantSpecList

            BlurParam {
                required property var modelData
                spec: modelData
            }
        }
    }

    Rectangle {
        Layout.preferredWidth: Math.max(150, _resetBlurLabel.implicitWidth + 24)
        Layout.preferredHeight: 32
        radius: 16
        color: Theme.accent

        CFText {
            id: _resetBlurLabel
            anchors.centerIn: parent
            text: I18n.tr("Réinitialiser le flou")
            font.pixelSize: 13
            color: Theme.onAccent
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Theme.resetBlurParams()
        }
    }
}
