import QtQuick
import QtQuick.Shapes

// Circular progress ring with round caps, used by the OSD and the timer.
Item {
    id: ring

    property real value: 0
    property real thickness: 3.5
    property color color: "white"
    property color trackColor: Qt.rgba(1, 1, 1, 0.16)
    readonly property real target: Math.max(0, Math.min(1, value))
    property real shownValue: 0

    // Only steps that can be seen glide: a countdown moves the arc's end by a
    // fraction of a pixel each second.
    onTargetChanged: {
        glide.stop()
        if (Math.abs(target - shownValue) * Math.PI * width < 1)
            shownValue = target
        else {
            // Not a binding: it would still hold the last target here.
            glide.to = target
            glide.start()
        }
    }
    NumberAnimation { id: glide; target: ring; property: "shownValue"; duration: 180; easing.type: Easing.OutCubic }

    implicitWidth: 28
    implicitHeight: 28

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: ring.thickness
            strokeColor: ring.trackColor
            fillColor: "transparent"
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: (ring.width - ring.thickness) / 2; radiusY: radiusX
                startAngle: 0; sweepAngle: 360
            }
        }
        ShapePath {
            strokeWidth: ring.shownValue > 0.002 ? ring.thickness : -1
            strokeColor: ring.color
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: (ring.width - ring.thickness) / 2; radiusY: radiusX
                startAngle: -90; sweepAngle: 360 * ring.shownValue
            }
        }
    }
}
