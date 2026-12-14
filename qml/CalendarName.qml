import QtQuick
import "tokens.js" as Tokens

// One of the account's calendars: its colour and its name, and whether Google
// refused to give it. Where it can be picked, a click makes it stand out: its
// colour gets the square its days have in the month.
Item {
    id: entry

    required property var shell
    // { name, loaded } (see Logic.parseCalendar), or null.
    required property var calendar
    property color tint: shell.themeOnSurface
    property bool pickable: false
    readonly property bool picked: pickable && calendar !== null && shell.marks.calendars.includes(calendar.name)

    implicitHeight: pickable ? 26 : 20

    LinkPlate {
        anchors.fill: parent
        visible: entry.pickable
        shell: entry.shell
        label: entry.shell.tr("Highlight %1", name.text)
        onClicked: entry.shell.marks.toggleCalendar(entry.calendar.name)
    }
    Rectangle {
        x: 12 - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20; radius: 6
        antialiasing: true
        color: entry.tint
        opacity: entry.picked ? 0.36 : 0
        scale: entry.picked ? 1 : 0.5
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
        Behavior on scale { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: entry.pickable ? 8 : 0
        width: 8; height: 8; radius: 4
        antialiasing: true
        color: entry.tint
    }
    NoteText {
        id: name
        shell: entry.shell
        color: entry.picked ? entry.shell.themeOnSurface : entry.shell.themeOnSurfaceVariant
        x: entry.pickable ? 30 : 16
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
        anchors.rightMargin: entry.pickable ? 8 : 0
        anchors.verticalCenter: parent.verticalCenter
        visible: entry.calendar?.loaded === false
        text: entry.shell.tr("Not loaded")
        color: entry.shell.toneFor(Tokens.tone.orange)
        font.pixelSize: Tokens.text.caption
    }
}
