import QtQuick
import Quickshell
import "shaders.js" as Shaders

// A slanted band of light on a card of this size: assets/shaders/glint.frag.
ShaderEffect {
    required property real radius
    // The notch is part of the screen's edge: no light gets there.
    property real fade: 0
    property color tint: "white"
    property real middle: width / 2
    property real spread: 40
    property real tail: 1
    property real strength: 0
    // The blade's angle (see DisconnectEffect).
    property real lean: 61 * Math.PI / 180
    property size area: Qt.size(width, height)

    visible: strength > 0.004
    fragmentShader: Shaders.url(Quickshell.shellDir, "glint.frag")
}
