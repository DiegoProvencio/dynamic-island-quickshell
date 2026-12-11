pragma ComponentBehavior: Bound

import QtQuick

ModeView {
    id: view
    modeName: "clock"
    anchors.fill: parent

    FadingText {
        anchors.centerIn: parent
        width: parent.width - 24
        height: 18
        text: view.shell.formatClock(view.shell.now, view.shell.hovered)
        color: view.shell.themeOnSurface
        fontFamily: view.shell.uiFont
        pixelSize: 14
        weight: Font.DemiBold
        tabular: true
    }
}
