import QtQuick
import "tokens.js" as Tokens

// The countdown; with the pointer on it the pill widens and its buttons join
// in. The rest of the pill opens the control centre, where the timer lives.
ModeView {
    id: view
    modeName: "timer"

    TimerReadout {
        id: readout
        shell: view.shell
        anchors.verticalCenter: parent.verticalCenter
        // Centred until the buttons come.
        x: view.shell.timerPillOpen ? 18 : (view.width - width) / 2
        Behavior on x { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        enabled: view.shell.timerPillOpen
        opacity: view.shell.timerPillOpen ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }

        Chip {
            shell: view.shell
            anchors.verticalCenter: parent.verticalCenter
            height: 26
            text: "+5"
            label: view.shell.tr("Add five minutes")
            onClicked: view.shell.extendTimer(300)
        }
        IslandButton {
            anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30
            icon: view.shell.timerPaused ? "play" : "pause"
            iconSize: 17
            label: view.shell.timerPaused ? view.shell.tr("Resume the timer") : view.shell.tr("Pause the timer")
            foreground: view.shell.themeOnSurface
            onClicked: view.shell.toggleTimer()
        }
        IslandButton {
            anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30
            icon: "close"
            iconSize: 16
            label: view.shell.tr("Cancel the timer")
            foreground: view.shell.themeOnSurface
            onClicked: view.shell.cancelTimer()
        }
    }
}
