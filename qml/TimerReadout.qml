import QtQuick
import "tokens.js" as Tokens

// The countdown's ring and the time left, in the pill and the control centre.
// `size` is the ring's diameter; the text follows it.
Item {
    id: readout

    required property var shell
    property real size: 22

    width: row.width * row.scale
    height: size
    opacity: shell.timerPaused ? 0.55 : 1
    Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        scale: readout.size / 22
        transformOrigin: Item.Left

        LevelRing {
            anchors.verticalCenter: parent.verticalCenter
            width: 22; height: 22
            thickness: 3
            value: readout.shell.timerFraction
            color: readout.shell.toneFor(Tokens.tone.orange)
        }
        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: readout.shell.formatTime(readout.shell.timerSeconds)
            color: readout.shell.toneFor(Tokens.tone.orange)
            font.family: readout.shell.uiFont
            font.pixelSize: Tokens.text.title
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }
}
