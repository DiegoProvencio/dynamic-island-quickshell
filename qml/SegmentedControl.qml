pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// A choice between a few exclusive modes: one plate slides to the chosen one.
Rectangle {
    id: control

    required property var shell
    // [{ key, label }], in order.
    property var options: []
    // The chosen key; none is marked while it is unknown.
    property string value: ""
    readonly property int current: options.findIndex(option => option.key === value)
    readonly property real cell: (width - 6) / Math.max(1, options.length)
    readonly property color ink: shell.themeOnSurface

    signal picked(string key)

    implicitHeight: 36
    radius: height / 2
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, 0.07)

    Rectangle {
        // Where it was last, so it fades out in place.
        property int place: 0
        x: 3 + place * control.cell
        y: 3
        width: control.cell
        height: parent.height - 6
        radius: height / 2
        antialiasing: true
        color: Qt.rgba(control.ink.r, control.ink.g, control.ink.b, 0.19)
        opacity: control.current >= 0 ? 1 : 0
        Binding on place {
            when: control.current >= 0
            value: control.current
            restoreMode: Binding.RestoreNone
        }
        Behavior on x {
            enabled: control.visible
            SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.2 }
        }
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
    }

    Repeater {
        model: control.options.length
        delegate: Item {
            id: option
            required property int index
            readonly property var entry: control.options[index]
            readonly property bool chosen: index === control.current
            x: 3 + index * control.cell
            width: control.cell
            height: control.height

            Accessible.role: Accessible.RadioButton
            Accessible.name: entry.label
            Accessible.checked: chosen
            Accessible.onPressAction: control.picked(entry.key)

            Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: option.entry.label
                color: option.chosen || mouse.containsMouse ? control.shell.themeOnSurface : control.shell.themeOnSurfaceVariant
                scale: mouse.pressed ? 0.95 : 1
                font.family: control.shell.uiFont
                font.pixelSize: Tokens.text.label
                font.weight: Font.DemiBold
                Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
                Behavior on scale { NumberAnimation { duration: Tokens.time.quick } }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: control.picked(option.entry.key)
            }
        }
    }
}
