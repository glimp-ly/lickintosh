import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

Item {
    id: root
    signal closeRequested()
    property bool needsKeyboard: true
    property string query: ""
    implicitHeight: Math.min(440, content.implicitHeight + 24)

    readonly property var filtered: {
        var q = root.query.trim().toLowerCase()
        var src = ClipboardState.sortedItems
        if (q === "") return src
        var out = []
        for (var i = 0; i < src.length; i++) {
            var it = src[i]
            if (it.kind === "text" && String(it.text || "").toLowerCase().indexOf(q) !== -1) out.push(it)
            else if (it.kind === "image" && "image".indexOf(q) !== -1) out.push(it)
        }
        return out
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.topMargin: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true

            CFText {
                text: I18n.tr("Presse-papiers")
                font.pixelSize: 15
                font.weight: Font.Bold
                Layout.fillWidth: true
            }

            Rectangle {
                visible: ClipboardState.sortedItems.length > 0
                implicitWidth: _clrTxt.implicitWidth + 14
                implicitHeight: 22
                radius: 11
                color: _clrMa.containsMouse ? "#30ff453a" : "#18ff453a"

                CFText {
                    id: _clrTxt
                    anchors.centerIn: parent
                    text: I18n.tr("Tout effacer")
                    font.pixelSize: 11
                    color: "#ff6961"
                }

                MouseArea {
                    id: _clrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ClipboardState.clearAll()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 30
            radius: 8
            color: "#18ffffff"
            border.width: 1
            border.color: searchInput.activeFocus ? "#60ffffff" : "#20ffffff"

            TextInput {
                id: searchInput
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: "#ffffff"
                font.pixelSize: 12
                font.family: "SF Pro Text"
                clip: true
                onTextChanged: root.query = text

                Text {
                    visible: searchInput.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Rechercher…")
                    color: "#70ffffff"
                    font.pixelSize: 12
                    font.family: "SF Pro Text"
                }
            }
        }

        CFText {
            visible: !ClipboardState.nativeAvailable
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: I18n.tr("Module presse-papiers natif non compilé : relance setup.fish.")
            font.pixelSize: 12
            gray: true
        }

        CFText {
            visible: ClipboardState.nativeAvailable && root.filtered.length === 0
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: I18n.tr("Historique vide")
            font.pixelSize: 13
            gray: true
        }

        Flickable {
            visible: root.filtered.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(310, listCol.implicitHeight)
            clip: true
            contentWidth: width
            contentHeight: listCol.implicitHeight

            ColumnLayout {
                id: listCol
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.filtered

                    delegate: Rectangle {
                        id: entryCard
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: modelData.kind === "image" ? 86 : Math.max(42, entryTxt.implicitHeight + 16)
                        radius: 10
                        color: entryMa.containsMouse ? "#20ffffff" : "#12ffffff"
                        border.width: modelData.pinned ? 1 : 0
                        border.color: "#550a84ff"

                        MouseArea {
                            id: entryMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ClipboardState.selectItem(entryCard.modelData.id)
                                root.closeRequested()
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            Image {
                                visible: entryCard.modelData.kind === "image"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                source: visible && entryCard.modelData.imagePath ? "file://" + entryCard.modelData.imagePath : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: false
                            }

                            CFText {
                                id: entryTxt
                                visible: entryCard.modelData.kind !== "image"
                                Layout.fillWidth: true
                                text: entryCard.modelData.preview || ""
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }

                            ColumnLayout {
                                spacing: 4
                                Layout.alignment: Qt.AlignTop

                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 6
                                    color: entryCard.modelData.pinned ? "#300a84ff" : (_pinMa.containsMouse ? "#24ffffff" : "transparent")

                                    CFVI {
                                        anchors.centerIn: parent
                                        size: 12
                                        icon: "notch/star.svg"
                                        color: entryCard.modelData.pinned ? "#0a84ff" : "#99ffffff"
                                    }

                                    MouseArea {
                                        id: _pinMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(e) {
                                            e.accepted = true
                                            ClipboardState.togglePin(entryCard.modelData.id)
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 6
                                    color: _delMa.containsMouse ? "#30ff453a" : "transparent"

                                    CFVI {
                                        anchors.centerIn: parent
                                        size: 12
                                        icon: "notch/x.svg"
                                        color: _delMa.containsMouse ? "#ff6961" : "#99ffffff"
                                    }

                                    MouseArea {
                                        id: _delMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(e) {
                                            e.accepted = true
                                            ClipboardState.removeItem(entryCard.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
