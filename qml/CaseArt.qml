import QtQuick
import QtQuick.Shapes

// The earbuds' case, in the same glass as them (see EarbudArt): its body fills
// up to its charge and its lid opens. What is put inside (`content`) is drawn
// between the back and the front, so a bud can go in. `height` sets the size.
Item {
    id: art

    required property var shell
    // 0–100, negative when unknown (an empty glass).
    property real level: -1
    property bool charging: false
    // How far the lid is open, 0 to 1.
    property real lid: 0
    // Opacity of the case alone.
    property real presence: 1
    default property alias content: inside.data

    readonly property size box: Qt.size(104, 80)
    readonly property real unit: height / box.height
    // Where the opening is, from the top.
    readonly property real rim: 33 * unit
    readonly property color ink: shell.themeOnSurface
    readonly property color charge: shell.chargeColorFor(level, charging)
    readonly property real fill: Math.max(0, Math.min(1, surface / 100))
    property real surface: Math.max(0, level)
    Behavior on surface { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
    // Where the light of a charging case is, from the bottom (0) to the top.
    property real glint: 0
    // Only as it starts charging (see EarbudArt).
    property bool ready: false
    Component.onCompleted: ready = true
    readonly property bool lightable: charging && visible && presence > 0
    onChargingChanged: if (ready && charging && visible && presence > 0) light.restart()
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

    // Seen from the front, a lid hinged at the back rises as it turns and its
    // own face narrows until only the inside is left.
    readonly property real turned: lid * Math.PI / 2
    // How much taller its inside is seen than its face.
    readonly property real depth: 1.3
    readonly property string body: "M3.4 32C20 34.8 84 34.8 100.6 32C100.9 34 101 36 101 38C101 61 88 76 68 76H36C16 76 3 61 3 38C3 36 3.1 34 3.4 32Z"

    implicitHeight: 80
    width: height * box.width / box.height

    function tint(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    // ── Back: the inside of the lid and of the case ─────────────────────────
    Shape {
        visible: art.lid > 0
        opacity: art.presence
        width: art.box.width
        height: art.box.height
        transform: [
            Scale { origin.y: 32; yScale: art.depth * Math.sin(art.turned) },
            Scale { xScale: art.unit; yScale: art.unit }
        ]
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        ShapePath {
            strokeWidth: 1.4
            strokeColor: art.tint(art.ink, 0.26)
            fillGradient: LinearGradient {
                x1: 0; y1: 4
                x2: 0; y2: 32
                GradientStop { position: 0; color: art.tint(art.ink, 0.2) }
                GradientStop { position: 1; color: art.tint(art.ink, 0.08) }
            }
            PathSvg { path: "M3.4 32C5.5 15 17.5 4 36 4H68C86.5 4 98.5 15 100.6 32Z" }
        }
        // The lining.
        ShapePath {
            strokeWidth: 1
            strokeColor: art.tint(art.ink, 0.1)
            fillColor: Qt.rgba(0, 0, 0, 0.42)
            PathSvg { path: "M10 32C12 19 21.5 10 37 10H67C82.5 10 92 19 94 32Z" }
        }
    }

    Item {
        id: inside
        anchors.fill: parent
    }

    // ── Front ───────────────────────────────────────────────────────────────
    Shape {
        opacity: art.presence
        visible: art.presence > 0
        width: art.box.width
        height: art.box.height
        transform: Scale { xScale: art.unit; yScale: art.unit }
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        // The glass and what it holds.
        ShapePath {
            strokeWidth: 1.4
            strokeColor: art.tint(art.ink, 0.24)
            fillGradient: LinearGradient {
                x1: 0; y1: 76
                x2: 0; y2: 33
                GradientStop { position: 0; color: art.fill > 0 ? Qt.darker(art.charge, 1.28) : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.max(0, art.fill - 0.05); color: art.fill > 0 ? art.charge : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.max(0.0001, art.fill - 0.01); color: art.fill > 0 ? Qt.lighter(art.charge, 1.2) : art.tint(art.ink, 0.06) }
                GradientStop { position: Math.min(1, art.fill + 0.01); color: art.tint(art.ink, 0.1) }
                GradientStop { position: 1; color: art.tint(art.ink, 0.16) }
            }
            PathSvg { path: art.body }
        }
        // Light climbing through it while it charges.
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 76
                x2: 0; y2: 33
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: Math.max(0, art.glint * art.fill - 0.2); color: "transparent" }
                GradientStop { position: Math.min(art.fill, art.glint * art.fill); color: Qt.rgba(1, 1, 1, light.running && art.glint < 1 ? 0.42 : 0) }
                GradientStop { position: Math.min(1, Math.min(art.fill, art.glint * art.fill + 0.05)); color: "transparent" }
                GradientStop { position: 1; color: "transparent" }
            }
            PathSvg { path: art.body }
        }
        // Roundness, the light on its rim and the one that tells its charge.
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 33
                x2: 0; y2: 76
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.4; color: Qt.rgba(0, 0, 0, 0.03) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.3) }
            }
            PathSvg { path: art.body }
        }
        ShapePath {
            strokeWidth: 1.5
            strokeColor: Qt.rgba(1, 1, 1, 0.34)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M5 33.6C20 36.2 84 36.2 99 33.6" }
        }
        ShapePath {
            strokeWidth: 3.6
            strokeColor: art.level < 0 ? Qt.rgba(0, 0, 0, 0.3) : art.shell.batteryColorFor(art.level)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M52 46V46.1" }
        }
    }
    // The face of the lid.
    Shape {
        visible: art.lid < 1 && art.presence > 0
        opacity: art.presence
        width: art.box.width
        height: art.box.height
        transform: [
            Scale { origin.y: 32; yScale: Math.cos(art.turned) },
            Translate { y: -28 * art.depth * Math.sin(art.turned) },
            Scale { xScale: art.unit; yScale: art.unit }
        ]
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        ShapePath {
            strokeWidth: 1.4
            strokeColor: art.tint(art.ink, 0.24)
            fillGradient: LinearGradient {
                x1: 0; y1: 4
                x2: 0; y2: 32
                GradientStop { position: 0; color: art.tint(art.ink, 0.22) }
                GradientStop { position: 1; color: art.tint(art.ink, 0.1) }
            }
            PathSvg { path: "M3.4 32C5.5 15 17.5 4 36 4H68C86.5 4 98.5 15 100.6 32C84 34.6 20 34.6 3.4 32Z" }
        }
        ShapePath {
            strokeWidth: 2.6
            strokeColor: Qt.rgba(1, 1, 1, 0.5)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M14.5 22C19 15 27 10.5 38 10.5" }
        }
    }
}
