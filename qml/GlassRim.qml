import QtQuick
import Quickshell

// The lit edge of the card: assets/shaders/rim.frag.
ShaderEffect {
    required property real radius
    property color light: Qt.rgba(1, 1, 1, 0.3)
    property color bounce: Qt.rgba(1, 1, 1, 0.15)
    property real bevel: 5
    property size area: Qt.size(width, height)

    fragmentShader: "file://" + Quickshell.shellDir + "/assets/shaders/rim.frag.qsb"
}
