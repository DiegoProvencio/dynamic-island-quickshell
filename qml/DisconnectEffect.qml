import QtQuick
import Quickshell

// The katana cut. The island is frozen into a picture and a shader draws the
// rest from it (assets/shaders/katana.frag): the gleam, the stroke, the blow
// and the two halves falling away, each with its earbud. `released` comes as
// the halves let go, so the island can grow back from behind them while they
// fall; `finished` when nothing is left.
Item {
    id: effect

    property Rectangle target: null
    property color accent: "#b56cff"
    // What is drawn of the target beyond its sides, and goes in the picture.
    property int reach: 4

    // Something of the cut is on screen.
    property bool active: false
    // The real island is hidden behind its picture.
    property bool holding: false

    // Milliseconds from the freeze: strike, how long the blade takes to cross,
    // halves letting go and end. The shader follows the same ones.
    readonly property vector4d beats: Qt.vector4d(230, 95, 455, 1120)
    readonly property int release: 560
    // Angle of the blade from the horizontal, in radians.
    readonly property real lean: 61 * Math.PI / 180
    readonly property string shaders: "file://" + Quickshell.shellDir + "/assets/shaders/"
    property real clock: 0

    signal released()
    signal finished()

    anchors.fill: parent

    function freezeAt(time) {
        const scale = target.scale
        const width = target.width * scale
        const height = target.height * scale
        // Only the room the cut uses: every pixel of it costs.
        stage.width = width + 260
        stage.height = target.y + height + 165
        stage.x = target.x + (target.width - stage.width) / 2
        stage.island = Qt.vector4d(130, target.y, width, height)
        clock = time
        active = true
        holding = true
        picture.scheduleUpdate()
    }

    function reset() {
        run.stop()
        holding = false
        active = false
        clock = 0
    }

    // `delay`: milliseconds before the island is frozen.
    function play(delay) {
        if (!target)
            return
        reset()
        wait.duration = delay
        run.start()
    }

    SequentialAnimation {
        id: run
        PauseAnimation { id: wait }
        ScriptAction { script: effect.freezeAt(0) }
        NumberAnimation { target: effect; property: "clock"; to: effect.release; duration: effect.release }
        ScriptAction {
            script: {
                effect.holding = false
                effect.released()
            }
        }
        NumberAnimation { target: effect; property: "clock"; to: effect.beats.w; duration: effect.beats.w - effect.release }
        ScriptAction {
            script: {
                effect.active = false
                effect.finished()
            }
        }
    }

    ShaderEffectSource {
        id: picture
        readonly property int border: effect.reach
        width: 1
        height: 1
        opacity: 0
        sourceItem: effect.active ? effect.target : null
        sourceRect: effect.target
            ? Qt.rect(-border, -border, effect.target.width + 2 * border, effect.target.height + 2 * border)
            : Qt.rect(0, 0, 1, 1)
        // Twice the size: the halves turn, and must stay sharp.
        textureSize: Qt.size(2 * sourceRect.width, 2 * sourceRect.height)
        live: false
        hideSource: effect.holding
    }

    // The first time, the graphics driver spends a fifth of a second compiling
    // the shader. Drawing one pixel of it soon after start spares the cut that
    // hitch.
    Timer {
        id: warmUp
        property bool on: false
        interval: 4000
        running: true
        onTriggered: {
            on = !on
            if (on) {
                interval = 150
                start()
            }
        }
    }

    ShaderEffect {
        id: stage
        property vector4d island: Qt.vector4d(0, 0, 1, 1)
        property var source: picture
        property real clock: effect.clock
        property vector4d beats: effect.beats
        // Blade angle: steep, rising to the right.
        property real lean: effect.lean
        property real margin: picture.border
        property color tint: effect.accent
        property size area: Qt.size(width, height)

        width: 1
        height: 1
        visible: effect.active || warmUp.on
        fragmentShader: effect.shaders + "katana.frag.qsb"
    }
    ShaderEffect {
        property real clock: effect.clock
        property real lean: stage.lean
        property real margin: stage.margin
        property vector4d beats: effect.beats
        property vector4d island: stage.island
        property color tint: effect.accent
        property size area: stage.area
        // Two per spark, and one quad between each two.
        property real columns: 2 * 92 - 1

        x: stage.x
        width: stage.width
        height: stage.height
        visible: stage.visible && (effect.clock > effect.beats.x || warmUp.on)
        mesh: GridMesh { resolution: Qt.size(2 * 92 - 1, 1) }
        vertexShader: effect.shaders + "sparks.vert.qsb"
        fragmentShader: effect.shaders + "sparks.frag.qsb"
    }
}
