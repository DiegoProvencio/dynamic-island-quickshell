import QtQuick
import "tokens.js" as Tokens

// The cover of what sounds, as a button that opens the player: a note over it
// says so. It travels from the pill and to the player (see Traveller).
Item {
    id: button

    required property var shell

    width: Tokens.header.cover.size
    height: width
    scale: mouse.pressed ? 0.92 : mouse.containsMouse ? 1.06 : 1
    Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: shell.tr("Open the player")
    Accessible.onPressAction: shell.openPanel("player")

    CoverArt {
        id: art
        anchors.fill: parent
        shell: button.shell
        radius: Tokens.header.cover.corner
        visible: !button.shell.coverFlying
    }
    // Once it is in its place. Without a cover there is already a note.
    Rectangle {
        id: veil
        anchors.fill: parent
        radius: Tokens.header.cover.corner
        antialiasing: true
        color: Qt.rgba(0, 0, 0, mouse.containsMouse ? 0.55 : 0.42)
        Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
        visible: art.visible && art.loaded
        onVisibleChanged: if (visible) arrive.restart()
        NumberAnimation { id: arrive; target: veil; property: "opacity"; from: 0; to: 1; duration: Tokens.time.base }
        IslandIcon {
            anchors.centerIn: parent
            name: "music"
            size: 20
            color: "white"
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.shell.openPanel("player")
    }
}
