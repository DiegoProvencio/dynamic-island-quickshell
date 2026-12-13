import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The countdown's ring and the time left, in the pill and the control centre.
// `size` is the ring's diameter; the text follows it.
Item {
    id: readout

    required property var shell
    property real size: 22
    property real textSize: Tokens.text.title

    width: row.width * row.scale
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
        spacing: 10
        scale: readout.size / 22
        transformOrigin: Item.Left

        LevelRing {
            id: ring
            anchors.verticalCenter: parent.verticalCenter
            opacity: readout.shell.timerPaused ? 0.6 : 1
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
            IslandIcon {
                anchors.centerIn: parent
                visible: readout.shell.timerPaused
                name: "pause"
                size: 11
                color: readout.shell.toneFor(Tokens.tone.orange)
            }
            width: 22; height: 22
            thickness: 3
            value: readout.shell.timerFraction
            color: readout.shell.toneFor(Tokens.tone.orange)
        }
        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: Logic.timeTemplate(readout.shell.timerSeconds, readout.shell.timerTotal)
            opacity: readout.shell.timerPaused ? 0.6 : 1
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
            color: readout.shell.toneFor(Tokens.tone.orange)
            font.family: readout.shell.uiFont
            font.pixelSize: readout.textSize
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }
}
