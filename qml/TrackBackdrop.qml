import QtQuick

// Layered Matugen tint for the island: a vertical wash from the track's
// primary tone into the surface, plus a soft tertiary glow on the right edge.
Item {
    id: backdrop

    property real radius: 0
    property color surface: "#141318"
    property color surfaceLow: "#0f0d13"
    property color primary: "#cabeff"
    property color secondary: "#c9c3dc"
    property color tertiary: "#edb8cc"

    function tint(base, accent, amount) {
        return Qt.tint(base, Qt.rgba(accent.r, accent.g, accent.b, amount))
    }

    Rectangle {
        anchors.fill: parent
        radius: backdrop.radius
        antialiasing: true
        gradient: Gradient {
            GradientStop { position: 0.0; color: backdrop.tint(backdrop.surface, backdrop.primary, 0.26) }
            GradientStop { position: 0.55; color: backdrop.tint(backdrop.surfaceLow, backdrop.secondary, 0.14) }
            GradientStop { position: 1.0; color: backdrop.tint(backdrop.surfaceLow, backdrop.primary, 0.04) }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: backdrop.radius
        antialiasing: true
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(backdrop.primary.r, backdrop.primary.g, backdrop.primary.b, 0.07) }
            GradientStop { position: 0.45; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(backdrop.tertiary.r, backdrop.tertiary.g, backdrop.tertiary.b, 0.11) }
        }
    }
}
