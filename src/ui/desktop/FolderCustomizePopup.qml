import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.components
import qs.components.glass
import qs.services

Item {
    id: root

    property var target: null
    signal closeRequested()

    readonly property string folderName: root.target ? root.target.name : ""
    readonly property var currentStyle: root.folderName !== "" ? (DesktopFiles.folderStyles[root.folderName] || ({ tag: "", emblem: "" })) : ({ tag: "", emblem: "" })
    readonly property string activeTag: root.currentStyle.tag || ""
    readonly property string activeEmblem: root.currentStyle.emblem || ""
    property bool customColorOpen: false
    property string emojiQuery: ""

    readonly property var extraColors: ["#ff2d55", "#ff6b35", "#34c759", "#00c7be", "#32ade6", "#5856d6", "#af52de", "#a2845e"]
    readonly property var emblems: [""].concat(Emojis.search(root.emojiQuery, 120).map(function(e) { return e[0] }))

    anchors.fill: parent
    visible: root.target !== null
    z: 950

    onTargetChanged: {
        if (root.target !== null) {
            root.emojiQuery = ""
            _emojiSearch.text = ""
        }
    }

    MouseArea {
        anchors.fill: parent
        onPressed: root.closeRequested()
    }

    Item {
        id: card
        readonly property point pos: DesktopFiles.popupPos(root.target, width, height, root.width, root.height)
        x: pos.x
        y: pos.y
        width: 316
        height: Math.min(460, root.height - 80)

        BoxGlass {
            anchors.fill: parent
            radius: 18
            color: Qt.rgba(0.11, 0.11, 0.14, 0.86)
            rimStrength: 1.5
            light: "#26ffffff"
        }

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)
        }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 96
                height: 86

                Image {
                    anchors.fill: parent
                    source: IconResolver.forFolder()
                    sourceSize: Qt.size(192, 192)
                    fillMode: Image.PreserveAspectFit
                    layer.enabled: root.activeTag !== ""
                    layer.effect: MultiEffect {
                        colorization: 0.72
                        colorizationColor: root.activeTag !== "" ? root.activeTag : "#ffffff"
                    }
                }

                Image {
                    visible: root.activeEmblem !== "" && status === Image.Ready
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 5
                    width: 40
                    height: 40
                    source: root.activeEmblem !== "" ? Emojis.cdnUrl(root.activeEmblem) : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                }
            }

            CFText {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: parent.width - 16
                text: (root.target && root.target.label) || DesktopFiles.labelFor(root.folderName)
                font.pixelSize: 15
                font.weight: Font.DemiBold
                elide: Text.ElideMiddle
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                Rectangle {
                    width: 24
                    height: 24
                    radius: 12
                    color: _clrMa.containsMouse ? "#30ffffff" : "#18ffffff"

                    CFVI {
                        anchors.centerIn: parent
                        size: 13
                        icon: "notch/slash.svg"
                        color: "#ccffffff"
                    }

                    MouseArea {
                        id: _clrMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DesktopFiles.setFolderStyle(root.folderName, "", root.activeEmblem)
                    }
                }

                Rectangle {
                    width: 1
                    height: 18
                    color: "#28ffffff"
                }

                Repeater {
                    model: DesktopFiles.tagColors

                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool picked: root.activeTag === modelData
                        width: 22
                        height: 22
                        radius: 11
                        color: modelData
                        border.width: picked ? 2 : 1
                        border.color: picked ? "#ffffff" : Qt.rgba(1, 1, 1, 0.25)

                        Text {
                            visible: parent.picked
                            anchors.centerIn: parent
                            text: "\u2713"
                            color: "#ffffff"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DesktopFiles.setFolderStyle(root.folderName, modelData, root.activeEmblem)
                        }
                    }
                }

                Rectangle {
                    width: 24
                    height: 24
                    radius: 12
                    color: root.customColorOpen ? "#40ffffff" : "#22ffffff"
                    border.width: 1
                    border.color: "#35ffffff"

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: "#ffffff"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.customColorOpen = !root.customColorOpen
                    }
                }
            }

            RowLayout {
                visible: root.customColorOpen
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                Repeater {
                    model: root.extraColors

                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool picked: root.activeTag === modelData
                        width: 20
                        height: 20
                        radius: 10
                        color: modelData
                        border.width: picked ? 2 : 1
                        border.color: picked ? "#ffffff" : Qt.rgba(1, 1, 1, 0.25)

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DesktopFiles.setFolderStyle(root.folderName, modelData, root.activeEmblem)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: "#22ffffff"
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 8
                color: "#1affffff"
                border.width: 1
                border.color: _emojiSearch.activeFocus ? Theme.accent : "#20ffffff"

                TextInput {
                    id: _emojiSearch
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: "#ffffff"
                    font.pixelSize: 12
                    font.family: "SF Pro Text"
                    selectByMouse: true
                    onTextChanged: root.emojiQuery = text
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    visible: _emojiSearch.text === ""
                    text: I18n.tr("Rechercher un emoji")
                    color: "#80ffffff"
                    font.pixelSize: 12
                    font.family: "SF Pro Text"
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: _emblemGrid.implicitHeight

                Grid {
                    id: _emblemGrid
                    width: parent.width
                    columns: 6
                    spacing: 6

                    Repeater {
                        model: root.emblems

                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool picked: root.activeEmblem === modelData
                            width: 40
                            height: 40
                            radius: 10
                            color: picked ? "#38ffffff" : (_emMa.containsMouse ? "#20ffffff" : "transparent")
                            border.width: picked ? 1 : 0
                            border.color: "#55ffffff"

                            Image {
                                id: _emIco
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                visible: modelData !== "" && status === Image.Ready
                                source: root.visible && modelData !== "" ? Emojis.cdnUrl(modelData) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: modelData === ""
                                text: "\u2205"
                                font.pixelSize: 16
                                color: "#99ffffff"
                            }

                            MouseArea {
                                id: _emMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DesktopFiles.setFolderStyle(root.folderName, root.activeTag, modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
