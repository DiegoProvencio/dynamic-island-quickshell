import QtQuick
import "tokens.js" as Tokens

// Round, icon-only button with hover, press and accessibility feedback.
Item {
    id: button

    property string icon: "play"
    property real iconSize: 16
    property string label: ""
    property bool filled: false
    property color foreground: "white"
    property color accent: "white"
    property color contrastColor: "black"

    // Keeps an accent tint while a mode (shuffle, repeat…) is on.
    property bool active: false

    signal clicked()

    implicitWidth: 32
    implicitHeight: 32

    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: button.clicked()

    Rectangle {
        id: plate
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        radius: height / 2
        antialiasing: true
        scale: mouse.pressed ? 0.88 : (mouse.containsMouse && button.filled ? 1.06 : 1)
        color: button.filled
            ? (mouse.containsMouse ? Qt.lighter(button.accent, 1.08) : button.accent)
            : Qt.rgba(button.foreground.r, button.foreground.g, button.foreground.b,
                mouse.pressed ? 0.18 : (mouse.containsMouse ? 0.11 : 0))
        border.width: button.filled ? 0 : 1
        border.color: Qt.rgba(button.foreground.r, button.foreground.g, button.foreground.b,
            mouse.containsMouse ? 0.10 : 0)

        Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
        Behavior on border.color { ColorAnimation { duration: Tokens.time.quick } }

        IslandIcon {
            id: glyphIcon
            anchors.centerIn: parent
            name: button.icon
            size: button.iconSize
            color: button.filled ? button.contrastColor : button.active ? button.accent : button.foreground
            opacity: button.filled || button.active || mouse.containsMouse ? 1 : 0.82
            Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }

            // A changed glyph (play/pause, repeat) springs in from 80 %.
            onNameChanged: glyphPop.restart()
            NumberAnimation {
                id: glyphPop
                target: glyphIcon
                property: "scale"
                from: 0.8
                to: 1
                duration: Tokens.time.base
                easing.type: Easing.OutBack
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -3
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
