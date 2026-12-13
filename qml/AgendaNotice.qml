import QtQuick
import "tokens.js" as Tokens

// What is wrong with the account, over an agenda that may be out of date, and
// the way out (see Logic.calendarNotice).
Rectangle {
    id: strip

    required property var shell
    // { text, action, label }, or null.
    required property var notice
    readonly property color ink: shell.themeOnSurface

    signal clicked()

    height: Tokens.agenda.notice
    radius: 14
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, 0.08)

    NoteText {
        shell: strip.shell
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.right: button.visible ? button.left : parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: strip.notice?.text ?? ""
        color: strip.ink
        font.pixelSize: Tokens.text.caption
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
    }
    Chip {
        id: button
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        height: 28
        shell: strip.shell
        visible: (strip.notice?.action ?? "") !== ""
        opacity: strip.enabled ? 1 : 0.5
        text: strip.notice?.label ?? ""
        onClicked: strip.clicked()
    }
}
