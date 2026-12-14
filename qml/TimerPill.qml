import QtQuick
import "tokens.js" as Tokens

// The countdown, in a pill of its own to the left of the compact island: a ring
// with the minutes left. It has no logic: the time is the TimerController's, and its place and width
// come from the one spring that moves the card (`timerSlot` in EarbudIsland).
// When the pointer comes to it, it widens: the whole time, that pauses it when
// pressed, a dial of minutes to add and a button to cancel it. Of a notch
// it is one more stretch: its surface goes on beneath the island's.
Item {
    id: pill

    required property var shell

    // Whether it has a place now: not with a panel open, nor in full screen.
    readonly property bool wanted: shell.timerActive && !shell.expanded && !shell.fullscreenApp
    // The width it asks for, snapped like the card's.
    readonly property real fullWidth: shell.snap(open ? openWidth : closedWidth)
    readonly property real closedWidth: 2 * Tokens.bubble.side + Tokens.bubble.ring
    readonly property real openWidth: timeOpen + readout.width + Tokens.bubble.gap + 4 + cancel.width + Tokens.bubble.buttonsEnd
    // It widens to both sides of the time, that so stays under the pointer:
    // the dial at its left, and at its right what cancels it.
    readonly property real timeOpen: Tokens.bubble.buttonsEnd + dial.width + Tokens.bubble.gap
    readonly property real widened: Math.max(0, Math.min(1, (width - closedWidth) / (openWidth - closedWidth)))

    // What a press on the time takes: all the pill while there is nothing else
    // in its place.
    function onTime(x) {
        return !open || widened < 0.95 || x >= readout.x - Tokens.bubble.gap / 2 && x <= readout.x + readout.width + Tokens.bubble.gap
    }

    // It opens only for a pointer that comes to it once it is in place: one
    // that was already there had just pressed something else, and its next
    // click would land on a button.
    property bool open: false
    property bool settled: false
    function settle() { settled = wanted }
    onWantedChanged: {
        if (wanted)
            return
        settled = false
        open = false
        openDelay.stop()
    }

    visible: width > 0 && opacity > 0

    HoverHandler {
        onHoveredChanged: {
            if (!hovered) {
                openDelay.stop()
                pill.open = false
            } else if (pill.settled && pill.shell.config.hoverEffects !== false) {
                openDelay.restart()
            }
        }
    }
    Timer {
        id: openDelay
        interval: Tokens.time.quick
        onTriggered: pill.open = pill.wanted
    }

    BubbleSurface {
        shell: pill.shell
        under: pill.shell.timerJoin * pill.shell.compactHeight
        shade: 1 - pill.shell.timerJoin
    }

    Item {
        anchors.fill: parent
        clip: true

        // Left on the time pauses it and starts it again; a double click does
        // it once. Right opens its panel (the control centre, where the timer
        // lives), middle plays or pauses the music, the wheel is the volume, or
        // turns the dial once that is out. Without hover effects the first
        // click widens it.
        MouseArea {
            id: area
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            hoverEnabled: true
            cursorShape: offers ? Qt.PointingHandCursor : Qt.ArrowCursor
            readonly property bool offers: containsMouse && pill.onTime(mouseX)
            property double pressedAt: 0
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    pill.shell.secondaryAction()
                } else if (mouse.button === Qt.MiddleButton) {
                    pill.shell.togglePlayback()
                } else if (pill.wanted && Date.now() - pressedAt > 400) {
                    pressedAt = Date.now()
                    if (pill.shell.config.hoverEffects === false && !pill.open)
                        pill.open = true
                    else if (pill.onTime(mouse.x))
                        pill.shell.toggleTimer()
                }
            }
            onWheel: wheel => {
                if (pill.open)
                    dial.roll(wheel.angleDelta.y)
                else if (wheel.angleDelta.y !== 0)
                    pill.shell.changeVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
            }
        }

        Item {
            anchors.fill: parent
            // Gone before the pill is too narrow for it.
            opacity: Math.max(0, Math.min(1, 2 * (pill.width - Tokens.bubble.side) / Tokens.bubble.ring - 1))

            // Round the ring, as far from it at every side.
            Rectangle {
                x: readout.x - (height - Tokens.bubble.ring) / 2
                width: readout.x + readout.width + Tokens.bubble.gap - x
                height: dial.height
                radius: height / 2
                antialiasing: true
                anchors.verticalCenter: parent.verticalCenter
                color: pill.shell.themeOnSurface
                opacity: !area.offers || !pill.open ? 0 : area.pressed ? 0.2 : 0.11
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }

                Accessible.role: Accessible.Button
                Accessible.name: pill.shell.timerPaused ? pill.shell.tr("Resume the timer") : pill.shell.tr("Pause the timer")
                Accessible.onPressAction: pill.shell.toggleTimer()
            }
            TimerReadout {
                id: readout
                shell: pill.shell
                offers: area.offers
                size: Tokens.bubble.ring
                room: pill.width - x
                alone: Math.max(0, 1 - 3 * pill.widened)
                x: Tokens.bubble.side + (pill.timeOpen - Tokens.bubble.side) * pill.widened
                anchors.verticalCenter: parent.verticalCenter
            }
            // Where the island begins, when they are one.
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: Tokens.text.title
                visible: opacity > 0
                opacity: 0.16 * pill.shell.timerJoin
                color: pill.shell.themeOnSurface
            }
            Item {
                anchors.fill: parent
                enabled: pill.open
                opacity: pill.open ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }

                StepDial {
                    id: dial
                    shell: pill.shell
                    anchors.verticalCenter: parent.verticalCenter
                    // Before the time, wherever that is on its way.
                    x: readout.x - Tokens.bubble.gap - width
                    onPicked: minutes => pill.shell.extendTimer(60 * minutes)
                }
                IslandButton {
                    id: cancel
                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.bubble.buttonsEnd
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30; height: 30
                    // It goes over the time as the pill widens: until it is past
                    // it, neither seen nor in the way of the pointer.
                    enabled: opacity > 0.9
                    opacity: Math.max(0, Math.min(1, (x - readout.x - readout.width) / Tokens.bubble.gap))
                    icon: "close"
                    iconSize: 16
                    label: pill.shell.tr("Cancel the timer")
                    foreground: pill.shell.themeOnSurface
                    onClicked: {
                        // The card comes under the pointer: a second click is not for it.
                        pill.shell.strayClickAt = Date.now()
                        pill.shell.cancelTimer()
                    }
                }
            }
        }
    }
}
