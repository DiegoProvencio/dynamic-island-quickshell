pragma ComponentBehavior: Bound

import QtQuick
import "logic.js" as Logic
import "tokens.js" as Tokens

// A little drum of minutes, like a mouse's wheel: scrolling turns it, pressing
// it takes the one in front. It goes round: after the last comes the first.
Rectangle {
    id: dial

    required property var shell
    property var steps: Tokens.dial.steps
    // Which one is in front, counting whole turns.
    property int aim: steps.indexOf(5)
    readonly property int minutes: steps[Logic.wrap(aim, steps.length)]

    signal picked(int minutes)

    implicitWidth: 62
    implicitHeight: 28
    radius: height / 2
    antialiasing: true
    clip: true
    color: Qt.rgba(shell.themeOnSurface.r, shell.themeOnSurface.g, shell.themeOnSurface.b,
        mouse.pressed ? 0.22 : mouse.containsMouse ? 0.17 : 0.09)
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

    // Where the drum is on its way to `aim`.
    property real turn: aim
    Behavior on turn { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    Item {
        id: drum
        width: 30
        height: parent.height
        scale: mouse.pressed ? 0.94 : 1
        Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

        Repeater {
            model: dial.steps.length
            Text {
                id: step
                required property int index
                // In steps from the front, down the drum.
                readonly property real off: Logic.dialOffset(index, dial.turn, dial.steps.length)
                readonly property real angle: Math.max(-1, Math.min(1, off * 0.62)) * Math.PI / 2
                visible: Math.abs(off) < 1.6
                textFormat: Text.PlainText
                anchors.right: parent.right
                y: (drum.height - height) / 2 - Math.sin(angle) * drum.height * 0.42
                opacity: Math.pow(Math.cos(angle), 1.6)
                transformOrigin: Item.Right
                scale: 0.6 + 0.4 * Math.cos(angle)
                text: "+" + dial.steps[index]
                color: dial.shell.themeOnSurface
                font.family: dial.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
    }
    Text {
        x: drum.width + 4
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: "min"
        color: dial.shell.themeOnSurfaceVariant
        font.family: dial.shell.uiFont
        font.pixelSize: Tokens.text.caption
        font.weight: Font.Medium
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
