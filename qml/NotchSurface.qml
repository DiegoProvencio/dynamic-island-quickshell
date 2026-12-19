import QtQuick
import Quickshell
import "shaders.js" as Shaders

// The notch's surface: fills its parent, reaches over both sides with the
// curves that join it to the edge of the screen and goes on a little above it,
// so no gap opens there when it moves. Drawn by assets/shaders/notch.frag.
ShaderEffect {
    id: surface

    required property real radius
    required property real ear
    // 0 while it is part of the screen's edge, 1 as a card on its own.
    property real detach: 0
    // How far below that edge it is. The edge draws back as it comes off.
    property real drop: 0
    readonly property real edge: Math.max(0, drop) + 10 * Math.max(0, detach)
    property color fill: "black"
    // At the bottom, when it is not the same all over.
    property color base: fill
    // What its outside is lit with, and how far that gets. 0: nothing.
    property color light: "transparent"
    property real reach: 0

    readonly property real overhang: Math.max(12, reach)
    // Room for the smooth edge of the curves and of the bottom, and the light.
    readonly property real room: Math.max(2, reach)
    property size body: Qt.size(parent.width, parent.height)
    property size area: Qt.size(width, height)

    x: -ear - room
    y: -overhang
    width: parent.width + 2 * (ear + room)
    height: parent.height + overhang + room
    fragmentShader: Shaders.url(Quickshell.shellDir, "notch.frag")
}
