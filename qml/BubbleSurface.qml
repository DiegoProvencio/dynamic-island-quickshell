import QtQuick

// What the small pills beside the island are made of, the same as the island:
// glass, the wallpaper's surface, or a notch of their own. Goes behind their
// content and fills its parent, or goes on (`under`) beneath the island.
Item {
    id: bubble

    required property var shell
    readonly property real radius: shell.notch ? Math.min(shell.compactRadius, height * 0.4) : height / 2

    property real under: 0
    // Less of it when the island's own shadow is also this one's.
    property real shade: 1

    anchors.fill: parent
    anchors.rightMargin: -under

    // Glass would let its shadow through.
    SoftShadow {
        anchors.fill: parent
        visible: opacity > 0 && (bubble.shell.notch || bubble.shell.glassOpacity >= 0.9)
        opacity: bubble.shade
        radius: bubble.radius
    }
    NotchSurface {
        visible: bubble.shell.notch
        radius: bubble.radius
        ear: bubble.shell.earFor(bubble.radius)
        fill: bubble.shell.notchColor
    }
    Rectangle {
        anchors.fill: parent
        visible: !bubble.shell.notch
        radius: bubble.radius
        antialiasing: true
        color: bubble.shell.tideTheme
            ? Qt.rgba(bubble.shell.tidePanel.r, bubble.shell.tidePanel.g, bubble.shell.tidePanel.b, bubble.shell.glassOpacity)
            : bubble.shell.themeSurfaceLow

        // The card's sheen.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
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
