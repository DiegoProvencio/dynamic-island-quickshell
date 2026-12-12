import QtQuick
import QtQuick.Shapes

// One half of a ChargeRing, or the whole of it: a faint track and, over it, the
// arc of its charge, both with round caps.
Shape {
    id: arc

    // 0 to 100, negative when unknown (just the track).
    property real level: -1
    property color tint: "white"
    // -1 the left half and 1 the right one, from below; 0 all of it, from above.
    property int side: 0
    // Degrees left free at each end of a half.
    property real gap: 0
    property real thickness: 3
    property real filled: 1

    property real shown: Math.max(0, Math.min(1, level / 100))
    readonly property real radius: (width - thickness) / 2
    readonly property real start: side === 0 ? -90 : 90 - side * gap
    readonly property real sweep: side === 0 ? 360 : -side * (180 - 2 * gap)
    Behavior on shown { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: arc.thickness
        strokeColor: Qt.rgba(1, 1, 1, 0.16)
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: arc.width / 2; centerY: arc.width / 2
            radiusX: arc.radius; radiusY: arc.radius
            startAngle: arc.start; sweepAngle: arc.sweep
        }
    }
    ShapePath {
        strokeWidth: arc.shown * arc.filled > 0.002 ? arc.thickness : -1
        strokeColor: arc.tint
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: arc.width / 2; centerY: arc.width / 2
            radiusX: arc.radius; radiusY: arc.radius
            startAngle: arc.start; sweepAngle: arc.sweep * arc.shown * arc.filled
        }
    }
}
