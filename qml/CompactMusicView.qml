pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects

// Minimal: the current lyric line alone; without one
// (no synced lyrics, or an instrumental gap) the cover
// and the title. The card is sized to fit (musicPillWidth).
ModeView {
    id: view
    modeName: "music"
    anchors.fill: parent
    anchors.leftMargin: view.shell.showingLyricLine ? 18 : 8
    anchors.rightMargin: 18

    Item {
        id: pillCover
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: view.shell.showingLyricLine ? 0 : view.shell.musicCoverSize
        height: view.shell.musicCoverSize
        opacity: view.shell.showingLyricLine ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            antialiasing: true
            color: Qt.rgba(view.shell.themeOnSurface.r, view.shell.themeOnSurface.g, view.shell.themeOnSurface.b, 0.12)
            IslandIcon {
                anchors.centerIn: parent
                name: "music"
                size: 16
                color: view.shell.themeOnSurface
                opacity: 0.7
            }
        }
        // Same URL and sourceSize as the player's cover, so Qt's image
        // cache shares it.
        Image {
            id: coverThumbnail
            anchors.fill: parent
            source: view.shell.albumArtUrl
            sourceSize: Qt.size(256, 256)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            mipmap: true
            visible: false
        }
        Rectangle { id: pillCoverMask; anchors.fill: parent; radius: height / 2; visible: false }
        OpacityMask {
            anchors.fill: parent
            source: coverThumbnail
            maskSource: pillCoverMask
            visible: coverThumbnail.status === Image.Ready
        }
    }

    FadingText {
        anchors.left: pillCover.right
        anchors.leftMargin: view.shell.showingLyricLine ? 0 : 10
        anchors.right: pillTimer.visible ? pillTimer.left : parent.right
        anchors.rightMargin: pillTimer.visible ? 12 : 0
        anchors.verticalCenter: parent.verticalCenter
        height: 18
        text: view.shell.musicPillText
        color: view.shell.themeOnSurface
        fontFamily: view.shell.uiFont
        pixelSize: 13
        weight: Font.DemiBold
    }

    LevelRing {
        id: pillTimer
        visible: view.shell.timerActive
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20
        thickness: 3
        value: view.shell.timerFraction
        color: view.shell.toneFor("#ff9f0a")
    }
}
