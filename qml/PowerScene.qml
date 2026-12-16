import QtQuick
import "tokens.js" as Tokens

// What the card has behind as the laptop is told how hard to work: a breeze
// over a meadow in power saver (assets/shaders/wind.frag), a fire in
// performance (fire.frag), nothing when balanced. It stays while the power page
// is open; changed from the main page of the control centre, it passes by. A
// new mode comes in with a gust, or a flare, and then settles.
Item {
    id: scene

    required property var shell
    property real radius: 0
    // "saver", "performance", or anything else for none.
    property string mode: ""
    // The power page is there, or at least the control centre.
    property bool page: false
    property bool panel: false
    readonly property bool open: page || panel && passing.running

    // 1 at the height of the gust.
    property real force: 0
    onModeChanged: {
        if (!panel)
            return
        passing.restart()
        gust.restart()
    }
    onPageChanged: if (page) gust.restart()
    Timer { id: passing; interval: 2600 }
    SequentialAnimation {
        id: gust
        NumberAnimation { target: scene; property: "force"; to: 1; duration: 420; easing.type: Easing.OutSine }
        NumberAnimation { target: scene; property: "force"; to: 0; duration: 3200; easing.type: Easing.InOutSine }
    }

    PowerBackdrop {
        id: meadow
        source: "wind.frag"
        tint: Tokens.power.saver
        wanted: scene.open && scene.mode === "saver"
        radius: scene.radius
        force: scene.force
    }
    PowerBackdrop {
        id: fire
        source: "fire.frag"
        tint: Tokens.power.performance
        wanted: scene.open && scene.mode === "performance"
        radius: scene.radius
        force: scene.force
    }

    function run(seconds) {
        if (meadow.visible)
            meadow.time += seconds * (0.75 + 1.6 * force)
        if (fire.visible)
            fire.time += seconds * (0.8 + 0.7 * force)
    }
    // At every frame of the screen only while it is stirred: at rest a few are
    // enough, the same ones as the battery's water.
    readonly property bool seen: meadow.visible || fire.visible
    readonly property bool rough: force > 0.02
    FrameAnimation {
        running: scene.seen && scene.rough
        onTriggered: scene.run(frameTime)
    }
    Connections {
        target: scene.shell
        enabled: scene.seen && !scene.rough
        function onSlowFrame(seconds) { scene.run(seconds) }
    }
}
