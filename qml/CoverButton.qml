import QtQuick
import "tokens.js" as Tokens

// The cover of what sounds, as a button that opens the player. It travels from
// the pill and to the player (see Traveller).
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
        anchors.fill: parent
        shell: button.shell
        radius: Tokens.header.cover.corner
        visible: !button.shell.coverFlying
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.shell.openPanel("player")
    }
}
