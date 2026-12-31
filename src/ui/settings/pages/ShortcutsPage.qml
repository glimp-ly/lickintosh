import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.ui.settings.widgets

ContentPage {
    id: root

    property string errorText: ""

    ContentSection {
        title: I18n.tr("Nouveau raccourci")

        CFText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pixelSize: 12
            gray: true
            text: I18n.tr("Ajoutez un raccourci personnalisé accessible depuis Spotlight et, en option, déclenché par une combinaison de touches (ex. SUPER + ALT + T).")
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 8
                color: "#18ffffff"
                border.width: 1
                border.color: _nameIn.activeFocus ? Theme.accent : "#18ffffff"

                TextInput {
                    id: _nameIn
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    selectByMouse: true
                }

                CFText {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    visible: _nameIn.text === ""
                    text: I18n.tr("Nom (ex. Ouvrir mes notes)")
                    font.pixelSize: 13
                    gray: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 8
                color: "#18ffffff"
                border.width: 1
                border.color: _cmdIn.activeFocus ? Theme.accent : "#18ffffff"

                TextInput {
                    id: _cmdIn
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    selectByMouse: true
                }

                CFText {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    visible: _cmdIn.text === ""
                    text: I18n.tr("Commande shell (ex. kitty -e nvim)")
                    font.pixelSize: 13
                    gray: true
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 8
                    color: "#18ffffff"
                    border.width: 1
                    border.color: _keysIn.activeFocus ? Theme.accent : "#18ffffff"

                    TextInput {
                        id: _keysIn
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        selectByMouse: true
                    }

                    CFText {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        visible: _keysIn.text === ""
                        text: I18n.tr("Raccourci clavier optionnel (ex. SUPER + ALT + T)")
                        font.pixelSize: 13
                        gray: true
                    }
                }

                Rectangle {
                    Layout.preferredWidth: _addTxt.implicitWidth + 28
                    Layout.preferredHeight: 34
                    radius: 8
                    color: Theme.accent

                    CFText {
                        id: _addTxt
                        anchors.centerIn: parent
                        text: I18n.tr("Ajouter")
                        color: "#ffffff"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.errorText = ""
                            if (_nameIn.text.trim() === "" || _cmdIn.text.trim() === "") {
                                root.errorText = I18n.tr("Veuillez renseigner un nom et une commande.")
                                return
                            }
                            if (!ShortcutsState.validKeys(_keysIn.text)) {
                                root.errorText = I18n.tr("Format de raccourci invalide (ex. SUPER + ALT + T).")
                                return
                            }
                            if (ShortcutsState.add(_nameIn.text, _cmdIn.text, _keysIn.text)) {
                                _nameIn.text = ""
                                _cmdIn.text = ""
                                _keysIn.text = ""
                            }
                        }
                    }
                }
            }

            CFText {
                Layout.fillWidth: true
                visible: root.errorText !== ""
                text: root.errorText
                color: "#ff453a"
                font.pixelSize: 12
            }
        }
    }

    ContentSection {
        title: I18n.tr("Raccourcis personnalisés")

        CFText {
            Layout.fillWidth: true
            visible: ShortcutsState.items.length === 0
            text: I18n.tr("Aucun raccourci personnalisé pour le moment.")
            font.pixelSize: 13
            gray: true
        }

        Repeater {
            model: ShortcutsState.items

            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 54
                radius: 10
                color: "#12ffffff"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            spacing: 8

                            CFText {
                                text: modelData.name
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                visible: !!(modelData.keys && modelData.keys !== "")
                                implicitWidth: _kTxt.implicitWidth + 12
                                implicitHeight: 20
                                radius: 6
                                color: "#22ffffff"

                                CFText {
                                    id: _kTxt
                                    anchors.centerIn: parent
                                    text: modelData.keys || ""
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        CFText {
                            Layout.fillWidth: true
                            text: modelData.command
                            font.pixelSize: 11
                            gray: true
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 8
                        color: _runMa.containsMouse ? "#2cffffff" : "#18ffffff"

                        Text {
                            anchors.centerIn: parent
                            text: "\u25B6"
                            font.pixelSize: 11
                            color: Theme.textPrimary
                        }

                        MouseArea {
                            id: _runMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShortcutsState.run(modelData.id)
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 8
                        color: _delMa.containsMouse ? "#40ff453a" : "#18ffffff"

                        Text {
                            anchors.centerIn: parent
                            text: "\u2715"
                            font.pixelSize: 12
                            color: _delMa.containsMouse ? "#ff453a" : Theme.textPrimary
                        }

                        MouseArea {
                            id: _delMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShortcutsState.remove(modelData.id)
                        }
                    }
                }
            }
        }
    }

    AutomationSection {}
}
