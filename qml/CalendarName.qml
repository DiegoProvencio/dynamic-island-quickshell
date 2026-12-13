import QtQuick
import "tokens.js" as Tokens

// One of the account's calendars: its colour and its name, and whether Google
// refused to give it.
Item {
    id: entry

    required property var shell
    // { name, loaded } (see Logic.parseCalendar), or null.
    required property var calendar
    property color tint: shell.themeOnSurface

    implicitHeight: 20

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 8; height: 8; radius: 4
        antialiasing: true
        color: entry.tint
    }
    NoteText {
        id: name
        shell: entry.shell
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - (missing.visible ? missing.width + 8 : 0)
        // The main one is named after the account's address: not kept.
        text: entry.calendar ? entry.calendar.name || entry.shell.tr("Main calendar") : ""
        elide: Text.ElideRight
        maximumLineCount: 1
    }
    NoteText {
        id: missing
        shell: entry.shell
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: entry.calendar?.loaded === false
        text: entry.shell.tr("Not loaded")
        color: entry.shell.toneFor(Tokens.tone.orange)
        font.pixelSize: Tokens.text.caption
    }
}
