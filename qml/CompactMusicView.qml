pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// Minimal: the current lyric line alone; without one (no synced lyrics, or an
// instrumental gap) the cover and the title. Paused, the cover comes back with
// the pause sign on it and the text dims: the music is still here, waiting.
// The card is sized to fit (musicPillWidth).
ModeView {
    id: view
    modeName: "music"

    CoverArt {
        id: cover
        shell: view.shell
        x: view.shell.musicCoverInset
        anchors.verticalCenter: parent.verticalCenter
        width: view.shell.musicCoverSize
        height: width
        radius: width / 2
        visible: opacity > 0 && !view.shell.coverFlying
        opacity: view.shell.musicPillCover ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Qt.rgba(0, 0, 0, 0.5)
            opacity: view.shell.displayPlaying ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
            IslandIcon {
                anchors.centerIn: parent
                name: "pause"
                size: 16
                color: "white"
            }
        }
    }

    FadingText {
        id: label
        x: view.shell.musicPillCover ? cover.x + cover.width + 10 : 18
        width: parent.width - x - 18 - (pillTimer.visible ? 32 : 0)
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
        Behavior on x { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    }

    LevelRing {
        id: pillTimer
        visible: view.shell.timerActive
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20
        thickness: 3
        value: view.shell.timerFraction
        color: view.shell.toneFor(Tokens.tone.orange)
    }
}
