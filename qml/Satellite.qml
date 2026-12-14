import QtQuick
import "tokens.js" as Tokens

// A small pill beside the island (see SatelliteWindow). It appears as a drop
// with an icon, as wide as it is tall, and unrolls to `fullWidth`; when it goes
// it rolls up first. What goes inside is clipped by it.
Item {
    id: satellite

    required property var shell
    property bool open: false
    // Whether it is more than the drop, and how wide then.
    property bool unrolled: true
    property real fullWidth: height

    // 0 nothing, 1 there.
    property real presence: 0
    readonly property real spread: roll.value
    readonly property bool moving: arrival.running || rollMove.running || resize.running

    default property alias content: content.data

    onOpenChanged: {
        arrival.stop()
        arrival.to = open ? 1 : 0
        arrival.duration = open ? Tokens.time.satellite : Tokens.time.base
        arrival.easing.type = open ? Easing.OutBack : Easing.InCubic
        // Rolled up before it goes.
        leaveDelay.stop()
        if (open || roll.value < 0.2)
            arrival.start()
        else
            leaveDelay.start()
    }
    Timer { id: leaveDelay; interval: Tokens.time.base; onTriggered: arrival.start() }
    NumberAnimation { id: arrival; target: satellite; property: "presence"; easing.overshoot: 1.2 }

    QtObject {
        id: roll
        // As it appears the drop is seen on its own for a moment.
        readonly property real target: satellite.open && satellite.unrolled && satellite.presence > 0.9 ? 1 : 0
        property real value: target
        Behavior on value { NumberAnimation { id: rollMove; duration: roll.target === 1 ? Tokens.time.unroll : Tokens.time.unroll * 0.75; easing.type: Easing.OutQuint } }
    }
    // One content giving way to another of a different length.
    property real settledWidth: fullWidth
    Behavior on settledWidth { enabled: satellite.presence === 1 && satellite.spread === 1; NumberAnimation { id: resize; duration: Tokens.time.base; easing.type: Easing.OutCubic } }

    width: Math.max(height, height + (settledWidth - height) * spread)
    height: shell.satelliteHeight
    visible: presence > 0
    opacity: Math.max(0, Math.min(1, 1.6 * presence))
    scale: 0.5 + 0.5 * presence

    BubbleSurface { shell: satellite.shell }

    Item {
        id: content
        anchors.fill: parent
        clip: true
    }
}
