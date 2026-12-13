import Quickshell
import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// One list that scrolls: the day picked in the month and, after it, the next
// ones with events.
ListView {
    id: list

    required property var shell
    // The day it starts with, "YYYY-MM-DD".
    required property string day
    // The colour each calendar's own is drawn in (see CalendarView).
    required property var tints

    signal opened(var entry)

    onDayChanged: Qt.callLater(positionViewAtBeginning)

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    bottomMargin: Tokens.space.row
    // A sync only touches the rows that say something else: the one under the
    // pointer stays.
    model: ScriptModel {
        objectProp: "id"
        values: Logic.agendaRows(list.shell.agenda.index, list.shell.agenda.covers, list.shell.agenda.calendars, list.day, 40,
            list.shell, list.tints, entry => list.opened(entry), list.width)
    }
    delegate: AgendaRow {
        id: row
        required property int index
        required property var modelData
        readonly property var entry: modelData.entry ?? null
        shell: modelData.shell
        item: modelData
        first: modelData.first
        width: modelData.width
        tint: modelData.tint
        onOpened: modelData.open(row.entry)
    }
}
