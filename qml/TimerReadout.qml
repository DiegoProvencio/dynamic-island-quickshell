import QtQuick
import "tokens.js" as Tokens

// The countdown's ring and the time left, in the pill and the control centre.
// `size` is the ring's diameter; the text follows it. `folded` turns the ring
// into the icon of a timer, for where there is no more than that.
Item {
    id: readout

    required property var shell
    property real size: 22
    // The pointer is on it and a press would pause it, or start it again: the
    // ring says which.
    property bool offers: false
    readonly property real dim: shell.timerPaused && !offers ? 0.6 : 1
    property real folded: 0
    // The ring after the time.
    property bool mirrored: false
    property int textSize: Math.round(Tokens.text.title * Math.min(1.2, size / 24))

    width: row.width
    height: size

    // The last ten seconds beat.
    readonly property int seconds: shell.timerSeconds
    onSecondsChanged: if (visible && !shell.timerPaused && seconds > 0 && seconds <= 10) beat.restart()
    SequentialAnimation {
        id: beat
        NumberAnimation { target: mark; property: "scale"; to: 1.18; duration: 110; easing.type: Easing.OutCubic }
        NumberAnimation { target: mark; property: "scale"; to: 1; duration: 420; easing.type: Easing.OutCubic }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(readout.size * 0.4)
        layoutDirection: readout.mirrored ? Qt.RightToLeft : Qt.LeftToRight

        Item {
            id: mark
            anchors.verticalCenter: parent.verticalCenter
            width: readout.size; height: readout.size
            opacity: readout.dim
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }

            LevelRing {
                anchors.fill: parent
                visible: opacity > 0
                opacity: 1 - readout.folded
                thickness: readout.size * 0.125
                value: readout.shell.timerFraction
                color: readout.shell.toneFor(Tokens.tone.orange)
                IslandIcon {
                    anchors.centerIn: parent
                    visible: readout.shell.timerPaused || readout.offers
                    name: readout.offers && readout.shell.timerPaused ? "play" : "pause"
                    size: readout.size / 2
                    color: readout.shell.toneFor(Tokens.tone.orange)
                }
            }
            IslandIcon {
                anchors.centerIn: parent
                visible: opacity > 0
                opacity: readout.folded
                name: "timer"
                size: readout.size
                color: readout.shell.toneFor(Tokens.tone.orange)
            }
        }
        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: readout.shell.formatTime(readout.shell.timerSeconds)
            opacity: ink * (1 - readout.folded)
            property real ink: readout.dim
            Behavior on ink { NumberAnimation { duration: Tokens.time.base } }
            color: readout.shell.toneFor(Tokens.tone.orange)
            font.family: readout.shell.uiFont
            font.pixelSize: readout.textSize
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }
}
