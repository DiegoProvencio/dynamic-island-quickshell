import QtQuick
import Quickshell
import "shaders.js" as Shaders

// One of the backgrounds of PowerScene: how far it has come up and its own
// clock, which runs only while it can be seen.
ShaderEffect {
    id: backdrop

    required property string source
    required property color tint
    property real radius: 0
    property real force: 0
    property bool wanted: false
    property real time: 0
    property real grown: 0
    property size area: Qt.size(width, height)

    anchors.fill: parent
    opacity: 0
    visible: opacity > 0
    fragmentShader: Shaders.url(Quickshell.shellDir, source)

    // It comes up behind what is written, and is gone before the next one.
    function follow() {
        growing.to = fading.to = wanted ? 1 : 0
        growing.duration = wanted ? 1100 : 420
        fading.duration = wanted ? 450 : 320
        turning.restart()
    }
    onWantedChanged: follow()
    Component.onCompleted: if (wanted) follow()
    ParallelAnimation {
        id: turning
        NumberAnimation { id: growing; target: backdrop; property: "grown"; easing.type: Easing.OutCubic }
        NumberAnimation { id: fading; target: backdrop; property: "opacity"; easing.type: Easing.OutCubic }
    }
}
