pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

ContentSection {
    id: root

    title: I18n.tr("Automatisations")

    property string trigger: "time"
    property string errorText: ""

    readonly property var items: ShellConfig.options.automations.items
    readonly property var triggers: [
        { id: "time",   name: I18n.tr("À une heure") },
        { id: "plug",   name: I18n.tr("Chargeur branché") },
        { id: "unplug", name: I18n.tr("Chargeur débranché") }
    ]

    function label(item) {
        for (var i = 0; i < root.triggers.length; i++) {
            if (root.triggers[i].id === item.trigger)
                return root.triggers[i].name + (item.trigger === "time" ? " " + item.value : "")
        }
        return item.trigger
    }

    function add() {
        var time = _time.text.trim()
        var command = _command.text.trim()
        root.errorText = ""
        if (command === "") return
        if (root.trigger === "time") {
            var m = time.match(/^(\d{1,2}):(\d{2})$/)
            if (!m || parseInt(m[1]) > 23 || parseInt(m[2]) > 59) {
                root.errorText = I18n.tr("Heure invalide (ex. 22:00).")
                return
            }
            time = ("0" + m[1]).slice(-2) + ":" + m[2]
        }
        var list = root.items.slice()
        list.push({ id: "au_" + Date.now(), trigger: root.trigger, value: root.trigger === "time" ? time : "", command: command })
        ShellConfig.options.automations.items = list
        _command.text = ""
        _time.text = ""
    }

    component Box: Rectangle {
        id: box
        property alias text: input.text
        property string hint: ""
        signal submitted()
        Layout.preferredHeight: 30
        radius: 8
        color: Theme.fillRow

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.textPrimary
            font.pixelSize: 12
            clip: true
            selectByMouse: true
            activeFocusOnPress: true
            onAccepted: box.submitted()

            CFText {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: box.hint
                font.pixelSize: 12
                gray: true
            }
        }
    }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property bool active: false
        signal picked()
        width: chipText.implicitWidth + 24
        height: 28
        radius: 14
        color: active ? "#0a84ff" : Theme.fillRow

        CFText {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            font.pixelSize: 12
            color: chip.active ? "#ffffff" : Theme.textPrimary
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.picked()
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8

        Repeater {
            model: root.triggers

            Chip {
                required property var modelData
                label: modelData.name
                active: root.trigger === modelData.id
                onPicked: root.trigger = modelData.id
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Box {
            id: _time
            visible: root.trigger === "time"
            Layout.preferredWidth: 80
            hint: "22:00"
            onSubmitted: root.add()
        }

        Box {
            id: _command
            Layout.fillWidth: true
            hint: I18n.tr("Commande shell (ex. kitty -e nvim)")
            onSubmitted: root.add()
        }

        Chip {
            label: I18n.tr("Ajouter")
            active: true
            onPicked: root.add()
        }
    }

    CFText {
        visible: root.errorText !== ""
        text: root.errorText
        color: "#ff453a"
        font.pixelSize: 12
    }

    Repeater {
        model: root.items

        RowLayout {
            id: line
            required property var modelData
            Layout.fillWidth: true
            spacing: 10

            CFText {
                text: root.label(line.modelData)
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            CFText {
                Layout.fillWidth: true
                text: line.modelData.command
                elide: Text.ElideRight
                font.pixelSize: 12
                gray: true
            }

            Chip {
                label: I18n.tr("Supprimer")
                onPicked: ShellConfig.options.automations.items = root.items.filter(function(it) { return it.id !== line.modelData.id })
            }
        }
    }
}
