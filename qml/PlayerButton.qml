import QtQuick
import "tokens.js" as Tokens

// A button in the player's row of controls.
IslandButton {
    id: button

    required property var shell

    anchors.verticalCenter: parent?.verticalCenter
    width: 34
    height: 34
    foreground: shell.themeOnSurface
    accent: shell.accentPrimary

    // A mode that is on, said by more than its colour.
    Rectangle {
        width: 4; height: 4; radius: 2
        antialiasing: true
        anchors.horizontalCenter: parent.horizontalCenter
        y: (parent.height + button.iconSize) / 2 + 2
        color: button.accent
        opacity: button.active ? 1 : 0
        scale: button.active ? 1 : 0.3
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
        Behavior on scale { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    }
}
