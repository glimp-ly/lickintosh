import QtQuick

Loader {
    id: slot

    property string path: ""
    property size targetSize: Qt.size(0, 0)
    readonly property int imageStatus: item ? item.status : Image.Null
    property bool _readyEmitted: false
    signal ready()

    sourceComponent: path === "" ? null : (path.indexOf("itemgrabber") === 0 ? grabImage : fileImage)
    onPathChanged: _readyEmitted = false
    onSourceComponentChanged: _readyEmitted = false
    onImageStatusChanged: {
        if (imageStatus === Image.Ready && !_readyEmitted) {
            _readyEmitted = true
            ready()
        }
    }

    Component {
        id: fileImage
        Image {
            source: GlassWallpaper.sourceUrl(slot.path)
            sourceSize: slot.targetSize
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
        }
    }

    Component {
        id: grabImage
        Image {
            source: GlassWallpaper.sourceUrl(slot.path)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
        }
    }
}
