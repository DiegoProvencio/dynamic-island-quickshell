pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects
import "tokens.js" as Tokens

// The media player. Its size never depends on the track: without synced
// lyrics the bottom row says where the music comes from instead.
Item {
    id: player

    required property var shell
    readonly property real progress: seek.held ? seek.position : shell.trackLength > 0
        ? Math.max(0, Math.min(1, shell.trackPosition / shell.trackLength)) : 0

    // ── Cover ───────────────────────────────────────────────────────────────
    Item {
        id: cover
        x: Tokens.space.panel
        y: Tokens.space.panel
        width: 112; height: 112
        visible: !player.shell.coverFlying
        scale: player.shell.playerCoverScale
        Behavior on scale { SpringAnimation { spring: 3.2; damping: 0.22; mass: 0.8; epsilon: 0.002 } }

        RectangularGlow {
            x: 0; y: 5
            opacity: player.shell.displayPlaying ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: 260 } }
            width: parent.width; height: parent.height
            glowRadius: 12
            spread: 0
            cornerRadius: 18 + glowRadius
            color: Qt.rgba(0, 0, 0, 0.42)
        }
        CoverArt {
            anchors.fill: parent
            shell: player.shell
            radius: 18
        }
    }

    // ── Track, position and controls ────────────────────────────────────────
    Item {
        id: column
        anchors.left: cover.right
        anchors.leftMargin: 18
        anchors.right: parent.right
        anchors.rightMargin: Tokens.space.panel
        anchors.top: cover.top
        height: cover.height
        transform: Rise { shell: player.shell; step: 1 }

        SwapText {
            id: title
            anchors.left: parent.left
            anchors.right: spectrum.left
            anchors.rightMargin: 14
            value: player.shell.trackTitle || player.shell.tr("Now playing")
            dim: player.shell.titleFlying ? 0 : 1
            color: player.shell.themeOnSurface
            font.family: player.shell.uiFont
            font.pixelSize: Tokens.text.title
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        SwapText {
            anchors.left: parent.left
            anchors.right: title.right
            anchors.top: title.bottom
            anchors.topMargin: 1
            value: player.shell.trackArtist || player.shell.tr("Unknown artist")
            color: player.shell.themeOnSurfaceVariant
            font.family: player.shell.uiFont
            font.pixelSize: Tokens.text.label
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        SpectrumBars {
            id: spectrum
            anchors.right: parent.right
            y: 1
            width: 76
            height: 34
            levels: player.shell.cavaLevels
            barCount: 12
            gap: 3
            maxHeight: height
            minimumHeight: 3
            amplitudeScale: height / 100
            readonly property bool dim: player.shell.tideTheme && !player.shell.displayPlaying
            primary: dim ? player.shell.tideVioletPaused : player.shell.accentPrimary
            secondary: dim ? player.shell.tideVioletPaused : player.shell.accentSecondary
            tertiary: dim ? player.shell.tideVioletPaused : player.shell.accentTertiary
        }

        ThinSlider {
            id: seek
            // Between what has gone and what is left. Both take the room of the
            // whole track, so that it does not move as they count.
            readonly property real side: Math.ceil(times.advanceWidth) + 10
            x: side
            y: 46
            width: parent.width - 2 * side
            enabled: player.shell.trackLength > 0 && player.shell.canSeek
            label: player.shell.tr("Position")
            value: player.progress
            color: player.shell.tideTheme ? player.shell.themeOnSurface : player.shell.trackPrimary
            onReleased: (fraction) => player.shell.seekToFraction(fraction)
        }
        TextMetrics {
            id: times
            font: gone.font
            text: "\u2212" + player.shell.formatTime(player.shell.trackLength)
        }
        NoteText {
            id: gone
            shell: player.shell
            anchors.verticalCenter: seek.verticalCenter
            font.pixelSize: Tokens.text.caption
            // Brighter while the bar is dragged, to read what it is choosing.
            color: seek.held ? player.shell.themeOnSurface : player.shell.themeOnSurfaceVariant
            Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
            text: player.shell.formatTime(player.progress * player.shell.trackLength)
        }
        NoteText {
            shell: player.shell
            anchors.verticalCenter: seek.verticalCenter
            anchors.right: parent.right
            font.pixelSize: Tokens.text.caption
            visible: player.shell.trackLength > 0
            text: "\u2212" + player.shell.formatTime(player.shell.trackLength * (1 - player.progress))
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            spacing: 8

            // A mode the player lacks keeps its place, so play stays centred.
            PlayerButton {
                shell: player.shell
                opacity: player.shell.shuffleMode !== "" ? 1 : 0
                enabled: opacity > 0
                icon: "shuffle"; iconSize: 17
                label: player.shell.tr("Shuffle")
                active: player.shell.shuffleMode === "On"
                foreground: player.shell.themeOnSurfaceVariant
                onClicked: player.shell.toggleShuffle()
            }
            PlayerButton {
                shell: player.shell
                icon: "previous"; iconSize: 20
                nudge: -1
                label: player.shell.tr("Previous track")
                onClicked: player.shell.queueTrackChange(-1)
            }
            PlayerButton {
                shell: player.shell
                width: 38; height: 38
                icon: player.shell.displayPlaying ? "pause" : "play"
                iconSize: 19
                filled: true
                label: player.shell.displayPlaying ? player.shell.tr("Pause") : player.shell.tr("Play")
                accent: player.shell.themeOnSurface
                contrastColor: player.shell.themeSurfaceLow
                onClicked: player.shell.togglePlayback()
            }
            PlayerButton {
                shell: player.shell
                icon: "next"; iconSize: 20
                nudge: 1
                label: player.shell.tr("Next track")
                onClicked: player.shell.queueTrackChange(1)
            }
            PlayerButton {
                shell: player.shell
                opacity: player.shell.loopMode !== "" ? 1 : 0
                enabled: opacity > 0
                icon: player.shell.loopMode === "Track" ? "repeatOne" : "repeat"; iconSize: 17
                label: player.shell.tr("Repeat")
                active: player.shell.loopMode === "Track" || player.shell.loopMode === "Playlist"
                foreground: player.shell.themeOnSurfaceVariant
                onClicked: player.shell.cycleLoop()
            }
        }
    }

    // ── Lyric line, volume and the control centre ───────────────────────────
    Item {
        anchors.left: cover.left
        anchors.right: column.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        height: 30
        transform: Rise { shell: player.shell; step: 2 }

        Rectangle {
            id: lyricStrip
            anchors.left: parent.left
            anchors.right: volumeIcon.left
            anchors.rightMargin: 12
            height: parent.height
            radius: height / 2
            antialiasing: true
            readonly property bool usable: player.shell.lyricsRoom
            readonly property color ink: player.shell.themeOnSurface
            color: Qt.rgba(ink.r, ink.g, ink.b, !usable ? 0 : stripMouse.containsMouse ? 0.13 : 0.07)
            Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
            Accessible.role: Accessible.Button
            Accessible.name: player.shell.tr("Show the whole lyrics")

            IslandIcon {
                id: stripIcon
                x: lyricStrip.usable ? 11 : -3
                anchors.verticalCenter: parent.verticalCenter
                name: lyricStrip.usable ? "lyrics" : "music"
                size: 16
                color: player.shell.themeOnSurfaceVariant
            }
            FadingText {
                anchors.left: stripIcon.right
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                opacity: lyricStrip.usable && player.shell.lyricFlying ? 0 : 1
                text: !lyricStrip.usable ? player.shell.playerName : player.shell.currentLyric || "♪"
                color: lyricStrip.usable ? player.shell.themeOnSurface : player.shell.themeOnSurfaceVariant
                fontFamily: player.shell.uiFont
                pixelSize: Tokens.text.label
                weight: lyricStrip.usable ? Font.DemiBold : Font.Medium
                horizontalAlignment: Text.AlignLeft
            }
            MouseArea {
                id: stripMouse
                anchors.fill: parent
                enabled: lyricStrip.usable
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: player.shell.openPanel("lyrics")
            }
        }

        IslandButton {
            id: volumeIcon
            anchors.right: volume.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 28; height: 28
            icon: player.shell.system.volumeIcon
            iconSize: 17
            label: player.shell.system.volumeMuted ? player.shell.tr("Unmute") : player.shell.tr("Mute")
            foreground: player.shell.themeOnSurfaceVariant
            onClicked: player.shell.system.toggleMute()
        }
        ThinSlider {
            id: volume
            anchors.right: center.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 92
            label: player.shell.tr("Volume")
            glides: true
            value: player.shell.system.volumeMuted ? 0 : player.shell.system.volume
            color: player.shell.themeOnSurface
            onMoved: (level) => player.shell.system.setVolume(level)
        }
        IslandButton {
            id: center
            // Its glyph, not its plate, ends where the column does.
            anchors.right: parent.right
            anchors.rightMargin: -6
            anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30
            icon: "sliders"; iconSize: 18
            label: player.shell.tr("Control centre")
            foreground: player.shell.themeOnSurfaceVariant
            onClicked: player.shell.openPanel("control")
        }
    }
}
