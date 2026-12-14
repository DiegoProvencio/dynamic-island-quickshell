pragma ComponentBehavior: Bound

import QtQuick
import "logic.js" as Logic
import "tokens.js" as Tokens

// Minutes to add, as a wheel of numbers: the one in front and, greyer and cut
// in half by the edges, the next above and the one before below. Scrolling
// turns it, pressing takes the one in front. It goes round: after the last
// comes the first.
Rectangle {
    id: dial

    required property var shell
    property var steps: Tokens.dial.steps
    // Without a plate of its own: the numbers are cut by the pill it is in.
    property bool plain: false
    // Says that they are minutes, where nothing else does.
    property bool unit: false
    // Which one is in front, counting whole turns.
    property int aim: steps.indexOf(5)
    readonly property int minutes: steps[Logic.wrap(aim, steps.length)]

    signal picked(int minutes)

    implicitWidth: row.width + 2 * Tokens.dial.side
    implicitHeight: Tokens.dial.height
    radius: height / 2
    antialiasing: true
    color: Qt.rgba(shell.themeOnSurface.r, shell.themeOnSurface.g, shell.themeOnSurface.b,
        plain ? 0 : mouse.pressed ? 0.22 : mouse.containsMouse ? 0.17 : 0.09)
    Behavior on color { ColorAnimation { duration: Tokens.time.quick } }

    Accessible.role: Accessible.SpinBox
    Accessible.name: shell.tr("Add %1 min", minutes)
    Accessible.onIncreaseAction: aim += 1
    Accessible.onDecreaseAction: aim -= 1
    Accessible.onPressAction: picked(minutes)

    // Half a notch is as far as a touchpad goes without a step.
    property real travel: 0
    function roll(delta) {
        travel += delta
        const notches = Math.trunc(travel / 120)
        travel -= notches * 120
        aim += notches
    }

    // Where it is on its way to `aim`.
    property real turn: aim
    Behavior on turn { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        height: parent.height
        spacing: Tokens.dial.gap

        Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: "+"
            color: mouse.containsMouse ? dial.shell.themeOnSurface : dial.shell.themeOnSurfaceVariant
            Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
            font.family: dial.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
        }
        Item {
            id: window
            width: Tokens.dial.digits
            height: parent.height
            clip: true

            Repeater {
                model: dial.steps.length
                Text {
                    required property int index
                    // In steps from the front: at 1 it is half out.
                    readonly property real off: Logic.dialOffset(index, dial.turn, dial.steps.length)
                    readonly property real away: Math.min(1, Math.abs(off))
                    visible: Math.abs(off) < 1.7
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (window.height - height) / 2 - off * window.height * 0.45
                    scale: 1 - 0.16 * away
                    opacity: 1 - (mouse.containsMouse ? 0.4 : 0.6) * away
                    textFormat: Text.PlainText
                    text: dial.steps[index]
                    color: dial.shell.themeOnSurface
                    font.family: dial.shell.uiFont
                    font.pixelSize: Tokens.text.body
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
            }
        }
        NoteText {
            visible: dial.unit
            anchors.verticalCenter: parent.verticalCenter
            shell: dial.shell
            text: "min"
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: dial.picked(dial.minutes)
        onWheel: wheel => dial.roll(wheel.angleDelta.y)
    }
}
