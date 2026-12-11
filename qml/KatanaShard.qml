import QtQuick
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects

// One half of the island after the katana cut: a frozen texture of the
// island clipped to the polygon on one side of the cut line.
Item {
    id: shard

    property Item sourceItem: null
    property bool leftSide: true
    property bool hideSource: false
    property real cutWidth: 0
    property real cutHeight: 0
    property real cutOffset: 0      // horizontal lean of the cut between top and bottom
    readonly property alias texture: snapshot

    readonly property real topX: cutWidth / 2 + cutOffset
    readonly property real bottomX: cutWidth / 2 - cutOffset

    width: cutWidth
    height: cutHeight
    transformOrigin: leftSide ? Item.BottomLeft : Item.TopRight

    ShaderEffectSource {
        id: snapshot
        anchors.fill: parent
        sourceItem: shard.sourceItem
        live: false
        hideSource: shard.hideSource
        opacity: 0
    }

    Shape {
        id: mask
        anchors.fill: parent
        opacity: 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: "white"
            PathPolyline {
                path: shard.leftSide
                    ? [Qt.point(0, 0), Qt.point(shard.topX, 0), Qt.point(shard.bottomX, shard.cutHeight),
                       Qt.point(0, shard.cutHeight), Qt.point(0, 0)]
                    : [Qt.point(shard.topX, 0), Qt.point(shard.cutWidth, 0), Qt.point(shard.cutWidth, shard.cutHeight),
                       Qt.point(shard.bottomX, shard.cutHeight), Qt.point(shard.topX, 0)]
            }
        }
    }

    OpacityMask {
        anchors.fill: parent
        source: snapshot
        maskSource: mask
    }
}
