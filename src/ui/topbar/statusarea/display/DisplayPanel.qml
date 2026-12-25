import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.components
import qs.services

Item {
    id: root
    signal closeRequested()
    property bool needsKeyboard: false
    implicitHeight: content.implicitHeight + 24

    property real brightness: 0.65
    property bool hasBacklight: false
    property bool dragging: false

    readonly property var primaryMonitor: MonitorState.monitors.length > 0 ? MonitorState.monitors[0] : null
    readonly property string monitorTitle: {
        var m = root.primaryMonitor
        if (!m) return I18n.tr("Écran intégré")
        if (m.model && m.model.length > 0) return m.model
        return m.name || I18n.tr("Écran intégré")
    }
    readonly property string monitorSubtitle: {
        var m = root.primaryMonitor
        if (!m) return ""
        var parts = []
        if (m.name) parts.push(m.name)
        if (m.width && m.height) parts.push(m.width + "×" + m.height)
        return parts.join(" · ")
    }

    Process {
        id: _brtRead
        command: ["brightnessctl", "-e2", "-m"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.split(",")
                if (p.length >= 4 && p[3].indexOf("%") !== -1) {
                    var v = parseFloat(p[3])
                    if (isFinite(v)) {
                        root.hasBacklight = true
                        if (!root.dragging) root.brightness = Math.max(0.01, Math.min(1, v / 100))
                    }
                }
            }
        }
    }

    Process {
        id: _brtSet
    }

    function applyBrightness(v) {
        var clamped = Math.max(0.01, Math.min(1, v))
        root.brightness = clamped
        _brtSet.command = ["brightnessctl", "-e2", "set", Math.round(clamped * 100) + "%"]
        _brtSet.running = true
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 12
        spacing: 14

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            CFText {
                text: root.monitorTitle
                font.pixelSize: 15
                font.weight: Font.Bold
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            CFText {
                visible: root.monitorSubtitle !== ""
                text: root.monitorSubtitle
                font.pixelSize: 12
                gray: true
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            opacity: root.hasBacklight ? 1 : 0.45

            CFVI {
                size: 15
                icon: "notch/sun.svg"
                color: "#a0ffffff"
                Layout.alignment: Qt.AlignVCenter
            }

            CFSlider {
                id: brtSlider
                Layout.fillWidth: true
                enabled: root.hasBacklight
                from: 0.01
                to: 1
                stepSize: 0.01
                value: root.brightness
                onPressedChanged: root.dragging = pressed
                onMoved: root.applyBrightness(value)
            }

            CFVI {
                size: 18
                icon: "notch/sun.svg"
                color: "#ffffff"
                Layout.alignment: Qt.AlignVCenter
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 0

            ColumnLayout {
                Layout.preferredWidth: 86
                Layout.alignment: Qt.AlignTop
                spacing: 6

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 48
                    height: 48
                    radius: 24
                    color: !Theme.isLight ? "#ffffff" : "#26ffffff"

                    CFVI {
                        anchors.centerIn: parent
                        size: 22
                        icon: "notch/moon.svg"
                        color: !Theme.isLight ? "#1c1c1e" : "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Theme.setMode(Theme.isLight ? "glass" : "light")
                    }
                }

                CFText {
                    Layout.alignment: Qt.AlignHCenter
                    text: I18n.tr("Mode sombre")
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                CFText {
                    Layout.alignment: Qt.AlignHCenter
                    text: !Theme.isLight ? I18n.tr("Activé") : I18n.tr("Désactivé")
                    font.pixelSize: 11
                    gray: true
                }
            }

            Item { Layout.fillWidth: true }

            ColumnLayout {
                Layout.preferredWidth: 86
                Layout.alignment: Qt.AlignTop
                spacing: 6
                opacity: NightShift.available ? 1 : 0.45

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 48
                    height: 48
                    radius: 24
                    color: NightShift.enabled ? "#ffffff" : "#26ffffff"

                    CFVI {
                        anchors.centerIn: parent
                        size: 22
                        icon: "notch/sunset.svg"
                        color: NightShift.enabled ? "#ff9f0a" : "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: NightShift.available
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NightShift.toggle()
                    }
                }

                CFText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Night Shift"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                CFText {
                    Layout.alignment: Qt.AlignHCenter
                    text: NightShift.enabled ? I18n.tr("Activé") : I18n.tr("Désactivé")
                    font.pixelSize: 11
                    gray: true
                }
            }

            Item { Layout.fillWidth: true }

            ColumnLayout {
                Layout.preferredWidth: 86
                Layout.alignment: Qt.AlignTop
                spacing: 6

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 48
                    height: 48
                    radius: 24
                    color: Theme.isGlass ? "#ffffff" : "#26ffffff"

                    CFVI {
                        anchors.centerIn: parent
                        size: 22
                        icon: "settings/appearance.svg"
                        color: Theme.isGlass ? Theme.accent : "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var order = ["glass", "dark", "light"]
                            var idx = order.indexOf(Theme.mode)
                            Theme.setMode(order[(idx + 1) % order.length])
                        }
                    }
                }

                CFText {
                    Layout.alignment: Qt.AlignHCenter
                    text: I18n.tr("Thème")
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                CFText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Theme.isGlass ? "Liquid Glass" : (Theme.isLight ? I18n.tr("Clair") : I18n.tr("Sombre"))
                    font.pixelSize: 11
                    gray: true
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: "#20ffffff"
        }

        MouseArea {
            Layout.fillWidth: true
            height: 24
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                SettingsLauncher.open("MonitorsPage")
                root.closeRequested()
            }

            CFText {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Réglages d'affichage…")
                font.pixelSize: 13
            }
        }
    }
}
