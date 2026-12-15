import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// A row of the agenda (see Logic.agendaRows): the heading of a day, one of its
// events, which opens with a click, or a note about the day.
Item {
    id: row

    required property var shell
    required property var item
    // The bar of an event: its calendar's colour.
    property color tint: shell.themeOnSurface
    // Parts a day from the one before.
    property bool first: false
    readonly property string today: Logic.dayKey(shell.now)
    readonly property var event: item.entry?.event ?? null
    readonly property bool past: event !== null && !event.allDay && event.end < shell.now.getTime()
    readonly property bool happening: event !== null && !event.allDay
        && event.start <= shell.now.getTime() && event.end >= shell.now.getTime()
    readonly property real elapsed: happening
        ? Math.max(0, Math.min(1, (shell.now.getTime() - event.start) / Math.max(1, event.end - event.start))) : 0
    // Of a calendar that stands out.
    readonly property bool special: event !== null && shell.agenda.highlighted.some(calendar => calendar.id === event.calendar)
    readonly property real apart: item.kind === "day" && !first ? Tokens.agenda.apart : 0
    readonly property string title: {
        if (event)
            return event.title || shell.tr("Untitled")
        if (item.kind === "note")
            return item.note === "free" ? shell.tr("Nothing planned")
                : item.note === "partial" ? shell.tr("Some calendars could not be loaded") : shell.tr("Not loaded")
        if (item.key === today)
            return shell.tr("Today")
        if (item.key === Logic.addDays(today, 1))
            return shell.tr("Tomorrow")
        const day = shell.formatDate(Logic.dayStart(item.key), shell.tr("dddd, d MMMM"))
        return day.charAt(0).toUpperCase() + day.slice(1)
    }
    readonly property string detail: event === null ? ""
        : Logic.eventWhen(item.entry, shell.tr, shell.formatClock) + (event.place !== "" ? " · " + Logic.shortPlace(event.place) : "")

    signal opened()

    height: event ? Tokens.agenda.event : item.kind === "note" ? Tokens.agenda.note : Tokens.agenda.heading + apart

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        radius: 12
        antialiasing: true
        visible: row.special
        color: row.tint
        opacity: row.past ? 0.1 : 0.2
    }
    LinkPlate {
        id: plate
        anchors.fill: parent
        visible: row.event !== null
        shell: row.shell
        label: row.title + ", " + row.detail
        onClicked: row.opened()
    }
    // Its calendar's colour. Of one that is happening now, what is gone of it
    // is dim and what is left is not.
    Item {
        visible: row.event !== null
        x: 5 + (Tokens.agenda.bar - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Tokens.agenda.bar + (plate.hovered ? 1 : 0)
        height: parent.height - 10
        Behavior on width { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            antialiasing: true
            color: row.tint
            opacity: row.past ? 0.5 : row.happening ? 0.34 : 1
        }
        Rectangle {
            visible: row.happening
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(width, parent.height * (1 - row.elapsed))
            radius: width / 2
            antialiasing: true
            color: row.tint
        }
    }
    Column {
        x: row.event ? 16 : 5
        y: row.event ? (row.height - height) / 2 : row.apart + (row.height - row.apart - height) / 2
        width: row.width - x - 6
        opacity: row.past ? 0.55 : 1
        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: row.title
            color: row.item.kind === "note" ? row.shell.themeOnSurfaceVariant : row.shell.themeOnSurface
            font.family: row.shell.uiFont
            font.pixelSize: row.event ? Tokens.text.body : Tokens.text.label
            font.weight: row.item.kind === "note" ? Font.Medium : Font.DemiBold
            elide: Text.ElideRight
            maximumLineCount: 1
        }
        NoteText {
            shell: row.shell
            visible: row.event !== null
            width: parent.width
            text: row.detail
            font.pixelSize: Tokens.text.caption
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }
}
