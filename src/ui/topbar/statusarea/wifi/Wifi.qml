import QtQuick
import QtQuick.VectorImage
import Quickshell
import qs.services

Item {
    id: root

    property int iconSize: 16
    property string color: "#fff"

    readonly property int networkStrength: NetworkManager.wifiEnabled && NetworkManager.active
        ? NetworkManager.active.strength
        : 0

    property string networkIcon: {
        if (NetworkManager.ethernetConnected) return "network-wired-symbolic.svg";
        if (!NetworkManager.wifiEnabled || networkStrength === 0) return "wifi-off-clear.svg";
        if (networkStrength > 90) return "nm-signal-100-symbolic.svg";
        if (networkStrength > 66) return "nm-signal-66-symbolic.svg";
        if (networkStrength > 33) return "nm-signal-33-symbolic.svg";
        return "nm-signal-0-symbolic.svg";
    }

    implicitWidth: iconSize
    implicitHeight: iconSize

    VectorImage {
        source: Quickshell.shellDir + "/assets/icons/wifi/" + networkIcon
        width: root.iconSize
        height: root.iconSize
        anchors.centerIn: parent
        preferredRendererType: VectorImage.CurveRenderer
    }
}
