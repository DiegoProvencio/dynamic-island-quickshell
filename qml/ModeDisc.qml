pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "shaders.js" as Shaders
import "tokens.js" as Tokens

// What fills the button of the power mode: grass in the wind, calm water or a
// fire. A new one grows from the middle over the last with a gust that dies
// down, and all of it comes to a stop when nobody looks: then nothing is drawn.
Item {
    id: disc

    required property var shell
    // "saver", "balanced" or "performance".
    property string scene: ""
    property bool hovered: false
    // 0 to 1 and back as one grows, for the icon to jump with it.
    readonly property real jump: back !== "" ? Math.sin(Math.PI * grown) : 0

    // The one on top, and the one it grows over while it does.
    property string front: ""
    property string back: ""
    property real grown: 1
    // What is left of the gust that each came with, 1 to 0.
    property real gust: 0
    property real oldGust: 0

    // Somewhere in which all three have something to show.
    property real phase: 1
    // How fast it all goes, 0 to 1, and for how long nothing has happened.
    property real motion: 1
    property real idle: 0
    readonly property bool awake: hovered || idle < Tokens.time.parked

    // As it opens, or out of sight, it is simply there.
    function settle() {
        growing.stop()
        back = ""
        front = scene
        grown = 1
        gust = 0
    }
    function grow(to, duration) {
        growing.stop()
        growing.to = to
        growing.duration = duration
        growing.start()
    }
    function follow() {
        idle = 0
        if (!visible || front === "") {
            settle()
        } else if (back === "") {
            if (scene === front)
                return
            back = front
            oldGust = gust
            grown = 0
            front = scene
            gust = 1
            grow(1, Tokens.time.fill)
        } else if (scene === back) {
            // Changed back half way: it returns by where it came.
            grow(0, Tokens.time.fill)
        } else {
            // A third one waits for this to be full, which it hurries to be.
            grow(1, scene === front ? Tokens.time.fill : Tokens.time.quick)
        }
    }
    NumberAnimation {
        id: growing
        target: disc
        property: "grown"
        easing.type: Easing.OutCubic
        onFinished: {
            if (disc.grown < 0.5) {
                disc.front = disc.back
                disc.gust = disc.oldGust
            }
            disc.back = ""
            disc.grown = 1
            if (disc.scene !== disc.front)
                disc.follow()
        }
    }

    Component.onCompleted: settle()
    onSceneChanged: follow()
    onHoveredChanged: idle = 0
    // Back from another page.
    onVisibleChanged: {
        idle = 0
        motion = 1
        if (!visible)
            settle()
    }

    function run(seconds) {
        const passed = 1000 * seconds
        idle = hovered ? 0 : idle + passed
        motion = awake ? Math.min(1, motion + passed / Tokens.mode.wake) : Math.max(0, motion - passed / Tokens.mode.still)
        gust = Math.max(0, gust - passed / Tokens.mode.gust)
        oldGust = Math.max(0, oldGust - passed / Tokens.mode.gust)
        phase = (phase + 2 * Math.PI * motion * (1 + 1.6 * gust) * passed / Tokens.mode.turn) % (2 * Math.PI)
    }
    // Every frame of the screen only as one grows; the rest, with the clock
    // that the other slow things of the panel share.
    FrameAnimation {
        running: disc.visible && disc.back !== ""
        onTriggered: disc.run(frameTime)
    }
    SlowClock {
        shell: disc.shell
        wanted: disc.visible && disc.back === "" && (disc.awake || disc.motion > 0)
        onTicked: seconds => disc.run(seconds)
    }

    // One for each, so that none changes its shader in sight. Only what is seen
    // is drawn.
    Repeater {
        model: [
            { key: "saver", shader: "wind.frag", tone: Tokens.power.saver },
            { key: "balanced", shader: "calm.frag", tone: Tokens.power.balanced },
            { key: "performance", shader: "fire.frag", tone: Tokens.power.performance }
        ]
        delegate: ShaderEffect {
            required property var modelData
            readonly property bool onTop: modelData.key === disc.front
            readonly property real burst: onTop ? disc.gust : disc.oldGust

            property real phase: disc.phase
            property real force: burst * burst * (3 - 2 * burst)
            property real grown: onTop ? disc.grown : 1
            property color tint: Qt.lighter(modelData.tone, disc.hovered ? 1.1 : 1)
            Behavior on tint { ColorAnimation { duration: Tokens.time.quick } }

            // A pixel more all round: the smooth edge of the circle needs it.
            anchors.fill: disc
            anchors.margins: -1
            property real over: width / disc.width
            z: onTop ? 1 : 0
            visible: onTop ? grown > 0 : modelData.key === disc.back
            fragmentShader: Shaders.url(Quickshell.shellDir, modelData.shader)
        }
    }
}
