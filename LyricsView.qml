pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects

// Full synced lyrics. The active line stays centred; click a line to seek.
Item {
    id: lyrics

    required property var shell

    Item {
        id: headerBar
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 24; rightMargin: 18; topMargin: 16 }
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
                color: lyrics.shell.themeOnSurface
                font.family: lyrics.shell.uiFont
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: lyrics.shell.trackArtist
                color: lyrics.shell.themeOnSurfaceVariant
                font.family: lyrics.shell.uiFont
                font.pixelSize: 11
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
                label: lyrics.shell.displayPlaying ? "Pausar" : "Reproducir"
                foreground: lyrics.shell.themeOnSurface
                onClicked: lyrics.shell.togglePlayback()
            }
            IslandButton {
                icon: "close"
                label: "Volver al reproductor"
                foreground: lyrics.shell.themeOnSurface
                onClicked: lyrics.shell.openPanel("")
            }
        }
    }

    Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        visible: !lyrics.shell.lyricsSynced
        text: "Sin letra sincronizada"
        color: lyrics.shell.themeOnSurfaceVariant
        font.family: lyrics.shell.uiFont
        font.pixelSize: 14
        font.weight: Font.Medium
    }

    ListView {
        id: list
        anchors { left: parent.left; right: parent.right; top: headerBar.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 6; bottomMargin: 10 }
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
            text: modelData.text || "♪"
            wrapMode: Text.WordWrap
            color: lyrics.shell.themeOnSurface
            opacity: current ? 1 : lineMouse.containsMouse ? 0.7 : 0.34
            scale: current ? 1 : 0.95
            transformOrigin: Item.Left
            font.family: lyrics.shell.uiFont
            font.pixelSize: 19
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
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.18; color: "white" }
            GradientStop { position: 0.8; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
