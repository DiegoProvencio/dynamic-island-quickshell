pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "tokens.js" as Tokens

// What a power mode does once as it is chosen, inside its pill and behind its
// name: leaves carried by a gust, rings that leave the gauge, or a flash and
// the sparks of the bolt. All of it comes from `time`: at rest there is nothing.
Item {
    id: burst

    // The middle of the icon, from the left, and its size.
    property real axis: 0
    property real iconSize: 20

    // "saver", "balanced" or "performance" while it lasts.
    property string mode: ""
    // 0 to 1, at an even pace: each piece has its own.
    property real time: 0
    readonly property real middle: height / 2

    function play(key) {
        stop()
        mode = key
        playing.start()
    }
    function stop() {
        playing.stop()
        mode = ""
        time = 0
    }
    NumberAnimation {
        id: playing
        target: burst
        property: "time"
        from: 0
        to: 1
        duration: 900
        onFinished: burst.mode = ""
    }

    // How far something that starts at `from` and takes `length` has gone.
    function gone(from, length) {
        return Math.max(0, Math.min(1, (time - from) / length))
    }
    // How far from the middle something of this radius can be at `x` without
    // crossing the round ends: it is what keeps it all in the pill.
    function room(x, radius) {
        const inner = middle - radius
        const past = Math.max(0, middle - x, x - (width - middle))
        return Math.sqrt(Math.max(0, inner * inner - past * past))
    }
    function within(x, radius) {
        return Math.max(radius, Math.min(width - radius, x))
    }

    // The shape of the pill, for what is painted all over it.
    readonly property string outline: `M${middle} 0H${width - middle}a${middle} ${middle} 0 0 1 0 ${height}`
        + `H${middle}a${middle} ${middle} 0 0 1 0 ${-height}z`

    // `high` goes from -1, the top, to 1.
    readonly property var leaves: [
        { from: 0, size: 14, high: -0.45, spin: 300 },
        { from: 0.1, size: 11, high: 0.5, spin: -250 },
        { from: 0.17, size: 13, high: 0.1, spin: 340 },
        { from: 0.28, size: 10, high: -0.6, spin: -290 }
    ]
    Repeater {
        model: burst.mode === "saver" ? burst.leaves.length : 0
        delegate: Item {
            id: leaf
            required property int index
            readonly property var entry: burst.leaves[index]
            readonly property real gone: burst.gone(entry.from, 0.72)
            readonly property real reach: 0.46 * width
            readonly property real centre: reach + (burst.width - 2 * reach) * (1 - Math.cos(Math.PI * gone)) / 2
            readonly property real sway: entry.high + 0.35 * Math.sin(7 * gone + 2 * index)

            width: entry.size
            height: width
            x: centre - width / 2
            y: burst.middle + sway * burst.room(centre, reach) - height / 2
            rotation: entry.spin * gone
            opacity: 0.42 * Math.min(1, 5 * gone, 5 * (1 - gone))

            ModePart {
                unit: leaf.width / 24
                filled: true
                path: "M19.8 4.2c.5 9.2-2.6 14.2-8.4 14.2a5.6 5.6 0 0 1-5.6-5.6c0-5.6 5.4-8.2 14-8.6z"
            }
        }
    }

    Repeater {
        model: burst.mode === "balanced" ? 3 : 0
        delegate: Shape {
            id: ring
            required property int index
            readonly property real gone: burst.gone(0.08 + 0.14 * index, 0.64)
            readonly property real reach: 8 + (Math.max(burst.axis, burst.width - burst.axis) - 8) * (1 - (1 - gone) * (1 - gone))

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true
            opacity: 0.6 * Math.min(1, 8 * gone) * (1 - gone)

            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: burst.axis
                    // The hub of the needle, below the middle of the icon.
                    centerY: burst.middle + 3.3 / 24 * burst.iconSize
                    centerRadius: ring.reach
                    focalX: centerX
                    focalY: centerY
                    GradientStop { position: 0.93; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 0.965; color: "white" }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
                }
                PathSvg { path: burst.outline }
            }
        }
    }

    readonly property color gold: Qt.lighter(Tokens.tone.orange, 1.4)
    Shape {
        id: flash
        readonly property real gone: visible ? burst.gone(0.1, 0.36) : 0

        anchors.fill: parent
        visible: burst.mode === "performance"
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true
        opacity: 0.75 * Math.min(1, 8 * gone) * (1 - gone)

        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: burst.axis
                centerY: burst.middle
                centerRadius: 14 + 24 * flash.gone
                focalX: centerX
                focalY: centerY
                GradientStop { position: 0; color: burst.gold }
                GradientStop { position: 1; color: Qt.alpha(burst.gold, 0) }
            }
            PathSvg { path: burst.outline }
        }
    }

    // `away` in pixels and `rise` from 0, the middle, to 1, the top.
    readonly property var sparks: [
        { from: 0.12, size: 3, away: 34, rise: 0.95 },
        { from: 0.14, size: 2.4, away: 62, rise: 0.75 },
        { from: 0.17, size: 2, away: 84, rise: 0.5 },
        { from: 0.2, size: 2.8, away: 48, rise: 0.6 },
        { from: 0.23, size: 2, away: 22, rise: 1 },
        { from: 0.27, size: 2.4, away: 74, rise: 0.9 }
    ]
    Repeater {
        model: burst.mode === "performance" ? burst.sparks.length : 0
        delegate: Rectangle {
            required property int index
            readonly property var entry: burst.sparks[index]
            readonly property real gone: burst.gone(entry.from, 0.6)
            readonly property real out: 1 - (1 - gone) * (1 - gone)
            readonly property real centre: burst.within(burst.axis + 5 + entry.away * out, entry.size / 2)

            width: entry.size
            height: width
            radius: width / 2
            antialiasing: true
            color: burst.gold
            x: centre - width / 2
            // It slows down as it rises and falls a little at the end.
            y: burst.middle - entry.rise * (out - 0.25 * gone * gone) * burst.room(centre, width / 2) - height / 2
            scale: 1 - 0.5 * gone
            opacity: Math.min(1, 10 * gone, 1.8 * (1 - gone))
        }
    }
}
