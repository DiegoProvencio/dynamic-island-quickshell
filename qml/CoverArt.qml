import QtQuick
import Qt5Compat.GraphicalEffects

// The track's cover with rounded corners, or a music note while there is none.
Item {
    id: cover

    required property var shell
    property real radius: 18
    // Stays true while the next cover loads, so the old one gives way to it
    // directly. Browsers announce a new temporary file after every seek.
    property bool loaded: false
    // The cover on screen, and how much of it can be seen over the one before.
    property url shown: ""
    property real arrived: 1
    NumberAnimation {
        id: arrive
        target: cover; property: "arrived"
        to: 1; duration: 200; easing.type: Easing.OutCubic
        onFinished: previous.source = ""
    }
    function follow() {
        if (image.status === Image.Loading)
            return
        loaded = image.status === Image.Ready
        if (loaded)
            shown = image.source
        if (arrived < 1)
            arrive.restart()
    }

    Rectangle {
        anchors.fill: parent
        radius: cover.radius
        antialiasing: true
        color: cover.shell.tideTheme ? "#2c2c2e" : cover.shell.blendTint(cover.shell.themeSurface, cover.shell.trackPrimary, 0.3)
        visible: art.presence < 1

        IslandIcon {
            anchors.centerIn: parent
            name: "music"
            size: Math.max(14, parent.width * 0.38)
            color: cover.shell.themeOnSurface
            opacity: 0.6
        }
    }

    // Every cover uses this same sourceSize, so Qt's image cache shares them.
    Image {
        id: image
        anchors.fill: parent
        source: cover.shell.albumArtUrl
        sourceSize: Qt.size(256, 256)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
        onStatusChanged: cover.follow()
        onSourceChanged: {
            if (cover.loaded && source.toString() !== "" && source !== cover.shown) {
                arrive.stop()
                previous.source = cover.shown
                cover.arrived = 0
            }
            // One that is in Qt's cache is ready without saying so.
            Qt.callLater(cover.follow)
        }
        smooth: true
        mipmap: true
        visible: false
    }
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: cover.radius
        visible: false
    }
    Image {
        id: previous
        anchors.fill: parent
        sourceSize: image.sourceSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    OpacityMask {
        anchors.fill: parent
        source: previous
        maskSource: mask
        visible: cover.arrived < 1 && previous.status === Image.Ready
    }
    OpacityMask {
        id: art
        anchors.fill: parent
        source: image
        maskSource: mask
        opacity: presence * cover.arrived
        property real presence: cover.loaded ? 1 : 0
        Behavior on presence { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        anchors.fill: parent
        radius: cover.radius
        color: "transparent"
        antialiasing: true
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.10)
    }
}
