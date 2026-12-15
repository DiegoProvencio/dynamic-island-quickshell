import QtQuick

// What floats apart from the island is made of, the same as the island: glass,
// the wallpaper's surface, or (`solid`) the notch's colour. Goes behind their
// content and fills its parent.
Item {
    id: bubble

    required property var shell
    property real radius: height / 2
    property bool solid: shell.notch

    anchors.fill: parent

    // Glass would let its shadow through.
    SoftShadow {
        anchors.fill: parent
        visible: bubble.solid || bubble.shell.glassOpacity >= 0.9
        radius: bubble.radius
    }
    Rectangle {
        anchors.fill: parent
        radius: bubble.radius
        antialiasing: true
        color: bubble.solid ? bubble.shell.notchColor
            : bubble.shell.tideTheme
            ? Qt.rgba(bubble.shell.tidePanel.r, bubble.shell.tidePanel.g, bubble.shell.tidePanel.b, bubble.shell.glassOpacity)
            : bubble.shell.themeSurfaceLow

        // The card's sheen.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            visible: !bubble.solid
            radius: Math.max(0, parent.radius - 1)
            antialiasing: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: bubble.shell.tideTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(bubble.shell.themeOnSurface.r, bubble.shell.themeOnSurface.g, bubble.shell.themeOnSurface.b, 0.07) }
                GradientStop { position: 0.45; color: bubble.shell.tideTheme ? Qt.rgba(1, 1, 1, 0.015) : "transparent" }
                GradientStop { position: 1.0; color: bubble.shell.tideTheme ? Qt.rgba(0, 0, 0, 0.05) : "transparent" }
            }
        }
        GlassRim {
            anchors.fill: parent
            radius: bubble.radius
            visible: bubble.shell.tideTheme
        }
        Rectangle {
            anchors.fill: parent
            radius: bubble.radius
            visible: !bubble.shell.tideTheme
            color: "transparent"
            antialiasing: true
            border.width: 1
            border.color: Qt.rgba(bubble.shell.themeOnSurface.r, bubble.shell.themeOnSurface.g, bubble.shell.themeOnSurface.b, 0.09)
        }
    }
}
