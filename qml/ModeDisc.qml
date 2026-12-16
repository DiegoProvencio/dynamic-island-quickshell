import QtQuick
import Quickshell
import "shaders.js" as Shaders
import "tokens.js" as Tokens

// What fills the button of the power mode: a plain colour, as in the others.
// Only a click that changes the mode brings its scene (grass in the wind, calm
// water or a fire), which comes forward over it, stays a moment and goes back
// in a thin mist.
Item {
    id: disc

    required property var shell
    // "saver", "balanced" or "performance".
    property string scene: ""
    property bool hovered: false
    // 0 to 1 and back as a scene comes, for the icon to jump with it.
    property real jump: 0

    // The mode last seen here, and the one whose scene is on, "" for none.
    property string last: ""
    property string front: ""
    readonly property var scenes: [wind, water, fire]
    readonly property bool fading: scenes.some(one => one.fading)

    // A click: the mode changes a moment later, and that change is its own.
    function play() {
        if (visible)
            asked.restart()
    }
    function follow() {
        if (scene === last)
            return
        last = scene
        const next = scenes.find(one => one.mode === scene)
        if (!asked.running || !next) {
            staying.stop()
            front = ""
            return
        }
        asked.stop()
        // A new one goes on top. One that was still leaving comes back from
        // where it is, also in depth: raising it would show.
        if (next.level === 0) {
            next.z = 1 + Math.max(...scenes.map(one => one.z))
            next.gust = 1
        }
        front = scene
        staying.restart()
        jumping.restart()
    }
    function settle() {
        asked.stop()
        staying.stop()
        jumping.stop()
        jump = 0
        front = ""
        // After `front`, which starts it.
        misting.stop()
        scenes.forEach(one => one.settle())
    }

    // Only as a scene leaves for the plain colour. Over all of them, and under
    // any that comes later, which goes on top.
    onFrontChanged: {
        if (front !== "")
            return
        mist.z = Math.max(...scenes.map(one => one.z))
        misting.restart()
    }
    Component.onCompleted: last = scene
    // Later: from one end to the other, the mode can go by the middle one.
    onSceneChanged: Qt.callLater(follow)
    onVisibleChanged: {
        if (!visible)
            settle()
    }

    // How long a click waits for its change.
    Timer { id: asked; interval: 1500 }
    Timer {
        id: staying
        interval: Tokens.mode.come + Tokens.mode.show
        onTriggered: disc.front = ""
    }
    SequentialAnimation {
        id: jumping
        NumberAnimation { target: disc; property: "jump"; to: 1; duration: Tokens.time.quick / 2; easing.type: Easing.OutSine }
        NumberAnimation { target: disc; property: "jump"; to: 0; duration: Tokens.time.quick / 2; easing.type: Easing.InSine }
    }
    NumberAnimation {
        id: misting
        target: mist
        property: "time"
        from: 0
        to: 1
        duration: Tokens.mode.mist
    }

    // One that gives way to another leaves as fast as that comes.
    function run(seconds) {
        const fade = front === "" ? Tokens.mode.leave : Tokens.mode.come
        scenes.forEach(one => one.run(seconds, fade))
    }
    // Every frame of the screen only as one fades; the rest, with the clock
    // that the other slow things of the panel share.
    FrameAnimation {
        running: disc.visible && disc.fading
        onTriggered: disc.run(frameTime)
    }
    SlowClock {
        shell: disc.shell
        wanted: disc.visible && disc.front !== "" && !disc.fading
        onTicked: seconds => disc.run(seconds)
    }

    Rectangle {
        id: plain
        anchors.fill: parent
        radius: width / 2
        antialiasing: true
        color: Qt.lighter(Tokens.powerFill[disc.scene] ?? "transparent", disc.hovered ? 1.1 : 1)
        Behavior on color { enabled: disc.visible; ColorAnimation { duration: Tokens.time.base } }
    }
    // One for each, so that none changes its shader in sight. Only what is seen
    // is drawn.
    ModeScene {
        id: wind
        mode: "saver"
        shader: "wind.frag"
        on: disc.front === mode
        hovered: disc.hovered
    }
    ModeScene {
        id: water
        mode: "balanced"
        shader: "calm.frag"
        on: disc.front === mode
        hovered: disc.hovered
    }
    ModeScene {
        id: fire
        mode: "performance"
        shader: "fire.frag"
        on: disc.front === mode
        hovered: disc.hovered
    }
    // After the scenes: with the same `z` as the highest, it is drawn over it.
    ShaderEffect {
        id: mist
        // How thick it is comes from here too.
        property real time: 0
        property color tint: plain.color
        // A pixel more all round, as the scenes.
        anchors.fill: parent
        anchors.margins: -1
        property real over: width / (width + 2 * anchors.margins)
        visible: misting.running
        fragmentShader: Shaders.url(Quickshell.shellDir, "mist.frag")
    }
}
