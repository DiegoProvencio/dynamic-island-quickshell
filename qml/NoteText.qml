import QtQuick
import "tokens.js" as Tokens

// Secondary text: dates, details, times.
Text {
    required property var shell

    textFormat: Text.PlainText
    color: shell.themeOnSurfaceVariant
    font.family: shell.uiFont
    font.pixelSize: Tokens.text.label
    font.weight: Font.Medium
    font.features: { "tnum": 1 }
}
