import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// An event of the agenda, whole: what, when, where, whose, and its links. All
// of it was written by someone else: plain text, and only Google's addresses
// are opened (see Logic.calendarLink).
Item {
    id: detail

    required property var shell
    required property var event
    property color tint: shell.themeOnSurface
    readonly property string meet: Logic.calendarLink(event.meet)
    readonly property string link: Logic.calendarLink(event.link)

    // Its parts come up one after the other as it opens (the clock is in ms).
    property real clock: 0
    readonly property int span: Tokens.time.enter + 4 * Tokens.agenda.entrance.stagger
    function lift(part) {
        const t = Math.max(0, Math.min(1, (clock - part * Tokens.agenda.entrance.stagger) / Tokens.time.enter))
        return 1 - Math.pow(1 - t, 3)
    }
    Component.onCompleted: arrive.start()
    NumberAnimation { id: arrive; target: detail; property: "clock"; from: 0; to: detail.span; duration: detail.span }

    function open(url) {
        Qt.openUrlExternally(url)
        shell.closePanel()
    }

    Column {
        width: parent.width
        spacing: 10

        Text {
            opacity: detail.lift(0)
            transform: Translate { y: (1 - detail.lift(0)) * Tokens.agenda.entrance.distance }
            textFormat: Text.PlainText
            width: parent.width
            text: detail.event.title || detail.shell.tr("Untitled")
            color: detail.shell.themeOnSurface
            font.family: detail.shell.uiFont
            font.pixelSize: Tokens.text.title
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
        }
        Column {
            width: parent.width
            spacing: 2
            opacity: detail.lift(1)
            transform: Translate { y: (1 - detail.lift(1)) * Tokens.agenda.entrance.distance }
            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: Logic.eventDays(detail.event, detail.shell.tr, detail.shell.formatDate)
                color: detail.shell.themeOnSurface
                font.family: detail.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            NoteText {
                shell: detail.shell
                width: parent.width
                text: Logic.eventHours(detail.event, detail.shell.tr, detail.shell.formatClock)
                elide: Text.ElideRight
            }
        }
        NoteText {
            shell: detail.shell
            width: parent.width
            visible: text !== ""
            opacity: detail.lift(2)
            transform: Translate { y: (1 - detail.lift(2)) * Tokens.agenda.entrance.distance }
            text: detail.event.place
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        CalendarName {
            shell: detail.shell
            width: parent.width
            calendar: detail.shell.agenda.calendars.find(calendar => calendar.id === detail.event.calendar) ?? null
            tint: detail.tint
            opacity: detail.lift(3)
            transform: Translate { y: (1 - detail.lift(3)) * Tokens.agenda.entrance.distance }
        }
    }
    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.space.panel
        spacing: 8
        opacity: detail.lift(4)
        transform: Translate { y: (1 - detail.lift(4)) * Tokens.agenda.entrance.distance }
        Chip {
            shell: detail.shell
            visible: detail.meet !== ""
            accented: true
            text: detail.shell.tr("Join")
            label: detail.shell.tr("Join the video call")
            onClicked: detail.open(detail.meet)
        }
        Chip {
            shell: detail.shell
            visible: detail.link !== ""
            text: detail.shell.tr("Open in Google")
            onClicked: detail.open(detail.link)
        }
    }
}
