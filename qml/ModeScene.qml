import QtQuick
import Quickshell
import "shaders.js" as Shaders
import "tokens.js" as Tokens

// One of the scenes of ModeDisc, with what is its own: how much of it is seen,
// its gust and where it is in its turn. It moves only when it is told to.
ShaderEffect {
    id: stage

    // "saver", "balanced" or "performance".
    property string mode: ""
    property string shader: ""
    property bool on: false
    property bool hovered: false

    // 0 to 1 as it comes and back as it leaves, always from where it is.
    property real level: 0
    readonly property bool fading: level !== (on ? 1 : 0)
    // What is left of the gust that it came with, 1 to 0.
    property real gust: 0

    function settle() {
        level = 0
        gust = 0
        z = 0
    }
    // `fade`: what it takes to come or to leave, in milliseconds.
    function run(seconds, fade) {
        if (!on && level === 0)
            return
        const passed = 1000 * seconds
        level = on ? Math.min(1, level + passed / fade) : Math.max(0, level - passed / fade)
        gust = Math.max(0, gust - passed / Tokens.mode.gust)
        phase = (phase + 2 * Math.PI * (1 + 1.6 * gust) * passed / Tokens.mode.turn) % (2 * Math.PI)
    }

    // Somewhere in which all three have something to show.
    property real phase: 1
    property real force: gust * gust * (3 - 2 * gust)
    property real grown: 1
    property color tint: Qt.lighter(Tokens.power[mode] ?? "transparent", hovered ? 1.1 : 1)
    Behavior on tint { ColorAnimation { duration: Tokens.time.base } }

    // A pixel more all round: the smooth edge of the circle needs it.
    anchors.fill: parent
    anchors.margins: -1
    property real over: width / (width + 2 * anchors.margins)
    // It comes forward from the middle, all at once, and leaves the very same way
    // backwards.
    readonly property real near: 1 - Math.pow(1 - level, 3)
    scale: 0.25 + 0.75 * near
    opacity: near
    visible: level > 0
    fragmentShader: Shaders.url(Quickshell.shellDir, shader)
}
