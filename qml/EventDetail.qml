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

    function open(url) {
        Qt.openUrlExternally(url)
        shell.closePanel()
    }

    Column {
        width: parent.width
        spacing: 10

        Text {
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
        }
    }
    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.space.panel
        spacing: 8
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
