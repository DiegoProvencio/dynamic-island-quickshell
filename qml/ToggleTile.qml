import QtQuick
import "tokens.js" as Tokens

// Quick toggle: its icon over its name, on a tile that takes a wash of its
// colour while it is on.
Rectangle {
    id: toggle

    required property var shell
    property string icon: "moon"
    property string caption: ""
    property bool active: false
    // The program behind it is not installed or not running.
    property bool available: true
    property color accent: shell.toneFor(Tokens.tone.blue)
    readonly property color ink: shell.themeOnSurface

    signal clicked()

    implicitHeight: Tokens.control.toggle
    visible: available
    radius: Tokens.radius.tile
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, mouse.pressed ? 0.16 : mouse.containsMouse ? 0.12 : 0.08)
    scale: mouse.pressed ? 0.95 : 1
    Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
    Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.CheckBox
    Accessible.name: caption
    Accessible.checked: active
    Accessible.onPressAction: toggle.clicked()

    FillDisc {
        id: wash
        radius: toggle.radius
        on: toggle.active
        tone: Qt.rgba(toggle.accent.r, toggle.accent.g, toggle.accent.b, mouse.containsMouse ? 0.4 : 0.32)
    }
    IslandIcon {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        scale: 1 + 0.12 * wash.jump
        name: toggle.icon
        size: 20
        color: toggle.active ? Qt.lighter(toggle.accent, 1.25) : toggle.ink
        Behavior on color { ColorAnimation { duration: Tokens.time.base } }
    }
    Text {
        textFormat: Text.PlainText
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 9
        x: 2
        width: parent.width - 4
        horizontalAlignment: Text.AlignHCenter
        text: toggle.caption
        color: toggle.active ? toggle.ink : toggle.shell.themeOnSurfaceVariant
        font.family: toggle.shell.uiFont
        // Five to a row, all of them a little smaller.
        font.pixelSize: Tokens.text.caption - (toggle.width < 80 ? 1 : 0)
        font.weight: Font.Medium
        elide: Text.ElideRight
        Behavior on color { ColorAnimation { duration: Tokens.time.base } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: toggle.clicked()
    }
}
