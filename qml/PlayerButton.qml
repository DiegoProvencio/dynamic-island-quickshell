import QtQuick

// A button in the player's row of controls.
IslandButton {
    required property var shell

    anchors.verticalCenter: parent?.verticalCenter
    width: 34
    height: 34
    foreground: shell.themeOnSurface
    accent: shell.accentPrimary
}
