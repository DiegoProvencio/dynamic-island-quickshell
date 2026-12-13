pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// A timer readout beside the island, outside the card's morphing content.
Item {
    id: pill
    required property var shell
    property real slot: 0
    property bool hovered: false
    property bool expanded: false
    readonly property real gap: Math.round(Tokens.bubble.gap * shell.qtScale) / shell.qtScale
    readonly property real slotWidth: readout.width + (expanded ? 98 : 16) + gap
    readonly property real radius: height / 2
    width: Math.max(0, slot - gap)
    height: Math.min(shell.compactHeight, width)
    opacity: width > 0 ? 1 : 0

    Rectangle {
        anchors.fill: parent
        radius: pill.radius
        color: pill.shell.themeSurfaceLow
        border.width: 1
        border.color: Qt.rgba(pill.shell.themeOnSurface.r, pill.shell.themeOnSurface.g, pill.shell.themeOnSurface.b, 0.12)
    }
    TimerReadout {
        id: readout
        shell: pill.shell
        size: Tokens.bubble.ring
        anchors.left: parent.left
        anchors.leftMargin: pill.expanded ? 12 : Math.max(4, (parent.width - width) / 2)
        anchors.verticalCenter: parent.verticalCenter
    }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 5
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        visible: pill.expanded
        z: 2
        IslandButton { width: 30; height: 30; icon: "plus"; iconSize: 15; label: pill.shell.tr("Add five minutes"); onClicked: pill.shell.extendTimer(300) }
        IslandButton { width: 30; height: 30; icon: pill.shell.timerPaused ? "play" : "pause"; iconSize: 16; label: pill.shell.timerPaused ? pill.shell.tr("Resume the timer") : pill.shell.tr("Pause the timer"); onClicked: pill.shell.toggleTimer() }
        IslandButton { width: 30; height: 30; icon: "close"; iconSize: 15; label: pill.shell.tr("Cancel the timer"); onClicked: pill.shell.cancelTimer() }
    }
    HoverHandler {
        onHoveredChanged: {
            pill.hovered = hovered
            if (hovered && pill.shell.config.hoverEffects !== false) openDelay.restart()
            else { openDelay.stop(); pill.shell.timerPillOpen = false }
        }
    }
    Timer { id: openDelay; interval: 140; onTriggered: if (pill.hovered) pill.shell.timerPillOpen = true }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        z: 1
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton && pill.shell.config.hoverEffects === false && !pill.expanded) pill.shell.timerPillOpen = true
            else if (mouse.button === Qt.LeftButton) pill.shell.primaryAction()
            else if (mouse.button === Qt.RightButton) pill.shell.collapseIsland()
            else pill.shell.togglePlayback()
        }
        onWheel: wheel => pill.shell.changeVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
    }
}
