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
    // Its screen and its apps: the very ones that the overview has.
    ShaderEffectSource {
        anchors.fill: parent
        sourceItem: tile.shell.workspaceFaces[tile.index] ?? null
        visible: tile.flying && sourceItem !== null
        opacity: tile.grown
        smooth: true
    }
    Text {
        // In the tile a name of three letters starts inside its edge.
        x: Math.max(tile.inkX - width / 2, 10 * tile.grown - 40 * (1 - tile.grown))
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
