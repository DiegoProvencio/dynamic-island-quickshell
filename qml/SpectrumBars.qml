import QtQuick
import Quickshell
import "shaders.js" as Shaders

// The bars of the spectrum, drawn by assets/shaders/spectrum.frag: one item
// with one property to change per frame of CAVA, where a rectangle per bar
// had its gradient rebuilt and its colours worked out again each time.
Item {
    id: spectrum

    property var levels: []
    property int barCount: 12   // 16 at most: they travel in a matrix
    property real maxHeight: 18
    property real minimumHeight: 3
    property real amplitudeScale: 0.17
    property real gap: 4
    property color primary: "#cabeff"
    property color secondary: "#c9c3dc"
    property color tertiary: "#edb8cc"

    function valueAt(index) {
        return index < barCount ? Number(levels[Math.floor(index * levels.length / barCount)]) || 0 : 0
    }

    // CAVA already smooths its frames: easing between them would redraw at
    // the screen's rate. Only settling to rest glides.
    onLevelsChanged: {
        if (levels.length === 0) {
            settle.restart()
            return
        }
        settle.stop()
        const v = valueAt
        bars.bars = Qt.matrix4x4(v(0), v(1), v(2), v(3), v(4), v(5), v(6), v(7),
            v(8), v(9), v(10), v(11), v(12), v(13), v(14), v(15))
        bars.rest = 1
    }
    NumberAnimation { id: settle; target: bars; property: "rest"; to: 0; duration: 260; easing.type: Easing.OutQuad }

    ShaderEffect {
        id: bars
        anchors.fill: parent
        anchors.margins: -margin
        readonly property real margin: 1
        readonly property size area: Qt.size(spectrum.width, spectrum.height)
        readonly property real count: spectrum.barCount
        readonly property real gap: spectrum.gap
        readonly property real low: spectrum.minimumHeight
        readonly property real high: spectrum.maxHeight
        readonly property real gain: spectrum.amplitudeScale
        readonly property color primary: spectrum.primary
        readonly property color secondary: spectrum.secondary
        readonly property color tertiary: spectrum.tertiary
        property matrix4x4 bars
        property real rest: 0
        fragmentShader: Shaders.url(Quickshell.shellDir, "spectrum.frag")
    }
}
