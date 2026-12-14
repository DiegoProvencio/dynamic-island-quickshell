import QtQuick
import "tokens.js" as Tokens

// The countdown, in a pill of its own to the left of the compact island. It
// has no logic: the time is the TimerController's, and its place and width
// come from the one spring that moves the card (`timerSlot` in EarbudIsland).
// When the pointer comes to it, it widens and its buttons join in.
Item {
    id: pill

    required property var shell

    // Whether it has a place now: not with a panel open, nor in full screen.
    readonly property bool wanted: shell.timerActive && !shell.expanded && !shell.fullscreenApp
    // The width it asks for, snapped like the card's.
    readonly property real fullWidth: shell.snap(open ? Tokens.bubble.start + readout.width + Tokens.bubble.gap + buttons.width + Tokens.bubble.buttonsEnd
        : Tokens.bubble.start + readout.width + Tokens.bubble.end)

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
    readonly property real radius: shell.notch ? Math.min(shell.compactRadius, height * 0.4) : height / 2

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

    // Only the opaque surface casts a shadow, as with the card.
    SoftShadow {
        anchors.fill: parent
        visible: pill.shell.glassOpacity >= 0.9
        radius: surface.radius
    }

    NotchSurface {
        visible: pill.shell.notch
        radius: pill.radius
        ear: pill.shell.earFor(pill.radius)
        fill: pill.shell.notchColor
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        radius: pill.radius
        antialiasing: true
        clip: true
        color: pill.shell.notch ? "transparent" : pill.shell.tideTheme
            ? Qt.rgba(pill.shell.tidePanel.r, pill.shell.tidePanel.g, pill.shell.tidePanel.b, pill.shell.glassOpacity)
            : pill.shell.themeSurfaceLow

        // As on the card: left opens its panel (the control centre, where the
        // timer lives), as does right, middle plays or pauses, the wheel is the
        // volume. Without hover effects the first click widens it.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    pill.shell.secondaryAction()
                else if (mouse.button === Qt.MiddleButton)
                    pill.shell.togglePlayback()
                else if (pill.shell.config.hoverEffects === false && !pill.open)
                    pill.open = pill.wanted
                else if (pill.wanted)
                    pill.shell.openPanel("control")
            }
            onWheel: wheel => {
                if (wheel.angleDelta.y !== 0)
                    pill.shell.changeVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
            }
        }

        // The card's sheen.
        Rectangle {
            visible: !pill.shell.notch
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            antialiasing: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: pill.shell.tideTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(pill.shell.themeOnSurface.r, pill.shell.themeOnSurface.g, pill.shell.themeOnSurface.b, 0.07) }
                GradientStop { position: 0.45; color: pill.shell.tideTheme ? Qt.rgba(1, 1, 1, 0.015) : "transparent" }
                GradientStop { position: 1.0; color: pill.shell.tideTheme ? Qt.rgba(0, 0, 0, 0.05) : "transparent" }
            }
        }

        Item {
            anchors.fill: parent
            // Gone before the pill is too narrow for it.
            opacity: Math.max(0, Math.min(1, 2 * (pill.width - Tokens.bubble.start) / Tokens.bubble.ring - 1))

            TimerReadout {
                id: readout
                shell: pill.shell
                size: Tokens.bubble.ring
                room: pill.width - Tokens.bubble.start
                x: Tokens.bubble.start
                anchors.verticalCenter: parent.verticalCenter
            }
            Row {
                id: buttons
                anchors.right: parent.right
                anchors.rightMargin: Tokens.bubble.buttonsEnd
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                enabled: pill.open
                opacity: pill.open ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }

                Chip {
                    shell: pill.shell
                    anchors.verticalCenter: parent.verticalCenter
                    width: 38; height: 26
                    text: "+5"
                    label: pill.shell.tr("Add five minutes")
                    onClicked: pill.shell.extendTimer(300)
                }
                IslandButton {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30; height: 30
                    icon: pill.shell.timerPaused ? "play" : "pause"
                    iconSize: 17
                    label: pill.shell.timerPaused ? pill.shell.tr("Resume the timer") : pill.shell.tr("Pause the timer")
                    foreground: pill.shell.themeOnSurface
                    onClicked: pill.shell.toggleTimer()
                }
                IslandButton {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30; height: 30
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

        GlassRim {
            anchors.fill: parent
            radius: surface.radius
            visible: pill.shell.tideTheme && !pill.shell.notch
        }
        Rectangle {
            anchors.fill: parent
            radius: surface.radius
            visible: !pill.shell.tideTheme && !pill.shell.notch
            color: "transparent"
            antialiasing: true
            border.width: 1
            border.color: Qt.rgba(pill.shell.themeOnSurface.r, pill.shell.themeOnSurface.g, pill.shell.themeOnSurface.b, 0.09)
        }
    }
}
