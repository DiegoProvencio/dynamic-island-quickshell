import QtQuick

// The icon of a power mode, as IslandIcon draws it but in pieces, so that it
// can move: the leaf sways on its stem, the needle looks for its place and the
// bolt strikes. It does so as it is chosen, again now and then while `awake`,
// and a little under the pointer. Between gestures nothing is drawn.
Item {
    id: icon

    // "leaf", "gauge" or "bolt".
    property string name: "leaf"
    property real size: 18
    property color color: "white"
    property bool chosen: false
    property bool hovered: false
    // Somebody has chosen a moment ago, and may be looking.
    property bool awake: false

    // Its pose: degrees, scale and units of the 24-grid; `flash` is how far its
    // detail (a line of air, a ring, two sparks) has gone and `glow` how much
    // it is seen.
    property real turn: 0
    property real grow: 1
    property real lift: 0
    property real flash: 0
    property real glow: 0
    readonly property real unit: size / 24

    // What each does as it is chosen (`pick`, from a pose it takes at once),
    // `wait` milliseconds later and from then on (`again`), and under the
    // pointer. What a pose leaves out is at rest.
    readonly property var moves: ({
        leaf: {
            wait: 2800,
            pick: { curve: Easing.OutQuad, from: { grow: 0.9 }, steps: [
                { ms: 273, turn: -17.5, grow: 1.075, lift: -0.75, flash: 0.35, glow: 0.75 },
                { ms: 273, turn: 7.5, grow: 1.04, flash: 0.7, glow: 0.4 },
                { ms: 234, flash: 1 }] },
            again: { curve: Easing.InOutSine, from: {}, steps: [
                { ms: 550, turn: -15, flash: 0.45, glow: 0.65 },
                { ms: 500, turn: 8, flash: 1 },
                { ms: 550, flash: 1 }] },
            hover: { ms: 240, turn: -8, grow: 1.04 }
        },
        gauge: {
            wait: 3000,
            pick: { curve: Easing.InOutSine, from: { turn: -47, glow: 0.4 }, steps: [
                { ms: 300, turn: 12.5, flash: 0.5, glow: 0.3 },
                { ms: 200, turn: -4, flash: 0.85, glow: 0.1 },
                { ms: 180, flash: 1 }] },
            again: { curve: Easing.InOutSine, from: {}, steps: [
                { ms: 700, turn: 24 },
                { ms: 800, turn: -16 },
                { ms: 700 }] },
            hover: { ms: 220, turn: 14 }
        },
        bolt: {
            wait: 2400,
            pick: { curve: Easing.OutQuad, from: { turn: -7.5, grow: 0.8 }, steps: [
                { ms: 150, turn: 5, grow: 1.175, flash: 0.5, glow: 0.9 },
                { ms: 130, turn: -1.5, grow: 0.96, flash: 0.85, glow: 0.4 },
                { ms: 200, flash: 1 }] },
            again: { curve: Easing.InOutSine, from: {}, steps: [
                { ms: 160, turn: 4, grow: 1.16, flash: 0.5, glow: 0.8 },
                { ms: 160, turn: -2, grow: 1, flash: 0.8, glow: 0.4 },
                { ms: 260, flash: 1 }] },
            hover: { ms: 170, turn: -4, grow: 1.09 }
        }
    })

    width: size
    height: size

    function play(move) {
        stop()
        turn = move.from.turn ?? 0
        grow = move.from.grow ?? 1
        lift = flash = 0
        glow = move.from.glow ?? 0
        const steps = [first, second, third]
        steps.forEach((step, index) => {
            step.pose = move.steps[index]
            step.curve = move.curve
        })
        gesture.start()
    }
    function go(pose) {
        stop()
        towards.pose = pose
        towards.start()
    }
    function stop() {
        gesture.stop()
        towards.stop()
        wait.stop()
    }
    // Chosen or not, it goes on from where it is.
    function follow() {
        if (!settled || !visible)
            return
        if (chosen)
            play(moves[name].pick)
        else
            go(hovered ? moves[name].hover : { ms: 160 })
    }
    // As it opens, or comes back into sight, the chosen one is simply there.
    property bool settled: false
    Component.onCompleted: Qt.callLater(() => settled = true)
    onVisibleChanged: {
        if (visible)
            return
        stop()
        turn = lift = flash = glow = 0
        grow = 1
    }
    onChosenChanged: follow()
    onHoveredChanged: if (!chosen) follow()
    readonly property bool lively: settled && awake && chosen && visible
    onLivelyChanged: {
        if (lively && !gesture.running)
            wait.restart()
        else if (!lively)
            wait.stop()
    }

    Timer {
        id: wait
        interval: icon.moves[icon.name].wait
        onTriggered: icon.play(icon.moves[icon.name].again)
    }
    SequentialAnimation {
        id: gesture
        ModeStep { id: first; subject: icon }
        ModeStep { id: second; subject: icon }
        ModeStep { id: third; subject: icon }
        onFinished: if (icon.lively) wait.restart()
    }
    ModeStep { id: towards; subject: icon }

    // The leaf, on a stem that stays, and the air that moves it.
    ModePart {
        visible: icon.name === "leaf"
        unit: icon.unit
        color: icon.color
        filled: true
        path: "M19.8 4.2c.5 9.2-2.6 14.2-8.4 14.2a5.6 5.6 0 0 1-5.6-5.6c0-5.6 5.4-8.2 14-8.6z"
        transform: [
            Scale { origin.x: 7.4; origin.y: 16.4; xScale: icon.grow; yScale: icon.grow },
            Rotation { origin.x: 7.4; origin.y: 16.4; angle: icon.turn },
            Translate { y: icon.lift }
        ]
    }
    ModePart {
        visible: icon.name === "leaf"
        unit: icon.unit
        color: icon.color
        path: "M4.2 20.4c1.4-3.8 4-6.6 7.4-8.4"
    }
    ModePart {
        visible: icon.name === "leaf" && icon.glow > 0
        unit: icon.unit
        color: icon.color
        opacity: icon.glow
        x: (5 * icon.flash - 4) * icon.unit
        path: "M2.5 5.5Q6 3.8 9.2 5.2"
    }

    // The gauge: its arc and hub, the needle and a ring that leaves the hub.
    ModePart {
        visible: icon.name === "gauge"
        unit: icon.unit
        color: icon.color
        filled: true
        path: "M12 13.4a1.9 1.9 0 1 1 0 3.8a1.9 1.9 0 1 1 0-3.8z"
    }
    ModePart {
        visible: icon.name === "gauge"
        unit: icon.unit
        color: icon.color
        path: "M5.2 19a9.2 9.2 0 1 1 13.6 0"
    }
    ModePart {
        visible: icon.name === "gauge"
        unit: icon.unit
        color: icon.color
        path: "M13 14.2l3.2-4.4"
        transform: Rotation { origin.x: 12; origin.y: 15.3; angle: icon.turn }
    }
    Rectangle {
        visible: icon.name === "gauge" && icon.glow > 0
        width: (3.8 + 4 * icon.flash) * icon.unit
        height: width
        radius: width / 2
        x: 12 * icon.unit - width / 2
        y: 15.3 * icon.unit - width / 2
        antialiasing: true
        color: "transparent"
        border.width: 1
        border.color: icon.color
        opacity: icon.glow
    }

    // The bolt and its two sparks.
    ModePart {
        visible: icon.name === "bolt"
        unit: icon.unit
        color: icon.color
        filled: true
        path: "M13.4 2.5 5.7 13.1c-.3.42 0 1 .52 1H11l-1.05 7.3c-.08.55.62.84.95.4l7.7-10.6c.3-.42 0-1-.52-1H13.1l1.25-7.3c.08-.55-.62-.84-.95-.4z"
        transform: [
            Scale { origin.x: 12; origin.y: 12.2; xScale: icon.grow; yScale: icon.grow },
            Rotation { origin.x: 12; origin.y: 12.2; angle: icon.turn }
        ]
    }
    ModePart {
        visible: icon.name === "bolt" && icon.glow > 0
        unit: icon.unit
        color: icon.color
        filled: true
        opacity: icon.glow
        path: "M18.4 4a1.1 1.1 0 1 1 0 2.2a1.1 1.1 0 1 1 0-2.2zM5.6 17.9a1.1 1.1 0 1 1 0 2.2a1.1 1.1 0 1 1 0-2.2z"
        transform: Scale { origin.x: 12; origin.y: 12.2; xScale: 1 + 0.3 * icon.flash; yScale: 1 + 0.3 * icon.flash }
    }
}
