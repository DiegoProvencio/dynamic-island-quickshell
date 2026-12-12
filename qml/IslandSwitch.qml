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

    Rectangle {
        x: control.checked ? parent.width - width - 3 : 3
        anchors.verticalCenter: parent.verticalCenter
        width: mouse.pressed ? 24 : 20
        height: 20
        radius: 10
        antialiasing: true
        color: "white"
        // Together: held at the far end, it stretches without leaving it.
        Behavior on x { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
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
