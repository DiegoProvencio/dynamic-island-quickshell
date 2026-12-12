import QtQuick
import QtQuick.Shapes
import "tokens.js" as Tokens

// One earbud as a glass piece filled up to its charge: the drawing is the
// battery. Vector, so it is as sharp in the pill as in the panel; `height`
// sets the size. CaseArt draws their case.
Item {
    id: art

    required property var shell
    // "left" or "right".
    property string part: "left"
    // 0–100, negative when unknown (an empty glass).
    property real level: -1
    property bool charging: false
    // Fills up from empty when it appears, instead of appearing full.
    property bool pour: false

    // The charging light climbs through it (not while it is put away, where it
    // would not be seen).
    property bool lit: true

    readonly property size box: Qt.size(66, 104)
    readonly property color ink: shell.themeOnSurface
    readonly property color charge: shell.chargeColorFor(level, charging)
    // What is drawn: follows `level` like a liquid finding its height.
    property real surface: pour ? 0 : Math.max(0, level)
    readonly property real fill: Math.max(0, Math.min(1, surface / 100))
    // Where the light of a charging piece is, from the bottom (0) to the top.
    property real glint: 0

    readonly property string body: "M27 4C40.5 4 51 14.5 51 28C51 39 44 47.5 34.5 50.6C32 51.4 31 53 31 55.6V90C31 95.8 26.8 100 21.5 100C16.2 100 12 95.8 12 90V48.6C6.6 43.8 3 36.4 3 28C3 14.5 13.5 4 27 4Z"

    implicitHeight: 104
    implicitWidth: height * box.width / box.height
    width: implicitWidth

    onLevelChanged: if (!pour || ready) surface = Math.max(0, level)
    property bool ready: false
    Component.onCompleted: {
        ready = true
        surface = Math.max(0, level)
    }
    Behavior on surface {
        enabled: art.ready
        NumberAnimation { duration: 900; easing.type: Easing.OutCubic }
    }
    // Only as it starts charging, twice, and not each time the view comes back:
    // every frame of it draws the shapes anew, and the green already says it.
    readonly property bool lightable: lit && charging && visible
    // (`lightable` has not followed yet in here.)
    onChargingChanged: if (ready && charging && lit && visible) light.restart()
    onLightableChanged: if (!lightable) light.stop()
    NumberAnimation {
        id: light
        target: art
        property: "glint"
        loops: 2
        from: 0; to: 1.3
        duration: 2200
        easing.type: Easing.InOutSine
    }

    function tint(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    Shape {
        id: shape
        width: art.box.width
        height: art.box.height
        // The right one is the left one in a mirror.
        transform: [
            Scale { xScale: art.part === "right" ? -1 : 1; origin.x: art.box.width / 2 },
            Scale { xScale: art.height / art.box.height; yScale: xScale }
        ]
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        // Silicone tip, behind the body.
        ShapePath {
            strokeWidth: 1.2
            strokeColor: art.tint(art.ink, 0.2)
            fillGradient: LinearGradient {
                x1: 46; y1: 0
                x2: 64; y2: 0
                GradientStop { position: 0; color: art.tint(art.ink, 0.1) }
                GradientStop { position: 1; color: art.tint(art.ink, 0.32) }
            }
            PathSvg { path: "M44 20C50 19.5 53 15.5 57 16.5C62 17.8 65 24.5 64.6 32.5C64.2 40.5 60.2 46.4 55 46.6C51.2 46.7 49.5 43 44 43.5Z" }
        }
        // The glass and what it holds.
        ShapePath {
            strokeWidth: 1.4
            strokeColor: art.tint(art.ink, 0.24)
            fillGradient: LinearGradient {
                x1: 0; y1: art.box.height - 4
                x2: 0; y2: 4
                GradientStop { position: 0; color: art.fill > 0 ? Qt.darker(art.charge, 1.28) : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.max(0, art.fill - 0.035); color: art.fill > 0 ? art.charge : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.max(0.0001, art.fill - 0.006); color: art.fill > 0 ? Qt.lighter(art.charge, 1.2) : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.min(1, art.fill + 0.006); color: art.tint(art.ink, 0.07) }
                GradientStop { position: 1; color: art.tint(art.ink, 0.17) }
            }
            PathSvg { path: art.body }
        }
        // Light climbing through it while it charges.
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: art.box.height - 4
                x2: 0; y2: 4
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: Math.max(0, art.glint * art.fill - 0.16); color: "transparent" }
                GradientStop { position: Math.min(art.fill, art.glint * art.fill); color: Qt.rgba(1, 1, 1, light.running && art.glint < 1 ? 0.42 : 0) }
                GradientStop { position: Math.min(1, Math.min(art.fill, art.glint * art.fill + 0.05)); color: "transparent" }
                GradientStop { position: 1; color: "transparent" }
            }
            PathSvg { path: art.body }
        }
        // Roundness: the side away from the light.
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: 52; y2: 0
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0) }
                GradientStop { position: 0.45; color: Qt.rgba(0, 0, 0, 0.02) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.3) }
            }
            PathSvg { path: art.body }
        }
        // Reflections.
        ShapePath {
            strokeWidth: 2.6
            strokeColor: Qt.rgba(1, 1, 1, 0.5)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M9.5 27C9.8 18 16 11 24.5 10" }
        }
        ShapePath {
            strokeWidth: 2.2
            strokeColor: Qt.rgba(1, 1, 1, 0.3)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M16.8 56V84" }
        }
        // Its grille and touch groove.
        ShapePath {
            strokeWidth: 3.2
            strokeColor: Qt.rgba(0, 0, 0, 0.34)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M33 18.5L39.5 23.5" }
        }
        ShapePath {
            strokeWidth: 2.4
            strokeColor: Qt.rgba(0, 0, 0, 0.2)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M25.6 60V72" }
        }
    }
}
