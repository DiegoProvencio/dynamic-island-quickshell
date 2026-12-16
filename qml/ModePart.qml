import QtQuick
import QtQuick.Shapes

// A piece of ModeIcon that moves on its own, drawn as IslandIcon does: a line
// of its weight, or filled.
Shape {
    id: part

    required property real unit
    required property string path
    property color color: "white"
    property bool filled: false

    width: 24
    height: 24
    scale: unit
    transformOrigin: Item.TopLeft
    preferredRendererType: Shape.CurveRenderer
    antialiasing: true

    ShapePath {
        strokeWidth: part.filled ? -1 : 1.9
        strokeColor: part.filled ? "transparent" : part.color
        fillColor: part.filled ? part.color : "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { path: part.path }
    }
}
