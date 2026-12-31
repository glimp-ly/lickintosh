import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

ContentSection {
    id: root

    title: I18n.tr("Concentration")

    readonly property string mode: ShellConfig.options.focus.mode
    readonly property var rule: ShellConfig.options.focus.rules[root.mode] || ({})

    readonly property var modes: [
        { id: "dnd",      name: I18n.tr("Ne pas déranger") },
        { id: "sleep",    name: I18n.tr("Repos") },
        { id: "work",     name: I18n.tr("Travail") },
        { id: "personal", name: I18n.tr("Personnel") }
    ]

    function setRule(key, value) {
        if ((root.rule[key] || "") === value) return
        var next = Object.assign({}, ShellConfig.options.focus.rules)
        next[root.mode] = Object.assign({}, root.rule)
        next[root.mode][key] = value
        ShellConfig.options.focus.rules = next
    }

    component Field: ColumnLayout {
        id: _field
        property string label: ""
        property string key: ""
        property string hint: ""
        Layout.fillWidth: true
        spacing: 4

        CFText {
            text: _field.label
            font.pixelSize: 12
            gray: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: 8
            color: Theme.fillRow

            TextInput {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.textPrimary
                font.pixelSize: 12
                clip: true
                selectByMouse: true
                activeFocusOnPress: true
                text: root.rule[_field.key] || ""
                onEditingFinished: root.setRule(_field.key, text.trim())

                CFText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: parent.text === ""
                    text: _field.hint
                    font.pixelSize: 12
                    gray: true
                }
            }
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8

        Repeater {
            model: root.modes

            Rectangle {
                id: _chip
                required property var modelData
                readonly property bool active: root.mode === modelData.id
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
                    onClicked: ShellConfig.options.focus.mode = _chip.modelData.id
                }
            }
        }
    }

    Field {
        label: I18n.tr("Apps autorisées à notifier")
        key: "apps"
        hint: "Signal, Telegram"
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Field {
            label: I18n.tr("Activer à")
            key: "from"
            hint: "22:00"
        }

        Field {
            label: I18n.tr("Désactiver à")
            key: "to"
            hint: "07:00"
        }
    }
}
