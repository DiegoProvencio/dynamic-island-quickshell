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
        // Beside the edge it would be cut by it if it drifted with the view.
        x: Tokens.pill.art + view.edge - view.drift
        anchors.verticalCenter: parent.verticalCenter
        width: view.shell.musicCoverSize
        height: width
        radius: Tokens.radius.cover
        visible: opacity > 0 && !view.shell.coverFlying
        opacity: view.shell.musicPillCover ? 1 : 0
        // The text makes room for it first.
        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation { duration: view.shell.musicPillCover ? Tokens.time.out : 0 }
                NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic }
            }
        }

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
        // Beside the cover, or alone in the middle. A text that is leaving
        // stays where it was: the one that comes in takes the new place.
        property bool covered: true
        function settle() { covered = view.shell.musicPillCover }
        Component.onCompleted: settle()
        onBetween: settle()
        Connections {
            target: view.shell
            // Later: by then the text has changed too, if it was going to.
            function onMusicPillCoverChanged() { Qt.callLater(() => { if (!label.leaving) label.settle() }) }
        }
        property real lead: covered ? view.shell.musicCoverEnd : Tokens.pill.text
        x: lead + (covered ? view.edge : 0)
        width: covered ? view.shell.musicTextRoom
            : view.width - 2 * Tokens.pill.text
        widest: 384
        room: view.width - 2 * view.edge - lead - Tokens.pill.text + 6
        anchors.verticalCenter: parent.verticalCenter
        height: 18
        visible: !view.shell.titleFlying && !view.shell.lyricFlying
        text: view.shell.musicPillText
        color: view.shell.themeOnSurface
        opacity: view.shell.displayPlaying ? 1 : 0.55
        fontFamily: view.shell.uiFont
        pixelSize: Tokens.text.body
        weight: Font.DemiBold
        horizontalAlignment: covered ? Text.AlignLeft : Text.AlignHCenter
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
        Behavior on lead { enabled: !label.leaving && label.opacity > 0; NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    }

    // The artist goes and comes back with the title: where it starts depends
    // on it, so it only moves while it cannot be seen.
    Text {
        id: artist
        readonly property string wanted: view.shell.musicPillArtist
        // Without one its place means nothing: following it would start the
        // fade again and again.
        readonly property real start: wanted === "" ? lead : view.shell.musicTextX + view.shell.musicTextRoom + Tokens.pill.gap
        property real lead: 0
        textFormat: Text.PlainText
        x: lead + view.edge
        anchors.verticalCenter: parent.verticalCenter
        width: view.width - lead - Tokens.pill.text + 2 - view.shell.dotRoom
        visible: opacity > 0
        // It waits for the card to have room for it.
        property real shown: 0
        readonly property real over: lead + Math.min(contentWidth, width) + Tokens.pill.text - 2
            - (view.width - 2 * view.edge)
        // And it goes with the first steps of a card that opens or closes
        // around it, as the title leaves its side.
        readonly property real grown: view.parent ? view.parent.height - view.shell.compactHeight : 0
        opacity: shown * Math.max(0, Math.min(1, 1 - over / 24)) * Math.max(0, Math.min(1, 1 - grown / 24))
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
            NumberAnimation { target: artist; property: "shown"; to: 0; duration: Tokens.time.out; easing.type: Easing.OutQuad }
            ScriptAction {
                script: {
                    artist.text = artist.wanted
                    artist.lead = artist.start
                }
            }
            NumberAnimation {
                target: artist; property: "shown"
                to: view.shell.displayPlaying ? 1 : 0.6
                duration: Tokens.time.base; easing.type: Easing.OutCubic
            }
        }
        Connections {
            target: view.shell
            function onDisplayPlayingChanged() { follow.restart() }
        }
    }
}
