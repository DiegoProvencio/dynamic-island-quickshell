import QtQuick
import "tokens.js" as Tokens

// What sounds, over the volume: the tile opens the player and its buttons pause
// and skip. Its cover travels from the pill and to the player (see Traveller).
Rectangle {
    id: tile

    required property var shell
    readonly property color ink: shell.themeOnSurface

    implicitHeight: Tokens.control.tile
    radius: Tokens.radius.tile
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, body.pressed ? 0.16 : body.containsMouse ? 0.12 : 0.08)
    scale: body.pressed ? 0.985 : 1
    Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
    Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: shell.tr("Open the player")
    Accessible.onPressAction: shell.openPanel("player")

    MouseArea {
        id: body
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.shell.openPanel("player")
    }
    CoverArt {
        id: cover
        x: Tokens.control.cover.x
        anchors.verticalCenter: parent.verticalCenter
        width: Tokens.control.cover.size
        height: width
        shell: tile.shell
        radius: Tokens.control.cover.corner
        visible: !tile.shell.coverFlying
    }
    Column {
        anchors.left: cover.right
        anchors.leftMargin: 10
        anchors.right: buttons.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        SwapText {
            width: parent.width
            dim: tile.shell.titleFlying ? 0 : 1
            value: tile.shell.trackTitle || tile.shell.tr("Now playing")
            color: tile.ink
            font.family: tile.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        SwapText {
            width: parent.width
            value: tile.shell.trackArtist
            visible: value !== ""
            color: tile.shell.themeOnSurfaceVariant
            font.family: tile.shell.uiFont
            font.pixelSize: Tokens.text.caption
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }
    Row {
        id: buttons
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        IslandButton {
            icon: tile.shell.displayPlaying ? "pause" : "play"
            iconSize: 20
            label: tile.shell.displayPlaying ? tile.shell.tr("Pause") : tile.shell.tr("Play")
            foreground: tile.ink
            onClicked: tile.shell.togglePlayback()
        }
        IslandButton {
            icon: "next"
            iconSize: 20
            nudge: 1
            label: tile.shell.tr("Next track")
            foreground: tile.ink
            onClicked: tile.shell.queueTrackChange(1)
        }
    }
}
