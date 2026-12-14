import QtQuick

// Icon button on a plate of its own, as tall as the sliders it stands by.
Rectangle {
    id: tile

    required property var shell
    property alias icon: button.icon
    property alias label: button.label

    signal clicked()

    width: 40; height: 40; radius: 20
    antialiasing: true
    color: Qt.rgba(shell.themeOnSurface.r, shell.themeOnSurface.g, shell.themeOnSurface.b, 0.09)
    IslandButton {
        id: button
        anchors.fill: parent
        iconSize: 19
        foreground: tile.shell.themeOnSurface
        onClicked: tile.clicked()
    }
}
