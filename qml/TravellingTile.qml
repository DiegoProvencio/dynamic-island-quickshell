import QtQuick
import "tokens.js" as Tokens

// A workspace on its way between the pill, where it is a kanji, and the
// overview, where it is a tile.
Traveller {
    id: tile

    required property int index
    readonly property int workspace: shell.workspaceIds[index] ?? 0
    readonly property bool current: workspace === shell.workspaceId
    readonly property bool special: current && shell.specialOpen
    // 0 in the pill, 1 in the overview.
    readonly property real grown: Math.max(0, Math.min(1, (spanY - 25 * shell.wb) / Math.max(1, shell.overviewTile.height - 25 * shell.wb)))
    readonly property color ink: shell.themeOnSurface

    kind: "workspace" + index
    width: spanX
    height: spanY

    Rectangle {
        anchors.fill: parent
        radius: tile.corner
        antialiasing: true
        color: tile.special ? tile.shell.specialAccent : tile.current ? tile.shell.waybarActive
            : Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, tile.shell.workspaceTileAlpha(tile.workspace) * tile.grown)
    }
    // The screen that the overview has in it.
    Rectangle {
        readonly property var look: tile.shell.overviewTile
        visible: tile.current && tile.shell.overviewPreviews
        opacity: tile.grown
        x: (look.inset ?? 0) * tile.grown
        y: x
        width: Math.max(0, parent.width - 2 * x)
        height: Math.max(0, parent.height - y - (look.strip ?? 0) * tile.grown)
        radius: Math.max(0, tile.corner - x)
        color: Qt.rgba(0, 0, 0, 0.55)
    }
    Text {
        x: tile.inkX - width / 2
        y: tile.inkY - height / 2
        textFormat: Text.PlainText
        text: tile.shell.workspaceLabel(tile.workspace)
        color: tile.special ? tile.shell.specialAccentText : tile.current ? tile.shell.waybarActiveText
            : tile.shell.blendTint(tile.shell.waybarOutline, tile.ink, tile.grown)
        opacity: tile.current ? 1 : 1 - tile.grown * (1 - tile.shell.workspaceInkAlpha(tile.workspace))
        scale: tile.size / Tokens.text.heading
        font.family: tile.shell.labelFont
        font.pixelSize: Tokens.text.heading
        font.weight: Font.Bold
    }
}
