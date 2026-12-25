import QtQuick
import QtQuick.Layouts
import QtQuick.VectorImage
import Quickshell.Services.Pipewire

GridLayout {
    id: root
    property bool vertical: false
    columns: root.vertical ? 1 : 2
    columnSpacing: root.vertical ? 0 : 6
    rowSpacing: root.vertical ? 2 : 0

    signal toggleVolume(int xPos, int yPos)

    readonly property var sink: Pipewire.defaultAudioSink

    PwObjectTracker {
        objects: [sink]
    }
    readonly property real volume: {
        const v = sink && sink.audio ? Number(sink.audio.volume) : 0
        return isFinite(v) ? Math.max(0, Math.min(1, v)) : 0
    }
    readonly property bool muted: {
        return !!(sink && sink.audio && sink.audio.muted)
    }
    function volumeIconName() {
        if (muted) return "audio-volume-0.svg"
        if (volume < 0.33) return "audio-volume-1.svg"
        if (volume < 0.66) return "audio-volume-2.svg"
        return "audio-volume-3.svg"
    }

    Item {
        id: _volBtn
        implicitWidth: 16
        implicitHeight: 16
        Layout.preferredWidth: 16
        Layout.preferredHeight: 16
        Layout.alignment: Qt.AlignCenter

        VectorImage {
            anchors.fill: parent
            source: "../../../../assets/icons/volume/" + root.volumeIconName()
            preferredRendererType: VectorImage.CurveRenderer
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                var p = _volBtn.mapToItem(null, _volBtn.width / 2, _volBtn.height / 2)
                root.toggleVolume(p.x, p.y)
            }
        }
    }

    Text {
        id: _volPct
        text: Math.round(root.volume * 100) + "%"
        color: "#FFFFFF"
        font.pixelSize: root.vertical ? 10 : 13
        renderType: Text.NativeRendering
        visible: Pipewire.ready && !root.muted && root.volume > 0
        Layout.alignment: Qt.AlignCenter

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                var p = _volPct.mapToItem(null, _volPct.width / 2, _volPct.height / 2)
                root.toggleVolume(p.x, p.y)
            }
        }
    }
}
