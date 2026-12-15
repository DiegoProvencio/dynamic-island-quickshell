pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects
import "tokens.js" as Tokens

// Full synced lyrics. The active line stays centred; click a line to seek.
Item {
    id: lyrics

    required property var shell

    CoverArt {
        id: cover
        x: Tokens.space.panel
        y: Tokens.space.panel
        width: 40; height: 40
        shell: lyrics.shell
        radius: 12
        visible: !lyrics.shell.coverFlying
    }
    Item {
        id: headerBar
        anchors.left: cover.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: cover.verticalCenter
        height: 36

        Column {
            anchors.left: parent.left
            anchors.right: buttons.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            SwapText {
                width: parent.width
                value: lyrics.shell.trackTitle
                dim: lyrics.shell.titleFlying ? 0 : 1
                color: lyrics.shell.themeOnSurface
                font.family: lyrics.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            SwapText {
                width: parent.width
                value: lyrics.shell.trackArtist
                // The cover passes over it on its way in.
                dim: lyrics.shell.coverFlying ? 0 : 1
                Behavior on dim { NumberAnimation { duration: Tokens.time.quick } }
                color: lyrics.shell.themeOnSurfaceVariant
                font.family: lyrics.shell.uiFont
                font.pixelSize: Tokens.text.caption
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
        }
        Row {
            id: buttons
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            IslandButton {
                icon: lyrics.shell.displayPlaying ? "pause" : "play"
                iconSize: 18
                label: lyrics.shell.displayPlaying ? lyrics.shell.tr("Pause") : lyrics.shell.tr("Play")
                foreground: lyrics.shell.themeOnSurface
                onClicked: lyrics.shell.togglePlayback()
            }
            IslandButton {
                icon: "music"
                iconSize: 18
                label: lyrics.shell.tr("Back to the player")
                foreground: lyrics.shell.themeOnSurface
                onClicked: lyrics.shell.openPanel("player")
            }
        }
    }

    // Without lyrics the panel folds to the header and this note, centred in
    // what is left: icon over text, or side by side if the room is short.
    Item {
        id: note
        anchors { left: parent.left; right: parent.right; top: cover.bottom; bottom: parent.bottom }
        opacity: lyrics.shell.lyricsSynced ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
        readonly property bool stacked: height >= 90
        readonly property real gap: stacked ? 6 : 8
        readonly property real span: stacked ? noteIcon.height + gap + noteText.height : noteIcon.width + gap + noteText.width

        IslandIcon {
            id: noteIcon
            name: "lyrics"
            size: 20
            color: lyrics.shell.themeOnSurfaceVariant
            opacity: 0.7
            x: note.stacked ? (note.width - width) / 2 : (note.width - note.span) / 2
            y: note.stacked ? (note.height - note.span) / 2 : (note.height - height) / 2
        }
        Text {
            id: noteText
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, note.width - 2 * Tokens.space.panel - (note.stacked ? 0 : noteIcon.width + note.gap))
            elide: Text.ElideRight
            x: note.stacked ? (note.width - width) / 2 : noteIcon.x + noteIcon.width + note.gap
            y: note.stacked ? noteIcon.y + noteIcon.height + note.gap : (note.height - height) / 2
            text: lyrics.shell.lyricsPending ? lyrics.shell.tr("Looking for the lyrics…") : lyrics.shell.tr("No synced lyrics for this song")
            color: lyrics.shell.themeOnSurfaceVariant
            font.family: lyrics.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.Medium
        }
    }

    // For the line that comes from the pill (see EarbudIsland.slotFor).
    readonly property real spot: {
        const line = list.currentItem as Text
        const middle = line ? list.y + line.y - list.contentY + line.height / 2 : -1
        return line && line.lineCount === 1 && middle > list.y + 30 && middle < list.y + list.height - 30 ? middle : -1
    }
    onSpotChanged: shell.lyricSpot = spot
    Component.onDestruction: shell.lyricSpot = -1

    ListView {
        id: list
        anchors { left: parent.left; right: parent.right; top: headerBar.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 14; bottomMargin: 10 }
        visible: lyrics.shell.lyricsSynced
        // Those of another song come in as it does.
        onVisibleChanged: if (visible) arrive.restart()
        NumberAnimation { id: arrive; target: list; property: "opacity"; from: 0; to: 1; duration: Tokens.time.page; easing.type: Easing.OutCubic }
        model: lyrics.shell.lyricLines
        currentIndex: lyrics.shell.lyricIndex
        clip: true
        spacing: 12
        boundsBehavior: Flickable.StopAtBounds
        preferredHighlightBegin: height / 2 - 24
        preferredHighlightEnd: height / 2 + 12
        highlightRangeMode: ListView.ApplyRange
        highlightMoveDuration: 420
        highlightMoveVelocity: -1
        header: Item { width: 1; height: list.height / 2 - 24 }
        footer: Item { width: 1; height: list.height / 2 - 24 }

        layer.enabled: true
        layer.effect: OpacityMask { maskSource: fadeMask }

        delegate: Text {
            textFormat: Text.PlainText
            id: line
            required property int index
            required property var modelData
            readonly property bool current: index === lyrics.shell.lyricIndex
            width: list.width
            // Its traveller draws it meanwhile.
            visible: !(current && lyrics.shell.lyricFlying)
            text: modelData.text || "♪"
            wrapMode: Text.WordWrap
            color: lyrics.shell.themeOnSurface
            // Dimmer the farther from the current one.
            readonly property real dim: Tokens.motion.lyric[Math.min(Math.abs(index - lyrics.shell.lyricIndex), Tokens.motion.lyric.length - 1)]
            // The line on its way from the pill comes down over these.
            opacity: lyrics.shell.lyricFlying && index < lyrics.shell.lyricIndex ? 0 : !current && lineMouse.containsMouse ? 0.7 : dim
            scale: current ? 1 : 0.95
            transformOrigin: Item.Left
            font.family: lyrics.shell.uiFont
            font.pixelSize: Tokens.text.heading
            font.weight: Font.Bold
            Behavior on opacity { NumberAnimation { duration: Tokens.motion.lineFade; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Tokens.motion.lineGrow; easing.type: Easing.OutQuint } }

            MouseArea {
                id: lineMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: lyrics.shell.seekToFraction(line.modelData.time / lyrics.shell.trackLength)
            }
        }
    }

    Rectangle {
        id: fadeMask
        width: list.width
        height: list.height
        visible: false
        gradient: Gradient {
            GradientStop { position: 0.04; color: "transparent" }
            GradientStop { position: 0.2; color: "white" }
            GradientStop { position: 0.8; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
