import QtQuick
import "tokens.js" as Tokens

// Small text button. `accented` is for the one that matters in its row.
Rectangle {
    id: chip

    required property var shell
    property string text: ""
    // What it does, when the text alone does not say it.
    property string label: text
    property bool accented: false
    property color accent: shell.toneFor(Tokens.tone.blue)
    readonly property color ink: accented ? (shell.tideTheme ? "white" : shell.themeSurfaceLow) : shell.themeOnSurface

    signal clicked()

    implicitWidth: Math.ceil(content.implicitWidth) + 26
    implicitHeight: 30
    radius: height / 2
    antialiasing: true
    color: accented ? (mouse.containsMouse ? Qt.lighter(accent, 1.1) : accent)
        : Qt.rgba(ink.r, ink.g, ink.b, mouse.pressed ? 0.22 : mouse.containsMouse ? 0.17 : 0.09)
    scale: mouse.pressed ? 0.94 : 1
    Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
    Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: chip.clicked()

    Text {
        id: content
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: chip.text
        color: chip.ink
        font.family: chip.shell.uiFont
        font.pixelSize: Tokens.text.label
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.clicked()
    }
}
