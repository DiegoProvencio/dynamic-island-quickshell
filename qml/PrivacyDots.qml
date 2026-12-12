pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// At the end of the pill, like a phone's: orange while an app listens to the
// microphone, violet while the screen is being shared. A ring calls the eye
// when one lights up; then it stays still, as it can be there for hours.
Column {
    id: dots

    required property var shell
    // Not where something else takes the end of the pill. In the control
    // centre it is the microphone's button that tells.
    property real shade: shell.expanded || shell.mode === "notice" || shell.mode === "timer" && shell.timerPillOpen ? 0 : 1
    Behavior on shade { NumberAnimation { duration: Tokens.time.quick } }

    opacity: shade * shell.detailsBaseOpacity
    spacing: 4

    Repeater {
        model: [
            { name: dots.shell.tr("Microphone in use"), tone: Tokens.tone.orange },
            { name: dots.shell.tr("Screen being shared"), tone: Tokens.tone.indigo }
        ]
        delegate: Item {
            id: dot
            required property int index
            required property var modelData
            readonly property bool on: index === 0 ? dots.shell.system.micHeard : dots.shell.system.screenShared
            readonly property color tone: dots.shell.toneFor(modelData.tone)
            // 0 (gone) to 1 (there).
            property real presence: on ? 1 : 0
            Behavior on presence {
                NumberAnimation { duration: dot.on ? 320 : Tokens.time.base; easing.type: dot.on ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 2.4 }
            }

            width: 6
            height: 6
            visible: presence > 0
            Accessible.role: Accessible.Indicator
            Accessible.name: modelData.name
            onOnChanged: if (on) call.restart()

            Rectangle {
                id: ring
                anchors.centerIn: parent
                width: 6; height: 6; radius: 3
                antialiasing: true
                color: dot.tone
                opacity: 0
            }
            Rectangle {
                anchors.fill: parent
                radius: 3
                antialiasing: true
                color: dot.tone
                scale: dot.presence
            }
            ParallelAnimation {
                id: call
                loops: 2
                NumberAnimation { target: ring; property: "scale"; from: 1; to: 3.4; duration: 900; easing.type: Easing.OutCubic }
                NumberAnimation { target: ring; property: "opacity"; from: 0.55; to: 0; duration: 900; easing.type: Easing.OutCubic }
            }
        }
    }
}
