import QtQuick
import Qt5Compat.GraphicalEffects

// Soft drop shadow: a wide ambient haze plus a tighter contact shadow.
Item {
    id: shadow

    property real radius: 0

    RectangularGlow {
        x: 0; y: 10
        width: parent.width; height: parent.height
        glowRadius: 22
        spread: 0
        cornerRadius: shadow.radius + glowRadius
        color: Qt.rgba(0, 0, 0, 0.34)
    }
    RectangularGlow {
        x: 0; y: 3
        width: parent.width; height: parent.height
        glowRadius: 6
        spread: 0.1
        cornerRadius: shadow.radius + glowRadius
        color: Qt.rgba(0, 0, 0, 0.42)
    }
}
