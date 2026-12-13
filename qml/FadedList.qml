pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects

// A list that fades out where there is more below, instead of being cut.
ListView {
    id: list

    property real fade: 30

    clip: true
    boundsBehavior: Flickable.StopAtBounds

    layer.enabled: visible && !atYEnd
    layer.effect: OpacityMask { maskSource: mask }

    Rectangle {
        id: mask
        parent: list
        width: list.width
        height: list.height
        visible: false
        gradient: Gradient {
            GradientStop { position: 1 - Math.min(1, list.fade / Math.max(1, list.height)); color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
