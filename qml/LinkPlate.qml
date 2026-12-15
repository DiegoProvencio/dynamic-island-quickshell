import QtQuick
import "tokens.js" as Tokens

// Lights up behind a text that opens something. Among tiles it takes their
// measures: it must line up with them.
Rectangle {
    id: link

    required property var shell
    property string label: ""
    readonly property color ink: shell.themeOnSurface
    readonly property alias hovered: mouse.containsMouse

    signal clicked()

    radius: 12
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, mouse.pressed ? 0.14 : mouse.containsMouse ? 0.09 : 0)
    Behavior on color { ColorAnimation { duration: Tokens.time.quick } }

    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: link.clicked()

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: link.clicked()
    }
}
