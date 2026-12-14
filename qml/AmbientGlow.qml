import QtQuick
import Quickshell
import "shaders.js" as Shaders

// Light from the cover's accent on a card of this size, in one pass and with
// no texture to make again as the card grows: assets/shaders/ambient.frag.
ShaderEffect {
    required property real radius
    // The notch is part of the screen's edge: no light gets there.
    property real fade: 0
    property color tint: "white"
    property size area: Qt.size(width, height)
    property size pool: Qt.size(width * 0.62, Math.max(height * 0.95, 60))
    property point source: Qt.point(width * 0.14, height / 2)

    visible: opacity > 0
    fragmentShader: Shaders.url(Quickshell.shellDir, "ambient.frag")
}
