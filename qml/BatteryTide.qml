pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "shaders.js" as Shaders
import "tokens.js" as Tokens

// A battery with its charge as water in it (assets/shaders/tide.frag). It comes
// in when it is first seen, runs while it charges and moves as much as the
// laptop works: it is still in power saver, and then nothing is drawn again.
Item {
    id: tide

    required property var shell
    property real level: 0          // 0 to 100
    property bool flowing: false
    // Speed of the water; 0 is still.
    property real pace: 1
    // Where the charge is told to stop, 0 for nowhere.
    property real limit: 0
    readonly property color ink: shell.themeOnSurface
    readonly property real inset: 4
    readonly property real cap: 5

    // Something has changed: the water is stirred, and settles.
    function stir() {
        stirring.restart()
        watched.restart()
    }
    onFlowingChanged: stir()
    onPaceChanged: stir()

    property real risen: 0
    property real stirred: 0
    // Without charge coming in, it lies still after a while: a page left open
    // draws nothing.
    property real speed: flowing || watched.running ? pace : 0
    Timer {
        id: watched
        interval: Tokens.time.parked
    }
    Behavior on speed { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
    SequentialAnimation {
        running: true
        PauseAnimation { duration: Tokens.time.out + Tokens.time.handover }
        ScriptAction { script: tide.stir() }
        NumberAnimation { target: tide; property: "risen"; to: 1; duration: 1100; easing.type: Easing.OutCubic }
    }
    SequentialAnimation {
        id: stirring
        NumberAnimation { target: tide; property: "stirred"; to: 1; duration: 180; easing.type: Easing.OutSine }
        NumberAnimation { target: tide; property: "stirred"; to: 0; duration: 2200; easing.type: Easing.OutCubic }
    }

    Rectangle {
        id: shellBody
        width: parent.width - tide.cap
        height: parent.height
        radius: Tokens.radius.tile
        antialiasing: true
        color: Qt.rgba(tide.ink.r, tide.ink.g, tide.ink.b, 0.06)
        border.width: 1.5
        border.color: Qt.rgba(tide.ink.r, tide.ink.g, tide.ink.b, 0.2)
    }
    // Its terminal, cut flat where it meets the body.
    Item {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: tide.cap - 1.5
        height: 22
        clip: true
        Rectangle {
            x: -width / 2
            width: 2 * parent.width
            height: parent.height
            radius: parent.width
            antialiasing: true
            color: Qt.rgba(tide.ink.r, tide.ink.g, tide.ink.b, 0.3)
        }
    }

    ShaderEffect {
        id: water
        anchors.fill: shellBody
        anchors.margins: tide.inset
        property real radius: shellBody.radius - tide.inset
        property real level: Math.max(8, width * Math.min(100, tide.level) / 100) * tide.risen
        property real phase: 0
        property real swell: 1.6 + Math.min(1, tide.speed) * 0.6 + 3.4 * tide.stirred
        property real flow: tide.flowing ? 1 : 0
        property color tint: tide.shell.batteryColorFor(tide.level)
        property size area: Qt.size(width, height)
        fragmentShader: Shaders.url(Quickshell.shellDir, "tide.frag")
        Behavior on flow { NumberAnimation { duration: 600 } }
        Behavior on tint { ColorAnimation { duration: Tokens.time.base } }
    }
    // A turn of the phase is some twenty seconds at rest.
    function run(seconds) {
        water.phase = (water.phase + seconds * (0.3 * speed + 0.5 * stirred)) % (2 * Math.PI)
    }
    // At every frame of the screen only while it is stirred: the rest of the
    // time it is so slow that a few are enough, and they cost a third.
    readonly property bool rough: stirred > 0.01 || risen < 1
    FrameAnimation {
        running: tide.visible && tide.rough
        onTriggered: tide.run(frameTime)
    }
    SlowClock {
        shell: tide.shell
        wanted: tide.visible && !tide.rough && tide.speed > 0.01
        onTicked: seconds => tide.run(seconds)
    }

    // The mark of the limit, as that of the high tide: above and below, clear
    // of what is written on it.
    Repeater {
        model: 2
        Rectangle {
            required property int index
            x: water.x + water.width * tide.limit / 100 - width / 2
            y: index === 0 ? water.y + 3 : water.y + water.height - height - 3
            width: 2; height: 8; radius: 1
            antialiasing: true
            color: tide.ink
            opacity: tide.limit > 0 ? 0.7 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
        }
    }
}
