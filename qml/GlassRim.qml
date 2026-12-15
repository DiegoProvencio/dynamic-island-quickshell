import QtQuick
import Quickshell
import "shaders.js" as Shaders

// The lit edge of the card: assets/shaders/rim.frag.
ShaderEffect {
    required property real radius
    property color light: Qt.rgba(1, 1, 1, 0.3)
    property color bounce: Qt.rgba(1, 1, 1, 0.15)
    property real bevel: 5
    property size area: Qt.size(width, height)

    fragmentShader: Shaders.url(Quickshell.shellDir, "rim.frag")
}
