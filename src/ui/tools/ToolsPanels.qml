pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.components.glass
import qs.services
import qs.ui.topbar.statusarea.notifcenter

Loader {
    id: root

    active: ActionState.panel !== ""

    sourceComponent: PanelWindow {
        id: win

        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell:tools"

        GlassBackdrop { element: "menus" }

        MouseArea {
            anchors.fill: parent
            onClicked: ActionState.panel = ""
        }

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: ActionState.panel === "journal" ? Math.min(520, parent.width - 40) : 380
            height: body.implicitHeight + 32
            radius: 18
            color: "transparent"
            focus: true
            Keys.onEscapePressed: ActionState.panel = ""
            Keys.onPressed: event => {
                var view = content.item ? content.item : null
                if (!view || view.count === undefined) return
                if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) view.cursor = (view.cursor + 1) % view.count
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) view.cursor = (view.cursor + view.count - 1) % view.count
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) view.activate()
                else return
                event.accepted = true
            }

            opacity: 0
            scale: 0.96
            Component.onCompleted: { opacity = 1; scale = 1 }
            Behavior on opacity { NumberAnimation { duration: ShellMotion.effects(1) } }
            Behavior on scale { NumberAnimation { duration: ShellMotion.spatial(1); easing.type: Easing.OutCubic } }

            BoxGlass {
                anchors.fill: parent
                radius: 18
                color: Theme.popup(Qt.rgba(0.08, 0.08, 0.08, 0.75))
                rimStrength: 1.7
                light: "#20ffffff"
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: body
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 8

                CFText {
                    text: ActionState.panel === "journal" ? I18n.tr("Journal")
                        : ActionState.panel === "overlay" ? I18n.tr("Jeu")
                        : ActionState.kind === "writing" ? I18n.tr("Outils d'écriture")
                        : I18n.tr("Contexte d'écran")
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Loader {
                    id: content
                    Layout.fillWidth: true
                    sourceComponent: ActionState.panel === "journal" ? journal
                                   : ActionState.panel === "overlay" ? overlay
                                   : ActionState.panel === "message" ? message : chooser
                }
            }
        }

        component Row_: Rectangle {
            id: row
            property string label: ""
            property bool on: false
            signal picked()
            Layout.fillWidth: true
            implicitHeight: 34
            radius: 9
            property bool current: false
            color: on ? Theme.accent : current || hover.containsMouse ? Theme.fillRow : "transparent"
            border.width: current ? 1 : 0
            border.color: Theme.accent

            CFText {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 10
                text: row.label
                font.pixelSize: 13
                color: row.on ? "#ffffff" : Theme.textPrimary
            }

            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.picked()
            }
        }

        Component {
            id: message

            CFText {
                text: ActionState.subject
                wrapMode: Text.Wrap
                font.pixelSize: 13
            }
        }

        Component {
            id: chooser

            ColumnLayout {
                id: list
                spacing: 4
                property int cursor: 0
                readonly property int count: actions.count
                function activate() { actions.itemAt(list.cursor).picked() }

                CFText {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 6
                    text: ActionState.subject
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.pixelSize: 11
                    gray: true
                }

                Repeater {
                    id: actions
                    model: ActionState.kind === "writing" ? [
                        { label: I18n.tr("Corriger"), ask: "Fix spelling and grammar. Keep the original language. Reply with the corrected text only." },
                        { label: I18n.tr("Reformuler"), ask: "Rewrite this text so it is clearer. Keep the original language. Reply with the text only." },
                        { label: I18n.tr("Ton professionnel"), ask: "Rewrite this text in a professional tone. Keep the original language. Reply with the text only." },
                        { label: I18n.tr("Ton amical"), ask: "Rewrite this text in a friendly tone. Keep the original language. Reply with the text only." },
                        { label: I18n.tr("Résumer"), ask: "Summarize this text in its own language." }
                    ] : [
                        { label: I18n.tr("Expliquer"), ask: "Explain what this screen content is about, in the language of the user interface: " + I18n.tr("français") + "." },
                        { label: I18n.tr("Résumer"), ask: "Summarize this screen content in this language: " + I18n.tr("français") + "." },
                        { label: I18n.tr("Traduire"), ask: "Translate this screen content into this language: " + I18n.tr("français") + "." },
                        { label: I18n.tr("Rechercher sur le web"), search: true },
                        { label: I18n.tr("Copier le texte"), copy: true }
                    ]

                    Row_ {
                        required property var modelData
                        required property int index
                        current: list.cursor === index
                        label: modelData.label
                        onPicked: {
                            if (modelData.search) ActionState.search(ActionState.subject)
                            else if (modelData.copy) ActionState.copy(ActionState.subject)
                            else ActionState.ask(modelData.ask, ActionState.subject)
                        }
                    }
                }
            }
        }

        Component {
            id: journal

            ColumnLayout {
                id: page
                spacing: 8
                readonly property string day: Qt.formatDate(new Date(), "yyyy-MM-dd")
                readonly property string path: Quickshell.env("HOME") + "/Documents/Journal/" + day + ".md"
                property bool loaded: false

                function save() {
                    if (!page.loaded) return
                    file.setText(editor.text)
                }

                Component.onDestruction: page.save()

                Process {
                    id: prepare
                    running: true
                    command: ["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && touch \"$1\"", "sh", page.path]
                    onExited: file.path = page.path
                }

                FileView {
                    id: file
                    blockWrites: true
                    onLoaded: {
                        editor.text = text()
                        editor.cursorPosition = editor.length
                        page.loaded = true
                        Qt.callLater(function() { editor.forceActiveFocus() })
                    }
                }

                CFText {
                    text: page.day
                    font.pixelSize: 12
                    gray: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 280
                    radius: 10
                    color: Theme.fillRow

                    Flickable {
                        id: scroll
                        anchors.fill: parent
                        anchors.margins: 10
                        contentHeight: editor.implicitHeight
                        clip: true

                        TextEdit {
                            id: editor
                            width: scroll.width
                            height: Math.max(scroll.height, implicitHeight)
                            wrapMode: TextEdit.Wrap
                            color: Theme.textPrimary
                            font.pixelSize: 13
                            selectByMouse: true
                            Keys.onEscapePressed: ActionState.panel = ""
                            onTextChanged: if (page.loaded) autosave.restart()
                            onCursorRectangleChanged: {
                                if (cursorRectangle.y < scroll.contentY) scroll.contentY = cursorRectangle.y
                                else if (cursorRectangle.y + cursorRectangle.height > scroll.contentY + scroll.height)
                                    scroll.contentY = cursorRectangle.y + cursorRectangle.height - scroll.height
                            }
                        }
                    }
                }

                Timer {
                    id: autosave
                    interval: 800
                    onTriggered: page.save()
                }
            }
        }

        Component {
            id: overlay

            ColumnLayout {
                id: game
                spacing: 4
                property int cursor: 0
                readonly property int count: 3
                function activate() { [gameRow, dndRow, shotRow][game.cursor].picked() }

                CFText {
                    text: "CPU " + Math.round(ResourcesState.cpuPercent) + " %  ·  RAM " + ResourcesState.memoryUsedGb.toFixed(1) + " / " + ResourcesState.memoryTotalGb.toFixed(1) + " Go"
                    font.pixelSize: 13
                }

                Component.onCompleted: ResourcesState.live = true
                Component.onDestruction: ResourcesState.live = false

                Row_ {
                    id: gameRow
                    current: game.cursor === 0
                    label: I18n.tr("Mode jeu")
                    on: GameMode.enabled
                    onPicked: GameMode.toggle()
                }

                Row_ {
                    id: dndRow
                    current: game.cursor === 1
                    label: I18n.tr("Ne pas déranger")
                    on: NotifService.dndEnabled
                    onPicked: NotifService.dndEnabled = !NotifService.dndEnabled
                }

                Row_ {
                    id: shotRow
                    current: game.cursor === 2
                    label: I18n.tr("Capturer l'écran")
                    onPicked: {
                        ActionState.panel = ""
                        ScreenshotState.open("screen")
                    }
                }
            }
        }
    }
}
