pragma ComponentBehavior: Bound

import QtQuick

ModeView {
    id: view
    modeName: "timer"
    anchors.centerIn: parent
    width: timerRow.width
    height: timerRow.height
    // Dimmed while paused.
    opacity: activeContent ? (view.shell.timerPaused ? 0.55 : 1) : 0

    Row {
        id: timerRow
        spacing: 10
        LevelRing {
            anchors.verticalCenter: parent.verticalCenter
            width: 22; height: 22
            thickness: 3
            value: view.shell.timerFraction
            color: view.shell.toneFor("#ff9f0a")
        }
        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: view.shell.formatTime(view.shell.timerSeconds)
            color: view.shell.toneFor("#ff9f0a")
            font.family: view.shell.uiFont
            font.pixelSize: 15
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }
}
