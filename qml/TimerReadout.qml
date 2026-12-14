import QtQuick
import "tokens.js" as Tokens

// The countdown's ring and the time left, in the pill and the control centre.
// `size` is the ring's diameter; the text follows it. Where only the ring fits
// (`alone`), it has the minutes left inside, or the seconds of the last one.
Item {
    id: readout

    required property var shell
    property real size: 22
    // The pointer is on it and a press would pause it, or start it again: the
    // ring says which.
    property bool offers: false
    readonly property real dim: shell.timerPaused && !offers ? 0.6 : 1
    // Width it can be seen in: the digits wait until they fit.
    property real room: width

    property real alone: 0

    width: row.width
    height: size

    // The last ten seconds beat.
    readonly property int seconds: shell.timerSeconds
    onSecondsChanged: if (visible && !shell.timerPaused && seconds > 0 && seconds <= 10) beat.restart()
    SequentialAnimation {
        id: beat
        NumberAnimation { target: ring; property: "scale"; to: 1.18; duration: 110; easing.type: Easing.OutCubic }
        NumberAnimation { target: ring; property: "scale"; to: 1; duration: 420; easing.type: Easing.OutCubic }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(readout.size * 0.4)

        LevelRing {
            id: ring
            anchors.verticalCenter: parent.verticalCenter
            opacity: readout.dim
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
            IslandIcon {
                anchors.centerIn: parent
                visible: readout.shell.timerPaused || readout.offers
                name: readout.offers && readout.shell.timerPaused ? "play" : "pause"
                size: readout.size / 2
                color: readout.shell.toneFor(Tokens.tone.orange)
            }
            Text {
                readonly property int shown: readout.seconds < 60 ? readout.seconds : Math.ceil(readout.seconds / 60)
                anchors.centerIn: parent
                visible: opacity > 0
                opacity: readout.shell.timerPaused || readout.offers ? 0 : readout.alone
                textFormat: Text.PlainText
                text: shown
                color: readout.shell.toneFor(Tokens.tone.orange)
                font.family: readout.shell.uiFont
                font.pixelSize: readout.size * (shown > 99 ? 0.34 : 0.44)
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }
            width: readout.size; height: readout.size
            thickness: readout.size * 0.125
            value: readout.shell.timerFraction
            color: readout.shell.toneFor(Tokens.tone.orange)
        }
        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: readout.shell.formatTime(readout.shell.timerSeconds)
            opacity: ink * Math.max(0, Math.min(1, 1 - (readout.width - readout.room) / 8))
            property real ink: readout.dim
            Behavior on ink { NumberAnimation { duration: Tokens.time.base } }
            color: readout.shell.toneFor(Tokens.tone.orange)
            font.family: readout.shell.uiFont
            font.pixelSize: Math.round(Tokens.text.title * Math.min(1.2, readout.size / 24))
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }
}
