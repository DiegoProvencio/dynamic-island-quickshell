import QtQuick
import "tokens.js" as Tokens

// The countdown in the control centre, as in the capsule beside the island
// (see TimerPill): a plate that empties, which pauses it, and the minutes to add.
Item {
    id: row

    required property var shell
    readonly property color tone: shell.toneFor(Tokens.tone.orange)

    Rectangle {
        id: plate
        anchors.left: parent.left
        anchors.right: dial.left
        anchors.rightMargin: Tokens.space.row
        height: parent.height
        radius: height / 2
        antialiasing: true
        color: Qt.alpha(row.tone, 0.1)

        Accessible.role: Accessible.Button
        Accessible.name: row.shell.timerPaused ? row.shell.tr("Resume the timer") : row.shell.tr("Pause the timer")
        Accessible.onPressAction: row.shell.toggleTimer()

        TimerDrain {
            shell: row.shell
            lit: press.containsMouse
            pressed: press.pressed
        }
        IslandIcon {
            id: mark
            x: (parent.height - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            size: 18
            name: row.shell.timerPaused ? "play" : "pause"
            color: row.tone
        }
        // The last ten seconds beat.
        readonly property int seconds: row.shell.timerSeconds
        onSecondsChanged: if (row.visible && !row.shell.timerPaused && seconds > 0 && seconds <= 10) beating.restart()
        SequentialAnimation {
            id: beating
            NumberAnimation { target: mark; property: "scale"; to: 1.18; duration: 110; easing.type: Easing.OutCubic }
            NumberAnimation { target: mark; property: "scale"; to: 1; duration: 420; easing.type: Easing.OutCubic }
        }
        RollingText {
            id: time
            // Each second only changes; minutes added roll (see the dial).
            rolls: false
            x: parent.height
            anchors.verticalCenter: parent.verticalCenter
            text: row.shell.formatTime(row.shell.timerSeconds)
            color: row.shell.themeOnSurface
            opacity: row.shell.timerPaused ? 0.6 : 1
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
            font.family: row.shell.uiFont
            font.pixelSize: Tokens.text.title
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        MouseArea {
            id: press
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.shell.toggleTimer()
        }
    }
    StepDial {
        id: dial
        shell: row.shell
        unit: true
        height: Tokens.timer.control
        anchors.right: cancel.left
        anchors.rightMargin: Tokens.timer.gap
        anchors.verticalCenter: parent.verticalCenter
        onPicked: minutes => {
            time.rolls = true
            row.shell.extendTimer(60 * minutes)
            time.rolls = false
        }
    }
    IslandButton {
        id: cancel
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Tokens.timer.control; height: width
        icon: "close"
        iconSize: 16
        label: row.shell.tr("Cancel the timer")
        foreground: row.shell.themeOnSurface
        onClicked: row.shell.cancelTimer()
    }
}
