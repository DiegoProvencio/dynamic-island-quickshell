import QtQuick
import Qt5Compat.GraphicalEffects

// The earbuds' round emblem, in the colour of their charge.
Rectangle {
    id: chip

    required property var shell
    readonly property color tone: shell.batteryColor()

    width: 38
    height: width
    radius: width / 2
    antialiasing: true
    color: Qt.rgba(tone.r, tone.g, tone.b, 0.16)

    Image {
        id: glyph
        anchors.centerIn: parent
        width: chip.width * 0.58
        height: width
        sourceSize: Qt.size(56, 56)
        source: Qt.resolvedUrl("../assets/earbuds.svg")
        fillMode: Image.PreserveAspectFit
        visible: false
    }
    ColorOverlay {
        anchors.fill: glyph
        source: glyph
        color: chip.tone
        antialiasing: true
    }
}
