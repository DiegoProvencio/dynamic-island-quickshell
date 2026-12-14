pragma ComponentBehavior: Bound

import QtQuick
import "logic.js" as Logic
import "tokens.js" as Tokens

// Minutes to add, picked with a mouse's wheel: one number, and beside it the
// wheel that turns them as it is scrolled. Pressing takes the number. It goes
// round: after the last comes the first.
Rectangle {
    id: dial

    required property var shell
    property var steps: Tokens.dial.steps
    // Says that they are minutes, where nothing else does.
    property bool unit: false
    // Which one is in front, counting whole turns.
    property int aim: steps.indexOf(5)
    readonly property int minutes: steps[Logic.wrap(aim, steps.length)]

    signal picked(int minutes)

    implicitWidth: wheel.x + wheel.width + Tokens.dial.gap + window.width + Tokens.dial.end
    implicitHeight: Tokens.dial.height
    radius: height / 2
    antialiasing: true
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

    // Where the wheel is on its way to `aim`.
    property real turn: aim
    Behavior on turn { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    // The wheel, seen from the front: its ridges are closer and fainter
    // towards the top and the bottom. Each step moves it by one.
    Rectangle {
        id: wheel
        x: Tokens.dial.start
        anchors.verticalCenter: parent.verticalCenter
        width: 8; height: 18; radius: 4
        antialiasing: true
        color: Qt.rgba(dial.shell.themeOnSurface.r, dial.shell.themeOnSurface.g, dial.shell.themeOnSurface.b, 0.16)

        Repeater {
            model: 4
            Rectangle {
                required property int index
                readonly property real angle: (index - 2 + Math.ceil(dial.turn) - dial.turn) * Math.PI / 3
                x: 2; width: 4
                height: 1.5; radius: 0.75
                antialiasing: true
                y: wheel.height / 2 + Math.sin(angle) * 6.5 - height / 2
                opacity: 0.9 * Math.max(0, Math.cos(angle))
                color: dial.shell.themeOnSurface
            }
        }
    }

    // One number at rest; the next comes in as it leaves, the way the wheel
    // goes, with a line of its own.
    Item {
        id: window
        anchors.left: wheel.right
        anchors.leftMargin: Tokens.dial.gap
        width: Tokens.dial.digits + (dial.unit ? 3 + minutesUnit.advanceWidth : 0)
        height: parent.height
        scale: mouse.pressed ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

        Repeater {
            model: dial.steps.length
            Row {
                id: step
                required property int index
                // In steps from the front.
                readonly property real off: Logic.dialOffset(index, dial.turn, dial.steps.length)
                visible: opacity > 0
                opacity: Math.max(0, 1 - 1.25 * Math.abs(off))
                anchors.horizontalCenter: parent.horizontalCenter
                y: (window.height - height) / 2 + off * 16
                spacing: 3
                Text {
                    id: number
                    textFormat: Text.PlainText
                    text: "+" + dial.steps[step.index]
                    color: dial.shell.themeOnSurface
                    font.family: dial.shell.uiFont
                    font.pixelSize: Tokens.text.body
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                NoteText {
                    visible: dial.unit
                    anchors.baseline: number.baseline
                    shell: dial.shell
                    text: minutesUnit.text
                }
            }
        }
    }
    TextMetrics {
        id: minutesUnit
        font.family: dial.shell.uiFont
        font.pixelSize: Tokens.text.label
        font.weight: Font.Medium
        text: "min"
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
