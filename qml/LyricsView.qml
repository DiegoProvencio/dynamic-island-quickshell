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
            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: lyrics.shell.trackTitle
                opacity: lyrics.shell.titleFlying ? 0 : 1
                color: lyrics.shell.themeOnSurface
                font.family: lyrics.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: lyrics.shell.trackArtist
                // The cover passes over it on its way in.
                opacity: lyrics.shell.coverFlying ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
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

    // Without lyrics the panel folds to the header and this line.
    Text {
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: cover.bottom
        anchors.topMargin: 20
        visible: !lyrics.shell.lyricsSynced
        text: lyrics.shell.lyricsPending ? lyrics.shell.tr("Looking for the lyrics…") : lyrics.shell.tr("No synced lyrics for this song")
        color: lyrics.shell.themeOnSurfaceVariant
        font.family: lyrics.shell.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.Medium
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
            // The line on its way from the pill comes down over these.
            opacity: lyrics.shell.lyricFlying && index < lyrics.shell.lyricIndex ? 0 : current ? 1 : lineMouse.containsMouse ? 0.7 : 0.34
            scale: current ? 1 : 0.95
            transformOrigin: Item.Left
            font.family: lyrics.shell.uiFont
            font.pixelSize: Tokens.text.heading
            font.weight: Font.Bold
            Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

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
