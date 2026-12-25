import QtQuick
import QtQuick.Layouts
import QtQuick.VectorImage
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.services
import qs.ui.topbar.statusarea.systemtray
import qs.ui.topbar.statusarea.volume
import qs.ui.topbar.statusarea.microphone
import qs.ui.topbar.statusarea.battery
import qs.ui.topbar.statusarea.bluetooth
import qs.ui.topbar.statusarea.wifi
import qs.ui.topbar.statusarea.clock
import qs.ui.topbar.statusarea.notifcenter

GridLayout {
    id: root
    property bool vertical: false
    columns: root.vertical ? 1 : 99
    columnSpacing: root.vertical ? 0 : 15
    rowSpacing: root.vertical ? 12 : 0
    signal toggleCC()
    signal toggleSpotlight()
    signal toggleAI()
    signal toggleNotifCenter()
    signal toggleWifi(int xPos)
    signal toggleBluetooth(int xPos)
    signal toggleBattery(int xPos)
    signal toggleVolume(int xPos)
    signal toggleDisplay(int xPos)
    signal toggleMirror(int xPos)

    property var hostWindow: null
    property int notifUnreadCount: 0
    property real barWidth: 0
    property real otherWidth: 0

    function enabledFor(id) {
        var t = ShellConfig.options.topbar
        switch (id) {
        case "tray":          return t.showSystemTray
        case "microphone":    return t.showMicrophone
        case "bluetooth":     return t.showBluetooth
        case "wifi":          return t.showWifi
        case "spotlight":     return t.showSpotlight
        case "controlcenter": return t.showControlCenter
        case "ai":            return t.showAI
        case "clock":         return t.clockVisible
        case "battery":       return t.batteryVisible
        default:              return true
        }
    }

    function componentFor(id) {
        switch (id) {
        case "tray":          return trayComp
        case "btdevices":     return btDevicesComp
        case "display":       return displayComp
        case "volume":        return volumeComp
        case "microphone":    return microphoneComp
        case "battery":       return batteryComp
        case "bluetooth":     return bluetoothComp
        case "wifi":          return wifiComp
        case "spotlight":     return spotlightComp
        case "controlcenter": return controlCenterComp
        case "ai":            return aiComp
        case "clock":         return clockComp
        case "keyboard":      return keyboardComp
        case "focus":         return focusComp
        case "record":        return recordComp
        case "mirror":        return mirrorComp
        default:              return id.indexOf("qc:") === 0 ? controlComp : null
        }
    }

    function anchorOf(item) {
        if (root.vertical) return Math.round(item.mapToItem(null, item.width / 2, item.height / 2).y)
        return Math.round(item.mapToItem(null, item.width, 0).x)
    }

    function recalcOther() {
        var w = 0
        var n = 0
        for (var i = 0; i < rep.count; i++) {
            var l = rep.itemAt(i)
            if (!l || !l.visible || l.statusId === "tray") continue
            w += l.implicitWidth
            n++
        }
        root.otherWidth = w + n * root.columnSpacing
    }

    ListModel {
        id: statusModel
    }

    function syncStatusModel() {
        var target = StatusLayout.visibleIds
        for (var r = statusModel.count - 1; r >= 0; r--) {
            var cur = statusModel.get(r).statusId
            if (target.indexOf(cur) === -1) statusModel.remove(r, 1)
        }
        for (var i = 0; i < target.length; i++) {
            var id = target[i]
            var found = -1
            for (var j = i; j < statusModel.count; j++) {
                if (statusModel.get(j).statusId === id) {
                    found = j
                    break
                }
            }
            if (found === -1) statusModel.insert(i, { statusId: id })
            else if (found !== i) statusModel.move(found, i, 1)
        }
        root.recalcOther()
    }

    Component.onCompleted: root.syncStatusModel()

    Connections {
        target: StatusLayout
        function onVisibleIdsChanged() { root.syncStatusModel() }
    }

    Repeater {
        id: rep
        model: statusModel
        onItemAdded: root.recalcOther()
        onItemRemoved: root.recalcOther()

        delegate: Loader {
            required property string statusId
            Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            sourceComponent: root.componentFor(statusId)
            visible: status === Loader.Ready && root.enabledFor(statusId) && (root.vertical ? implicitHeight > 0 : implicitWidth > 0)
            onImplicitWidthChanged: root.recalcOther()
            onVisibleChanged: root.recalcOther()
            onLoaded: {
                if (item && item.qcId !== undefined) item.qcId = statusId.slice(3)
            }
        }
    }

    Component {
        id: trayComp

        Item {
            implicitWidth:  systemTray.implicitWidth
            implicitHeight: systemTray.implicitHeight

            SystemTray {
                id: systemTray
                anchors.fill: parent
                hostWindow: root.hostWindow
                maxWidth: Math.max(60, root.barWidth / 2 - root.otherWidth - root.columnSpacing)
            }
        }
    }

    Component {
        id: btDevicesComp

        Item {
            implicitWidth:  btDevices.implicitWidth
            implicitHeight: btDevices.implicitHeight

            BTDeviceTray {
                id: btDevices
                anchors.fill: parent
            }
        }
    }

    Component {
        id: volumeComp

        Item {
            implicitWidth:  volumeIcon.implicitWidth
            implicitHeight: volumeIcon.implicitHeight

            Volume {
                id: volumeIcon
                anchors.fill: parent
                vertical: root.vertical
                onToggleVolume: (x, y) => root.toggleVolume(root.vertical ? y : x)
            }
        }
    }

    Component {
        id: microphoneComp

        Item {
            implicitWidth:  micIcon.implicitWidth
            implicitHeight: micIcon.implicitHeight

            Microphone {
                id: micIcon
                anchors.fill: parent
            }
        }
    }

    Component {
        id: batteryComp

        Item {
            implicitWidth:  ShellConfig.options.topbar.batteryVisible ? batteryIcon.implicitWidth : 0
            implicitHeight: ShellConfig.options.topbar.batteryVisible ? batteryIcon.implicitHeight : 0

            Battery {
                id: batteryIcon
                anchors.fill: parent
                vertical: root.vertical
                onToggleBattery: (x, y) => root.toggleBattery(root.vertical ? y : x)
            }
        }
    }

    Component {
        id: bluetoothComp

        Item {
            implicitWidth:  btIcon.implicitWidth
            implicitHeight: btIcon.implicitHeight

            Bluetooth {
                id: btIcon
                anchors.fill: parent

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleBluetooth(root.anchorOf(btIcon))
                }
            }
        }
    }

    Component {
        id: wifiComp

        Item {
            implicitWidth:  wifiIcon.implicitWidth
            implicitHeight: wifiIcon.implicitHeight

            Wifi {
                id: wifiIcon
                anchors.fill: parent

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleWifi(root.anchorOf(wifiIcon))
                }
            }
        }
    }

    Component {
        id: spotlightComp

        Item {
            id: spotlightBtn
            implicitWidth: 16
            implicitHeight: 16

            property bool hovered: false

            VectorImage {
                anchors.fill: parent
                source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/search.svg")
                preferredRendererType: VectorImage.CurveRenderer
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: spotlightBtn.hovered ? "#AAAAAA" : "#FFFFFF"
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: spotlightBtn.hovered = true
                onExited:  spotlightBtn.hovered = false
                onClicked: root.toggleSpotlight()
            }
        }
    }

    Component {
        id: controlCenterComp

        MouseArea {
            implicitWidth: 14
            implicitHeight: 14
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleCC()

            VectorImage {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/control-center.svg")
                preferredRendererType: VectorImage.CurveRenderer
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: parent.containsMouse ? "#AAAAAA" : "#FFFFFF"
                }
            }
        }
    }

    Component {
        id: aiComp

        Item {
            id: aiBtn
            implicitWidth: 16
            implicitHeight: 16

            property bool hovered: false

            VectorImage {
                anchors.fill: parent
                source: Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/ai.svg")
                preferredRendererType: VectorImage.CurveRenderer
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: aiBtn.hovered = true
                onExited:  aiBtn.hovered = false
                onClicked: root.toggleAI()
            }
        }
    }

    Component {
        id: clockComp

        Item {
            id: _clockWrap
            readonly property bool showBadge: root.notifUnreadCount > 0 && ShellConfig.options.topbar.clockBadgeVisible
            readonly property real badgeW: Math.max(16, _badgeTxt.implicitWidth + 8)
            implicitWidth:  root.vertical ? 36 : (_clock.implicitWidth + (_clockWrap.showBadge ? _clockWrap.badgeW + 4 : 0))
            implicitHeight: root.vertical ? (_vClockCol.implicitHeight + (_clockWrap.showBadge ? 18 : 0)) : _clock.implicitHeight

            Clock {
                id: _clock
                visible: !root.vertical
            }

            Column {
                id: _vClockCol
                visible: root.vertical
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0

                property string hh: Qt.formatDateTime(new Date(), "HH")
                property string mm: Qt.formatDateTime(new Date(), "mm")

                Timer {
                    interval: 15000
                    repeat: true
                    running: root.vertical
                    onTriggered: {
                        var now = new Date()
                        _vClockCol.hh = Qt.formatDateTime(now, "HH")
                        _vClockCol.mm = Qt.formatDateTime(now, "mm")
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: _vClockCol.hh
                    color: "#FFFFFF"
                    font.family: "SF Pro Text"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: _vClockCol.mm
                    color: "#CCFFFFFF"
                    font.family: "SF Pro Text"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }
            }

            Rectangle {
                id: _badge
                anchors.left:             root.vertical ? undefined : _clock.right
                anchors.leftMargin:       4
                anchors.verticalCenter:   root.vertical ? undefined : _clock.verticalCenter
                anchors.top:              root.vertical ? _vClockCol.bottom : undefined
                anchors.topMargin:        root.vertical ? 2 : 0
                anchors.horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
                width:   Math.max(16, _badgeTxt.implicitWidth + 8)
                height:  16
                radius:  8
                color:   "#FF453A"
                visible: _clockWrap.showBadge

                Text {
                    id: _badgeTxt
                    anchors.centerIn: parent
                    text:           root.notifUnreadCount > 99 ? "99+" : root.notifUnreadCount.toString()
                    font.pixelSize: 10
                    font.weight:    Font.Bold
                    font.family:    "SF Pro Text"
                    color:          "#fff"
                    renderType:     Text.NativeRendering
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape:  Qt.PointingHandCursor
                onClicked:    root.toggleNotifCenter()
                onEntered:    _clock.color = Qt.rgba(1, 1, 1, 0.70)
                onExited:     _clock.color = "#FFFFFF"
            }
        }
    }

    Component {
        id: displayComp

        Item {
            id: _dispItem
            implicitWidth: 16
            implicitHeight: 16

            StatusGlyph {
                anchors.centerIn: parent
                icon: "notch/sun.svg"
                size: 15
                color: _dispMouse.containsMouse ? "#AAAAAA" : "#FFFFFF"
            }

            MouseArea {
                id: _dispMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleDisplay(root.anchorOf(_dispItem))
            }
        }
    }

    Component {
        id: keyboardComp

        Item {
            implicitWidth: 16
            implicitHeight: 16

            StatusGlyph {
                anchors.centerIn: parent
                icon: "devices/keyboard.svg"
                size: 15
                color: OskState.opened ? "#0a84ff" : "#FFFFFF"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: OskState.toggle()
            }
        }
    }

    Component {
        id: focusComp

        Item {
            implicitWidth: 15
            implicitHeight: 15

            StatusGlyph {
                anchors.centerIn: parent
                icon: "notch/moon.svg"
                size: 14
                color: NotifService.dndEnabled ? "#0a84ff" : "#FFFFFF"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: NotifService.dndEnabled = !NotifService.dndEnabled
            }
        }
    }

    Component {
        id: mirrorComp

        Item {
            id: _mir
            property bool active: false
            implicitWidth: 15
            implicitHeight: 15

            StatusGlyph {
                anchors.centerIn: parent
                icon: "notch/monitor.svg"
                size: 14
                color: _mir.active ? "#0a84ff" : "#FFFFFF"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleMirror(root.anchorOf(_mir))
            }

            Process {
                id: _mirProbe
                command: ["sh", "-c", "command -v hyprctl >/dev/null 2>&1 && hyprctl monitors -j 2>/dev/null | grep -F mirrorOf | grep -vq none"]
                onExited: (code) => _mir.active = (code === 0)
            }

            Timer {
                interval: 8000
                repeat: true
                running: true
                triggeredOnStart: true
                onTriggered: if (!_mirProbe.running) _mirProbe.running = true
            }
        }
    }

    Component {
        id: recordComp

        Item {
            implicitWidth: 16
            implicitHeight: 16

            StatusGlyph {
                anchors.centerIn: parent
                icon: ScreenshotState.recording ? "notch/stop-circle.svg" : "notch/video.svg"
                size: 15
                color: ScreenshotState.recording ? "#FF453A" : "#FFFFFF"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (ScreenshotState.recording) ScreenshotState.stopRecording()
                    else {
                        ScreenshotState.kind = "video"
                        ScreenshotState.open("region")
                    }
                }
            }
        }
    }

    Component {
        id: controlComp

        Item {
            id: _qc
            property string qcId: ""
            readonly property bool usable: _qc.qcId !== "" && QuickControls.available(_qc.qcId)
            implicitWidth: _qc.usable ? 16 : 0
            implicitHeight: 16

            StatusGlyph {
                anchors.centerIn: parent
                visible: _qc.usable
                icon: QuickControls.iconOf(_qc.qcId)
                size: 15
                color: QuickControls.isOn(_qc.qcId) ? "#0a84ff" : "#FFFFFF"
            }

            MouseArea {
                anchors.fill: parent
                enabled: _qc.usable
                cursorShape: Qt.PointingHandCursor
                onClicked: QuickControls.activate(_qc.qcId)
            }
        }
    }
}
