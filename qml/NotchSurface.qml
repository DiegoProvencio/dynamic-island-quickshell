import QtQuick
import Quickshell

// The notch's surface: fills its parent, reaches over both sides with the
// curves that join it to the edge of the screen and goes on a little above it,
// so no gap opens there when it moves. Drawn by assets/shaders/notch.frag.
ShaderEffect {
    id: surface

    required property real radius
    required property real ear
    property color fill: "black"
    property color stroke: "transparent"
    property real line: 1.5

    readonly property real overhang: 8
    // Room for the smooth edge of the curves and of the bottom.
    readonly property real room: 2
    property size body: Qt.size(parent.width, parent.height)
    property size area: Qt.size(width, height)

    x: -ear - room
    y: -overhang
    width: parent.width + 2 * (ear + room)
    height: parent.height + overhang + room
    fragmentShader: "file://" + Quickshell.shellDir + "/assets/shaders/notch.frag.qsb"
}
