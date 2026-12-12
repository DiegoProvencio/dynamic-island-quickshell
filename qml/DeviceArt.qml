import QtQuick
import QtQuick.Shapes

// Headphones or a speaker, in the same glass as the earbuds (see EarbudArt):
// filled up to the charge of the device. `height` sets the size.
Item {
    id: art

    required property var shell
    // "headphones" or "speaker".
    property string kind: "headphones"
    // 0–100, negative when unknown (an empty glass).
    property real level: -1

    readonly property bool speaker: kind === "speaker"
    readonly property size box: speaker ? Qt.size(76, 104) : Qt.size(108, 104)
    readonly property color ink: shell.themeOnSurface
    readonly property color charge: shell.chargeColorFor(level, false)
    readonly property real fill: Math.max(0, Math.min(1, surface / 100))
    property real surface: Math.max(0, level)
    Behavior on surface { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
    // Where the charge goes from, to its top.
    readonly property real low: speaker ? 99 : 99
    readonly property real high: speaker ? 5 : 49
    readonly property string body: speaker
        ? "M20 4H56C65 4 72 11 72 20V84C72 93 65 100 56 100H20C11 100 4 93 4 84V20C4 11 11 4 20 4Z"
        : "M16 49H24C28.4 49 32 52.6 32 57V91C32 95.4 28.4 99 24 99H21C11.6 99 4 91.4 4 82V64C4 55 8 49 16 49ZM92 49H84C79.6 49 76 52.6 76 57V91C76 95.4 79.6 99 84 99H87C96.4 99 104 91.4 104 82V64C104 55 100 49 92 49Z"

    implicitHeight: 104
    width: height * box.width / box.height

    function tint(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    Shape {
        width: art.box.width
        height: art.box.height
        transform: Scale { xScale: art.height / art.box.height; yScale: xScale }
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        // The band over the head.
        ShapePath {
            strokeWidth: art.speaker ? -1 : 7
            strokeColor: art.tint(art.ink, 0.2)
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg { path: art.speaker ? "" : "M13 52V45C13 22 30 8 54 8C78 8 95 22 95 45V52" }
        }
        ShapePath {
            strokeWidth: art.speaker ? -1 : 2
            strokeColor: Qt.rgba(1, 1, 1, 0.36)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: art.speaker ? "" : "M15.5 36C19 20 33 10.5 51 10" }
        }
        // The glass and what it holds.
        ShapePath {
            strokeWidth: 1.4
            strokeColor: art.tint(art.ink, 0.24)
            fillGradient: LinearGradient {
                x1: 0; y1: art.low
                x2: 0; y2: art.high
                GradientStop { position: 0; color: art.fill > 0 ? Qt.darker(art.charge, 1.28) : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.max(0, art.fill - 0.035); color: art.fill > 0 ? art.charge : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.max(0.0001, art.fill - 0.006); color: art.fill > 0 ? Qt.lighter(art.charge, 1.2) : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.min(1, art.fill + 0.006); color: art.tint(art.ink, 0.07) }
                GradientStop { position: 1; color: art.tint(art.ink, 0.17) }
            }
            PathSvg { path: art.body }
        }
        // Roundness: the side away from the light.
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: art.box.width; y2: 0
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.45; color: Qt.rgba(0, 0, 0, 0.02) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.3) }
            }
            PathSvg { path: art.body }
        }
        // Reflections.
        ShapePath {
            strokeWidth: 2.6
            strokeColor: Qt.rgba(1, 1, 1, 0.45)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: art.speaker ? "M10.5 34V21C10.5 15 15 10.5 21 10.5" : "M10 80V66C10 60.5 12 57 15.5 55.5" }
        }
        // The cones of a speaker, or the cushions of the headphones.
        ShapePath {
            strokeWidth: art.speaker ? 2.4 : 3.4
            strokeColor: Qt.rgba(0, 0, 0, 0.3)
            fillColor: art.speaker ? Qt.rgba(0, 0, 0, 0.14) : "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg {
                path: art.speaker
                    ? "M38 42a20 20 0 1 1 0 40a20 20 0 1 1 0-40zM38 16a8 8 0 1 1 0 16a8 8 0 1 1 0-16z"
                    : "M26.5 58V90M81.5 58V90"
            }
        }
    }
}
