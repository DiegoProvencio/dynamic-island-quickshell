import QtQuick
import "tokens.js" as Tokens

// The figure of a LevelSlider, at its right end. In a file of its own because a
// type declared inside another is not found when the shell reloads.
Text {
    required property var owner
    // Where the right end of the slider is, inside what cuts the figure.
    required property real end

    textFormat: Text.PlainText
    x: end - 14 - width
    anchors.verticalCenter: parent.verticalCenter
    text: owner.shell.tr("%1%", Math.round(owner.position * 100))
    font.family: owner.shell.uiFont
    font.pixelSize: Tokens.text.label
    font.weight: Font.DemiBold
    font.features: { "tnum": 1 }
}
