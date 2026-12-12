import QtQuick

ModeView {
    id: view
    modeName: "timer"

    TimerReadout {
        shell: view.shell
        anchors.centerIn: parent
    }
}
