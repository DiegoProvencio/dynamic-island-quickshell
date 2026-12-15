import QtQuick
import "tokens.js" as Tokens

// The countdown, in a capsule that floats to the left of the island: the time
// on a plate that empties as it passes. It has no logic: the time is the
// TimerController's, and its place TimerWindow's.
// When the pointer comes to it, it grows to the left and a little down, always
// beside the island, and the plate stays under the pointer: a press on it
// pauses. Beyond, the dial of minutes to add and what cancels it.
Item {
    id: pill

    required property var shell

    // Not with a panel open, nor in full screen. The cut is not for it.
    readonly property bool wanted: shell.timerActive && !shell.expanded && !shell.fullscreenApp
        && (shell.shown || shell.disconnecting || shell.reviving)
    // 0 nothing, 1 there.
    property real presence: 0
    // 0 at rest, 1 with all it has.
    property real spread: reached && presence > 0.9 ? 1 : 0
    Behavior on spread { NumberAnimation { id: growing; duration: pill.reached ? Tokens.time.unroll : Tokens.time.unroll * 0.75; easing.type: Easing.OutQuint } }
    readonly property bool moving: arrival.running || growing.running || settle.running

    readonly property real openHeight: shell.timerHeight + Tokens.timer.growth
    function between(rest, open) { return rest + (open - rest) * spread }

    height: between(shell.timerHeight, openHeight)
    width: shell.snap(plate.width + 2 * inset + (dial.width + cancel.width + 2 * Tokens.timer.gap) * spread)
    readonly property real inset: Tokens.timer.inset

    visible: presence > 0
    opacity: Math.max(0, Math.min(1, 1.6 * presence))
    scale: 0.7 + 0.3 * presence
    transformOrigin: Item.Right

    // Under the pointer, or opened by a press where hovering does nothing.
    property bool reached: false
    onWantedChanged: {
        if (!wanted) {
            openDelay.stop()
            reached = false
        }
        arrival.stop()
        arrival.to = wanted ? 1 : 0
        arrival.duration = wanted ? Tokens.time.appear : Tokens.time.base
        arrival.easing.type = wanted ? Easing.OutBack : Easing.InCubic
        arrival.start()
    }
    Component.onCompleted: if (wanted) presence = 1
    NumberAnimation { id: arrival; target: pill; property: "presence"; easing.overshoot: 1.2 }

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

    BubbleSurface { shell: pill.shell }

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

    // ── The time ────────────────────────────────────────────────────────────
    // At the island's end, that stays still.
    Item {
        id: plate
        x: pill.width - pill.inset - width
        y: pill.inset
        height: pill.height - 2 * pill.inset
        width: time.x + pill.between(time.width * time.scale, Math.max(time.width, ending.advanceWidth + 1))
            + pill.between(Tokens.timer.end, Tokens.timer.openEnd)

        readonly property color tone: pill.shell.toneFor(Tokens.tone.orange)
        readonly property bool paused: pill.shell.timerPaused

        Accessible.role: Accessible.Button
        Accessible.name: paused ? pill.shell.tr("Resume the timer") : pill.shell.tr("Pause the timer")
        Accessible.onPressAction: pill.shell.toggleTimer()

        // What is left. Never narrower than it is tall, so it stays round.
        // Only a change that can be seen glides: a second is not one.
        Rectangle {
            id: drain
            property real share: 0
            readonly property real target: pill.shell.timerFraction
            onTargetChanged: {
                glide.stop()
                if (Math.abs(target - share) * plate.width < 2 || pill.presence === 0) {
                    share = target
                } else {
                    glide.to = target
                    glide.start()
                }
            }
            Component.onCompleted: share = target
            NumberAnimation { id: glide; target: drain; property: "share"; duration: Tokens.time.page; easing.type: Easing.OutCubic }

            width: height + (parent.width - height) * share
            height: parent.height
            radius: height / 2
            antialiasing: true
            color: plate.tone
            opacity: (plate.paused ? 0.16 : 0.32) + (area.offers ? area.pressed ? 0.14 : 0.08 : 0)
            Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
        }

        IslandIcon {
            id: mark
            // Its middle, at rest and open.
            x: pill.between(Tokens.timer.mark, Tokens.timer.openMark) - width / 2
            anchors.verticalCenter: parent.verticalCenter
            size: 18
            scale: pill.between(0.84, 1) * beat
            property real beat: 1
            name: area.offers && plate.paused ? "play" : area.offers || plate.paused ? "pause" : "hourglass"
            color: plate.tone
        }
        // The last ten seconds beat.
        readonly property int seconds: pill.shell.timerSeconds
        onSecondsChanged: if (pill.presence === 1 && !paused && seconds > 0 && seconds <= 10) beating.restart()
        SequentialAnimation {
            id: beating
            NumberAnimation { target: mark; property: "beat"; to: 1.18; duration: 110; easing.type: Easing.OutCubic }
            NumberAnimation { target: mark; property: "beat"; to: 1; duration: 420; easing.type: Easing.OutCubic }
        }

        Text {
            id: time
            x: pill.between(Tokens.timer.text, Tokens.timer.openText)
            // Up, to leave room for the line below.
            y: (parent.height - height) / 2 - 8 * pill.spread
            transformOrigin: Item.Left
            scale: pill.between(0.8, 1)
            // As wide as its figures at their widest: it does not shake.
            width: ruler.settled
            textFormat: Text.PlainText
            text: pill.shell.formatTime(pill.shell.timerSeconds)
            color: pill.shell.themeOnSurface
            opacity: plate.paused && !area.offers ? 0.6 : 1
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
            font.family: pill.shell.uiFont
            font.pixelSize: Tokens.text.heading
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        TextMetrics {
            id: ruler
            font: time.font
            text: time.text.replace(/\d/g, "0")
            readonly property real wanted: Math.ceil(advanceWidth) + 1
            property real settled: wanted
            Behavior on settled { enabled: pill.presence === 1; NumberAnimation { id: settle; duration: Tokens.time.base; easing.type: Easing.OutCubic } }
        }
        NoteText {
            id: caption
            shell: pill.shell
            x: time.x + 1
            y: parent.height / 2 + 4
            opacity: Math.max(0, 2 * pill.spread - 1)
            visible: opacity > 0
            font.pixelSize: Tokens.text.caption
            // Over the colour the grey of the notes is hard to read.
            color: Qt.alpha(pill.shell.themeOnSurface, 0.72)
            text: plate.paused ? pill.shell.tr("Paused") : ending.text
        }
        // Its width does not change with the pause.
        TextMetrics { id: ending; font: caption.font; text: pill.shell.tr("ends %1", pill.shell.timerEnd) }
    }

    // ── What is uncovered as it grows ───────────────────────────────────────
    StepDial {
        id: dial
        shell: pill.shell
        enabled: pill.spread > 0.9
        visible: opacity > 0
        height: Tokens.timer.control
        x: plate.x - Tokens.timer.gap - width
        anchors.verticalCenter: parent.verticalCenter
        opacity: pill.uncovered(x)
        scale: 0.8 + 0.2 * opacity
        onPicked: minutes => pill.shell.extendTimer(60 * minutes)
    }
    IslandButton {
        id: cancel
        enabled: pill.spread > 0.9
        visible: opacity > 0
        width: Tokens.timer.control; height: width
        x: dial.x - Tokens.timer.gap - width
        anchors.verticalCenter: parent.verticalCenter
        opacity: pill.uncovered(x)
        icon: "close"
        iconSize: 16
        label: pill.shell.tr("Cancel the timer")
        foreground: pill.shell.themeOnSurface
        onClicked: pill.shell.cancelTimer()
    }
    // Not before all of it is inside.
    function uncovered(place) { return Math.max(0, Math.min(1, 1 + (place - inset - 4) / 20)) }
}
