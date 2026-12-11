pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects

ModeView {
    id: mediaExpanded
    modeName: "player"
    fadeDuration: 220
    // The island card's current size: the cover and spectrum follow it.
    required property real cardWidth
    required property real cardHeight

    function playerCoverSize() {
        return Math.max(52, Math.min(96, (cardWidth - 36) * 0.21, cardHeight - 36))
    }

    function playerCavaWidth() {
        const contentWidth = cardWidth - 36
        const controlReserve = contentWidth - playerCoverSize() - 30 - 190
        return Math.max(44, Math.min(108, contentWidth * 0.24, controlReserve))
    }

    anchors.fill: parent
    anchors.margins: 18
    readonly property real progress: seekMouse.pressed ? seekMouse.fraction : mediaExpanded.shell.trackLength > 0
        ? Math.max(0, Math.min(1, mediaExpanded.shell.trackPosition / mediaExpanded.shell.trackLength)) : 0

    Item {
        id: playerTop
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 132

        Item {
            id: cover
            width: mediaExpanded.playerCoverSize()
            height: width
            anchors.verticalCenter: parent.verticalCenter

            RectangularGlow {
                x: 0; y: 5
                width: parent.width; height: parent.height
                glowRadius: 12
                spread: 0
                cornerRadius: coverFrame.radius + glowRadius
                color: Qt.rgba(0, 0, 0, 0.42)
            }

            Rectangle {
                id: coverFrame
                anchors.fill: parent
                radius: 18
                antialiasing: true
                color: "#2c2c2e"
                gradient: mediaExpanded.shell.tideTheme ? null : coverPlaceholderGradient
                Gradient {
                    id: coverPlaceholderGradient
                    GradientStop { position: 0.0; color: mediaExpanded.shell.blendTint(mediaExpanded.shell.themeSurface, mediaExpanded.shell.trackPrimary, 0.38) }
                    GradientStop { position: 1.0; color: mediaExpanded.shell.blendTint(mediaExpanded.shell.themeSurfaceLow, mediaExpanded.shell.trackTertiary, 0.22) }
                }

                IslandIcon {
                    anchors.centerIn: parent
                    name: "music"
                    size: parent.width * 0.38
                    color: mediaExpanded.shell.themeOnSurface
                    opacity: coverThumbnail.status === Image.Ready ? 0 : 0.55
                }
            }

            Image {
                id: coverThumbnail
                anchors.fill: parent
                source: mediaExpanded.shell.albumArtUrl
                sourceSize: Qt.size(256, 256)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                mipmap: true
                visible: false
            }

            // Same URL and sourceSize as coverThumbnail, so
            // Qt's image cache hands it over at once.
            Repeater {
                id: coverPreloads
                model: 2
                Image {
                    required property int index
                    source: index === 0 ? mediaExpanded.shell.previousArtUrl : mediaExpanded.shell.nextArtUrl
                    sourceSize: Qt.size(256, 256)
                    asynchronous: true
                    visible: false
                    width: 1; height: 1
                }
            }
            Rectangle {
                id: thumbnailMask
                anchors.fill: parent
                radius: coverFrame.radius
                visible: false
                color: "white"
            }
            OpacityMask {
                anchors.fill: parent
                source: coverThumbnail
                maskSource: thumbnailMask
                opacity: coverThumbnail.status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            }
            Rectangle {
                anchors.fill: parent
                radius: coverFrame.radius
                color: "transparent"
                antialiasing: true
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)
            }
        }

        Column {
            id: mediaInfo
            anchors.left: cover.right
            anchors.leftMargin: 16
            anchors.right: mediaSpectrum.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: mediaExpanded.shell.trackTitle || "Reproduciendo"
                color: mediaExpanded.shell.themeOnSurface
                font.family: mediaExpanded.shell.uiFont
                font.pixelSize: 15
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                textFormat: Text.PlainText
                width: parent.width
                topPadding: 1
                text: mediaExpanded.shell.trackArtist || "Artista desconocido"
                color: mediaExpanded.shell.themeOnSurfaceVariant
                font.family: mediaExpanded.shell.uiFont
                font.pixelSize: 12
                font.weight: Font.Medium
                opacity: mediaExpanded.shell.trackArtist ? 0.9 : 0.55
                elide: Text.ElideRight
            }

            Item { width: 1; height: 11 }

            Item {
                id: seekBar
                width: parent.width
                height: 10
                readonly property bool active: seekMouse.containsMouse || seekMouse.pressed

                Rectangle {
                    id: progressTrack
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: seekBar.active ? 6 : 4
                    radius: height / 2
                    antialiasing: true
                    color: Qt.rgba(1, 1, 1, mediaExpanded.shell.tideTheme ? 0.16 : 0.14)
                    Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: Math.max(parent.height, parent.width * mediaExpanded.progress)
                        height: parent.height
                        radius: parent.radius
                        antialiasing: true
                        visible: mediaExpanded.shell.trackLength > 0
                        color: mediaExpanded.shell.themeOnSurface
                        gradient: mediaExpanded.shell.tideTheme ? null : progressGradient
                        Gradient {
                            id: progressGradient
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: mediaExpanded.shell.trackPrimary }
                            GradientStop { position: 1.0; color: Qt.lighter(mediaExpanded.shell.trackTertiary, 1.08) }
                        }
                        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    }
                }

                Rectangle {
                    x: progressTrack.width * mediaExpanded.progress - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: seekBar.active ? 13 : 9
                    height: width
                    radius: width / 2
                    antialiasing: true
                    color: mediaExpanded.shell.themeOnSurface
                    visible: mediaExpanded.shell.trackLength > 0
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.42
                        height: width
                        radius: width / 2
                        color: mediaExpanded.shell.trackPrimary
                        opacity: seekBar.active ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }
                }

                MouseArea {
                    id: seekMouse
                    anchors.fill: parent
                    anchors.topMargin: -6
                    anchors.bottomMargin: -6
                    hoverEnabled: true
                    enabled: mediaExpanded.shell.trackLength > 0
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    property real fraction: 0
                    function track(x) { fraction = Math.max(0, Math.min(1, x / seekBar.width)) }
                    onPressed: (mouse) => track(mouse.x)
                    onPositionChanged: (mouse) => { if (pressed) track(mouse.x) }
                    onReleased: mediaExpanded.shell.seekToFraction(fraction)
                }
            }

            Item {
                width: parent.width
                height: 16
                Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    text: mediaExpanded.shell.formatTime(mediaExpanded.progress * mediaExpanded.shell.trackLength)
                    color: mediaExpanded.shell.themeOnSurfaceVariant
                    font.family: mediaExpanded.shell.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    font.features: { "tnum": 1 }
                    opacity: 0.8
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    text: mediaExpanded.shell.trackLength > 0 ? "\u2212" + mediaExpanded.shell.formatTime(mediaExpanded.shell.trackLength * (1 - mediaExpanded.progress)) : "—"
                    color: mediaExpanded.shell.themeOnSurfaceVariant
                    font.family: mediaExpanded.shell.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    font.features: { "tnum": 1 }
                    opacity: 0.8
                }
            }

            Item { width: 1; height: 6 }

            Item {
                width: parent.width
                height: 36

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: -4
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    IslandButton {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 32
                        icon: "previous"
                        iconSize: mediaExpanded.shell.tideTheme ? 19 : 16
                        label: "Canción anterior"
                        foreground: mediaExpanded.shell.themeOnSurface
                        onClicked: mediaExpanded.shell.queueTrackChange(-1)
                    }
                    IslandButton {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 38; height: 38
                        icon: mediaExpanded.shell.displayPlaying ? "pause" : "play"
                        iconSize: mediaExpanded.shell.tideTheme ? 24 : 17
                        filled: !mediaExpanded.shell.tideTheme
                        label: mediaExpanded.shell.displayPlaying ? "Pausar" : "Reproducir"
                        accent: mediaExpanded.shell.themeOnSurface
                        contrastColor: mediaExpanded.shell.themeSurfaceLow
                        foreground: mediaExpanded.shell.themeOnSurface
                        onClicked: mediaExpanded.shell.togglePlayback()
                    }
                    IslandButton {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 32
                        icon: "next"
                        iconSize: mediaExpanded.shell.tideTheme ? 19 : 16
                        label: "Canción siguiente"
                        foreground: mediaExpanded.shell.themeOnSurface
                        onClicked: mediaExpanded.shell.queueTrackChange(1)
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: -3
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    IslandButton {
                        width: 28; height: 28
                        icon: "volumeLow"
                        iconSize: 16
                        label: "Bajar volumen"
                        foreground: mediaExpanded.shell.themeOnSurfaceVariant
                        onClicked: mediaExpanded.shell.changeVolume(-0.05)
                    }
                    IslandButton {
                        width: 28; height: 28
                        icon: "volumeHigh"
                        iconSize: 16
                        label: "Subir volumen"
                        foreground: mediaExpanded.shell.themeOnSurfaceVariant
                        onClicked: mediaExpanded.shell.changeVolume(0.05)
                    }
                }
            }
        }

        SpectrumBars {
            id: mediaSpectrum
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 10
            width: mediaExpanded.playerCavaWidth()
            height: 70
            levels: mediaExpanded.shell.cavaLevels
            barCount: 12
            gap: Math.max(2, width / 30)
            maxHeight: height
            minimumHeight: 4
            amplitudeScale: height / 100
            primary: mediaExpanded.shell.tideTheme && !mediaExpanded.shell.musicPlaying ? mediaExpanded.shell.tideVioletPaused : mediaExpanded.shell.accentPrimary
            secondary: mediaExpanded.shell.tideTheme && !mediaExpanded.shell.musicPlaying ? mediaExpanded.shell.tideVioletPaused : mediaExpanded.shell.accentSecondary
            tertiary: mediaExpanded.shell.tideTheme && !mediaExpanded.shell.musicPlaying ? mediaExpanded.shell.tideVioletPaused : mediaExpanded.shell.accentTertiary
        }

        // Playback modes and other panels, under the spectrum.
        Row {
            anchors.horizontalCenter: mediaSpectrum.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            spacing: 0
            IslandButton {
                visible: mediaExpanded.shell.shuffleMode !== ""
                width: 27; height: 28
                icon: "shuffle"; iconSize: 16
                label: "Reproducción aleatoria"
                active: mediaExpanded.shell.shuffleMode === "On"
                foreground: mediaExpanded.shell.themeOnSurfaceVariant
                accent: mediaExpanded.shell.accentPrimary
                onClicked: mediaExpanded.shell.toggleShuffle()
            }
            IslandButton {
                visible: mediaExpanded.shell.loopMode !== ""
                width: 27; height: 28
                icon: mediaExpanded.shell.loopMode === "Track" ? "repeatOne" : "repeat"; iconSize: 16
                label: "Repetir"
                active: mediaExpanded.shell.loopMode === "Track" || mediaExpanded.shell.loopMode === "Playlist"
                foreground: mediaExpanded.shell.themeOnSurfaceVariant
                accent: mediaExpanded.shell.accentPrimary
                onClicked: mediaExpanded.shell.cycleLoop()
            }
            IslandButton {
                visible: mediaExpanded.shell.lyricsSynced
                width: 27; height: 28
                icon: "lyrics"; iconSize: 16
                label: "Ver letra completa"
                foreground: mediaExpanded.shell.themeOnSurfaceVariant
                onClicked: mediaExpanded.shell.openPanel("lyrics")
            }
            IslandButton {
                width: 27; height: 28
                icon: "sliders"; iconSize: 16
                label: "Centro de control"
                foreground: mediaExpanded.shell.themeOnSurfaceVariant
                onClicked: mediaExpanded.shell.openPanel("control")
            }
        }
    }

    // Current synced lyric line, under the player.
    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 22
        opacity: mediaExpanded.shell.showLyrics ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 220 } }

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: -6
            width: parent.width
            height: 1
            color: Qt.rgba(mediaExpanded.shell.themeOnSurface.r, mediaExpanded.shell.themeOnSurface.g, mediaExpanded.shell.themeOnSurface.b, 0.08)
        }
        FadingText {
            anchors.fill: parent
            anchors.topMargin: 2
            text: mediaExpanded.shell.currentLyric !== "" ? mediaExpanded.shell.currentLyric : "♪"
            color: mediaExpanded.shell.tideTheme ? mediaExpanded.shell.themeOnSurface : Qt.lighter(mediaExpanded.shell.trackPrimary, 1.15)
            fontFamily: mediaExpanded.shell.uiFont
            pixelSize: 13
            weight: Font.DemiBold
        }
    }
}
