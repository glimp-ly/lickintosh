import QtQuick
import QtQuick.Layouts
import QtQuick.VectorImage
import Quickshell.Services.UPower
import qs.services

GridLayout {
    id: root
    property bool vertical: false
    columns: root.vertical ? 1 : 2
    columnSpacing: root.vertical ? 0 : 4
    rowSpacing: root.vertical ? 2 : 0
    visible: ShellConfig.options.topbar.batteryVisible

    signal toggleBattery(int xPos, int yPos)


    readonly property bool onBattery:     UPower.onBattery
    readonly property real batPercentage: UPower.displayDevice.isLaptopBattery ? UPower.displayDevice.percentage : 1
    readonly property bool charging:      onBattery ? (UPower.displayDevice.state === 1) : true
    readonly property string batIcon: {
        var level = (batPercentage > 0.95) ? "100" :
                    (batPercentage > 0.85) ? "090" :
                    (batPercentage > 0.75) ? "080" :
                    (batPercentage > 0.65) ? "070" :
                    (batPercentage > 0.55) ? "060" :
                    (batPercentage > 0.45) ? "050" :
                    (batPercentage > 0.35) ? "040" :
                    (batPercentage > 0.25) ? "030" :
                    (batPercentage > 0.15) ? "020" :
                    (batPercentage > 0.05) ? "010" : "000"
        return "battery-" + level + (charging ? "-charging.svg" : ".svg")
    }

    Item {
        id: _batBtn
        implicitWidth:  16
        implicitHeight: 16
        Layout.preferredWidth:  16
        Layout.preferredHeight: 16
        Layout.alignment: Qt.AlignCenter
        visible: ShellConfig.options.topbar.batteryIconVisible

        VectorImage {
            source: "../../../../assets/icons/battery/" + root.batIcon
            anchors.fill: parent
            preferredRendererType: VectorImage.CurveRenderer
        }

        MouseArea {
            anchors.fill:    parent
            anchors.margins: -4
            cursorShape:     Qt.PointingHandCursor
            onClicked: {
                var p = _batBtn.mapToItem(null, _batBtn.width / 2, _batBtn.height / 2)
                root.toggleBattery(p.x, p.y)
            }
        }
    }

    Text {
        id: _pctText
        text:           Math.round(root.batPercentage * 100) + "%"
        color:          "#FFFFFF"
        font.family:    "SF Pro Text"
        font.pixelSize: root.vertical ? 10 : 13
        renderType:     Text.NativeRendering
        Layout.alignment: Qt.AlignCenter
        visible: ShellConfig.options.topbar.batteryTextVisible

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                var p = _pctText.mapToItem(null, _pctText.width / 2, _pctText.height / 2)
                root.toggleBattery(p.x, p.y)
            }
        }
    }
}
