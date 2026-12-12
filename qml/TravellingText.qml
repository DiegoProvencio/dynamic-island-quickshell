import QtQuick
import "tokens.js" as Tokens

// A line of text on its way between two views, growing or shrinking with the
// trip. `spanX` is the room it has at each end.
Traveller {
    id: line

    property string text: ""
    property color color: shell.themeOnSurface

    height: words.height

    Text {
        id: words
        textFormat: Text.PlainText
        text: line.text
        color: line.color
        width: line.spanX / scale
        elide: Text.ElideRight
        // Drawn at its largest size and scaled down, so it stays sharp.
        transformOrigin: Item.Left
        scale: line.size / Tokens.text.title
        font.family: line.shell.uiFont
        font.pixelSize: Tokens.text.title
        font.weight: Font.DemiBold
    }
}
