import QtQuick
import "tokens.js" as Tokens

// The countdown, in a pill of its own that floats to the left of the island: at
// rest, the icon of a timer. It has no logic: the time is the
// TimerController's, and its place SatelliteWindow's.
// When the pointer comes to it, it unrolls to the left and the icon, that does
// not move, becomes the ring of the time left; a press on it or on the time
// pauses it. Beyond, the dial of minutes to add and what cancels it.
Satellite {
    id: pill

    // Not with a panel open, nor in full screen. The cut is not for it.
    readonly property bool wanted: shell.timerActive && !shell.expanded && !shell.fullscreenApp
        && (shell.shown || shell.disconnecting || shell.reviving)
    readonly property real inset: Tokens.satellite.inset
    readonly property real inner: height - 2 * inset

    open: wanted
    unrolled: reached
    fullWidth: shell.snap(inset + cancel.width + dial.width + plate.width + inset)
    transformOrigin: Item.Right

    // Under the pointer, or opened by a press where hovering does nothing.
    property bool reached: false
    onWantedChanged: if (!wanted) { openDelay.stop(); reached = false }

    HoverHandler {
        onHoveredChanged: {
            openDelay.stop()
            foldDelay.stop()
            if (!hovered)
                foldDelay.restart()
            else if (pill.shell.config.hoverEffects !== false)
                openDelay.restart()
        }
    }
    // One that only passes by does not open it, nor folds it by slipping out.
    Timer { id: openDelay; interval: Tokens.time.quick; onTriggered: pill.reached = pill.wanted }
    Timer { id: foldDelay; interval: Tokens.time.linger; onTriggered: pill.reached = false }

    // Left on the time pauses it and starts it again; a double click does it
    // once. Right opens its panel (the control centre, where the timer lives),
    // middle plays or pauses the music, the wheel is the volume, or turns the
    // dial once that is out. Without hover effects the first click opens it.
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: pill.wanted
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        hoverEnabled: true
        readonly property bool offers: containsMouse && (!pill.reached || mouseX >= plate.x)
        cursorShape: offers ? Qt.PointingHandCursor : Qt.ArrowCursor
        property double pressedAt: 0
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                pill.shell.secondaryAction()
            } else if (mouse.button === Qt.MiddleButton) {
                pill.shell.togglePlayback()
            } else if (Date.now() - pressedAt > 400) {
                pressedAt = Date.now()
                if (pill.shell.config.hoverEffects === false && !pill.reached)
                    pill.reached = true
                else if (offers)
                    pill.shell.toggleTimer()
            }
        }
        onWheel: wheel => {
            if (pill.reached)
                dial.roll(wheel.angleDelta.y)
            else if (wheel.angleDelta.y !== 0)
                pill.shell.changeVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
        }
    }

    // Everything keeps its distance to the right end, that stays still: what is
    // further is uncovered as the pill unrolls.
    Rectangle {
        id: plate
        width: Tokens.satellite.text + readout.width + (inner - Tokens.satellite.ring) / 2
        height: pill.inner
        radius: height / 2
        antialiasing: true
        x: pill.width - pill.inset - width
        y: pill.inset
        readonly property real inner: pill.inner
        readonly property real ink: !area.offers || !pill.reached ? 0 : area.pressed ? 0.2 : 0.12
        color: Qt.rgba(pill.shell.themeOnSurface.r, pill.shell.themeOnSurface.g, pill.shell.themeOnSurface.b, ink)
        Behavior on color { ColorAnimation { duration: Tokens.time.quick } }

        Accessible.role: Accessible.Button
        Accessible.name: pill.shell.timerPaused ? pill.shell.tr("Resume the timer") : pill.shell.tr("Pause the timer")
        Accessible.onPressAction: pill.shell.toggleTimer()

        TimerReadout {
            id: readout
            shell: pill.shell
            x: Tokens.satellite.text
            anchors.verticalCenter: parent.verticalCenter
            mirrored: true
            folded: Math.max(0, 1 - 2.5 * pill.spread)
            offers: area.offers
            size: Tokens.satellite.ring
            textSize: Tokens.text.body + 1
        }
    }
    StepDial {
        id: dial
        shell: pill.shell
        plain: true
        enabled: pill.spread > 0.9
        height: pill.height
        x: plate.x - width
        opacity: Math.max(0, Math.min(1, 1 + x / Tokens.satellite.ring))
        onPicked: minutes => pill.shell.extendTimer(60 * minutes)
    }
    IslandButton {
        id: cancel
        enabled: pill.spread > 0.9
        width: pill.inner; height: pill.inner
        x: dial.x - width
        y: pill.inset
        opacity: Math.max(0, Math.min(1, 1 + (x - pill.inset) / Tokens.satellite.ring))
        icon: "close"
        iconSize: 14
        label: pill.shell.tr("Cancel the timer")
        foreground: pill.shell.themeOnSurface
        onClicked: pill.shell.cancelTimer()
    }
}
