import QtQuick
import QtQuick.VectorImage
import QtQuick.Effects
import Quickshell
import qs.services

Item {
    id: root

    property string icon: ""
    property color color: "#FFFFFF"
    property int size: 14

    implicitWidth: root.size
    implicitHeight: root.size

    VectorImage {
        anchors.centerIn: parent
        width: root.size
        height: root.size
        source: root.icon === "" ? "" : Qt.resolvedUrl(Quickshell.shellDir + "/assets/icons/" + root.icon)
        preferredRendererType: VectorImage.CurveRenderer
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1
            colorizationColor: root.color
        }
    }
}
