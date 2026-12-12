pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// Minimal: the current lyric line alone; without one (no synced lyrics, or an
// instrumental gap) a small cover, the title and, quieter, the artist. Paused,
// the cover comes back with the pause sign on it and the text dims: the music
// is still here, waiting. The card is sized to fit (musicPillWidth).
ModeView {
    id: view
    modeName: "music"

    CoverArt {
        id: cover
        shell: view.shell
        x: Tokens.pill.art + view.edge
        anchors.verticalCenter: parent.verticalCenter
        width: view.shell.musicCoverSize
        height: width
        radius: Tokens.radius.cover
        visible: opacity > 0 && !view.shell.coverFlying
        opacity: view.shell.musicPillCover ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            radius: cover.radius
            color: Qt.rgba(0, 0, 0, 0.5)
            opacity: view.shell.displayPlaying ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
            IslandIcon {
                anchors.centerIn: parent
                name: "pause"
                size: 14
                color: "white"
            }
        }
    }

    FadingText {
        id: label
        // Beside the cover, or alone in the middle.
        property real lead: view.shell.musicPillCover ? view.shell.musicTextX : Tokens.pill.text
        x: lead + (view.shell.musicPillCover ? view.edge : 0)
        width: view.shell.musicPillCover ? view.shell.musicTextRoom
            : view.width - 2 * Tokens.pill.text - (pillTimer.visible ? 32 : 0)
        widest: 384
        anchors.verticalCenter: parent.verticalCenter
        height: 18
        visible: !view.shell.titleFlying && !view.shell.lyricFlying
        text: view.shell.musicPillText
        color: view.shell.themeOnSurface
        opacity: view.shell.displayPlaying ? 1 : 0.55
        fontFamily: view.shell.uiFont
        pixelSize: Tokens.text.body
        weight: Font.DemiBold
        horizontalAlignment: view.shell.musicPillCover ? Text.AlignLeft : Text.AlignHCenter
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
        Behavior on lead { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    }

    // The artist goes and comes back with the title: where it starts depends
    // on it, so it only moves while it cannot be seen.
    Text {
        id: artist
        readonly property string wanted: view.shell.musicPillArtist
        readonly property real start: view.shell.musicTextX + view.shell.musicTextRoom + Tokens.pill.gap
        property real lead: 0
        textFormat: Text.PlainText
        x: lead + view.edge
        anchors.verticalCenter: parent.verticalCenter
        width: view.width - lead - Tokens.pill.text + 2 - (pillTimer.visible ? 32 : 0)
        visible: opacity > 0 && !view.shell.titleFlying
        opacity: 0
        color: view.shell.themeOnSurfaceVariant
        font.family: view.shell.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.Medium
        elide: Text.ElideRight
        onWantedChanged: follow.restart()
        onStartChanged: follow.restart()

        SequentialAnimation {
            id: follow
            running: true
            NumberAnimation { target: artist; property: "opacity"; to: 0; duration: Tokens.time.out; easing.type: Easing.OutQuad }
            ScriptAction {
                script: {
                    artist.text = artist.wanted
                    artist.lead = artist.start
                }
            }
            NumberAnimation {
                target: artist; property: "opacity"
                to: view.shell.displayPlaying ? 1 : 0.6
                duration: Tokens.time.base; easing.type: Easing.OutCubic
            }
        }
        Connections {
            target: view.shell
            function onDisplayPlayingChanged() { follow.restart() }
        }
    }

    LevelRing {
        id: pillTimer
        visible: view.shell.timerActive
        x: view.width - view.edge - Tokens.pill.text - width
        anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20
        thickness: 3
        value: view.shell.timerFraction
        color: view.shell.toneFor(Tokens.tone.orange)
    }
}
