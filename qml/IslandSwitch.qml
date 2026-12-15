import QtQuick
import "tokens.js" as Tokens

// On/off switch.
Rectangle {
    id: control

    required property var shell
    property bool checked: false
    property string label: ""
    readonly property color ink: shell.themeOnSurface

    signal toggled()

    width: 44
    height: 26
    radius: 13
    antialiasing: true
    color: checked ? shell.toneFor(Tokens.tone.green) : Qt.rgba(ink.r, ink.g, ink.b, mouse.containsMouse ? 0.24 : 0.18)
    Behavior on color { ColorAnimation { duration: Tokens.time.base } }

    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.checked: checked
    Accessible.onPressAction: control.toggled()

    // It stretches half way, and while it is held, towards where it would go.
    Rectangle {
        property real travel: control.checked ? 1 : 0
        property real grip: mouse.pressed ? 4 : 0
        Behavior on travel { NumberAnimation { duration: Tokens.time.fill; easing.type: Easing.InOutQuad } }
        Behavior on grip { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }
        width: 20 + grip + 7 * Math.sin(Math.PI * travel)
        x: 3 + (control.width - 6 - width) * travel
        anchors.verticalCenter: parent.verticalCenter
        height: 20
        radius: 10
        antialiasing: true
        color: "white"
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -5
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: control.toggled()
    }
}
