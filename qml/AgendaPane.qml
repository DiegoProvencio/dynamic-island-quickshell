pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The right column of the calendar with Google Calendar: the agenda, and in
// its place an event or the account (shell.calendarPage), that slide in over
// it as the pages of the control centre do. What is known stays
// in sight whatever happens to the account; what is wrong goes above it.
Item {
    id: pane

    required property var shell
    // The day picked in the month.
    required property string day
    required property var tints
    readonly property var agenda: shell.agenda
    readonly property string page: shell.calendarPage
    property alias still: pages.still
    PageSlide { id: pages; page: pane.page }
    readonly property bool loaded: agenda.covers !== null
    // The event open: a sync brings it up to date, but if it takes it away it
    // stays as it was. With the account gone there is nothing to stay for.
    property var event: null
    readonly property var events: agenda.events
    onEventsChanged: Qt.callLater(followEvent)   // `loaded` may not have followed yet
    function followEvent() {
        if (event === null)
            return
        event = events.find(entry => entry.id === event.id && entry.calendar === event.calendar) ?? (loaded ? event : null)
        if (event === null && page === "event")
            shell.calendarPage = ""
    }

    readonly property var notice: Logic.calendarNotice(agenda.account, agenda.signingIn, loaded, agenda.calendars, shell.tr)
    // The strip slides in and out; while it folds away it keeps what it said.
    property var heldNotice: null
    onNoticeChanged: if (notice !== null) heldNotice = notice
    Component.onCompleted: {
        heldNotice = notice
        shownDay = day
    }
    property real noticeShown: loaded && notice !== null ? 1 : 0
    Behavior on noticeShown { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    // Another day leaves and comes in, as the ring goes to it in the month.
    property string shownDay: ""
    onDayChanged: {
        if (shownDay === "")
            shownDay = day
        else
            turn.restart()
    }
    SequentialAnimation {
        id: turn
        NumberAnimation { target: days; property: "opacity"; to: 0; duration: Tokens.time.out }
        ScriptAction { script: pane.shownDay = pane.day }
        NumberAnimation { target: days; property: "opacity"; to: 1; duration: Tokens.time.enter; easing.type: Easing.OutCubic }
    }
    readonly property bool syncing: agenda.task === "sync"
    // The line under the title, for what needs nobody.
    readonly property string caption: {
        if (syncing && loaded)
            return shell.tr("Syncing…")
        if (agenda.state !== "offline" || !loaded || notice)
            return ""
        const ago = Logic.formatAgo((shell.now.getTime() - agenda.syncedAt) / 1000, shell.tr)
        return ago !== "" ? shell.tr("Offline · %1", ago) : shell.tr("Offline")
    }

    function act(action) {
        if (action === "login")
            agenda.login()
        else if (action === "sync" || action === "unlock")
            agenda.unlock()
    }

    Item {
        id: head
        y: 18
        width: parent.width
        height: 32

        Column {
            x: 5 + pages.mainX
            width: parent.width - buttons.width - 9
            anchors.verticalCenter: parent.verticalCenter
            opacity: 1 - pages.gone
            visible: opacity > 0
            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: pane.shell.tr("Agenda")
                color: pane.shell.themeOnSurface
                font.family: pane.shell.uiFont
                font.pixelSize: Tokens.text.title
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            NoteText {
                shell: pane.shell
                width: parent.width
                visible: text !== ""
                text: pane.caption
                font.pixelSize: Tokens.text.caption
                elide: Text.ElideRight
            }
        }
        IslandButton {
            id: back
            x: -8 + pages.pageX
            opacity: pages.come
            visible: opacity > 0
            enabled: pages.arrived
            icon: "chevronLeft"
            iconSize: 17
            label: pane.shell.tr("Back to the agenda")
            foreground: pane.shell.themeOnSurface
            onClicked: pane.shell.calendarPage = ""
        }
        Text {
            textFormat: Text.PlainText
            anchors.left: back.right
            anchors.leftMargin: 2
            anchors.right: buttons.left
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            opacity: pages.come
            visible: opacity > 0
            text: pages.shown === "account" ? "Google Calendar" : pane.shell.tr("Event")
            color: pane.shell.themeOnSurface
            font.family: pane.shell.uiFont
            font.pixelSize: Tokens.text.title
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Row {
            id: buttons
            anchors.right: parent.right
            spacing: 2
            IslandButton {
                icon: "calendar"
                iconSize: 17
                active: pane.page === "account"
                label: pane.shell.tr("Google Calendar account")
                foreground: pane.shell.themeOnSurface
                onClicked: pane.shell.calendarPage = pane.page === "account" ? "" : "account"
            }
            IslandButton {
                icon: "sliders"
                iconSize: 18
                label: pane.shell.tr("Control centre")
                foreground: pane.shell.themeOnSurface
                onClicked: pane.shell.openPanel("control")
            }
        }
    }

    Item {
        id: body
        y: 58
        width: parent.width
        height: parent.height - y

        // Kept behind an event, so going back finds it where it was.
        Item {
            x: pages.mainX
            width: parent.width
            height: parent.height
            opacity: 1 - pages.gone
            visible: opacity > 0
            enabled: pane.page === ""

            AgendaNotice {
                id: strip
                width: parent.width
                visible: pane.noticeShown > 0
                opacity: pane.noticeShown
                y: (pane.noticeShown - 1) * 8
                shell: pane.shell
                notice: pane.heldNotice
                enabled: !pane.syncing && pane.notice !== null
                onClicked: pane.act(pane.notice.action)
            }
            AgendaList {
                id: days
                anchors.top: parent.top
                anchors.topMargin: pane.noticeShown * (strip.height + 8)
                anchors.bottom: parent.bottom
                width: parent.width
                visible: pane.loaded
                shell: pane.shell
                day: pane.shownDay
                tints: pane.tints
                onOpened: entry => {
                    pane.event = entry.event
                    pane.shell.calendarPage = "event"
                }
            }
            Column {
                anchors.centerIn: parent
                // In the middle of the column, header and all.
                anchors.verticalCenterOffset: -16
                width: parent.width
                spacing: 12
                visible: !pane.loaded
                NoteText {
                    shell: pane.shell
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: pane.syncing ? pane.shell.tr("Syncing…") : pane.notice?.text ?? ""
                }
                Chip {
                    anchors.horizontalCenter: parent.horizontalCenter
                    shell: pane.shell
                    visible: !pane.syncing && (pane.notice?.action ?? "") !== ""
                    accented: !pane.agenda.signingIn
                    text: pane.notice?.label ?? ""
                    onClicked: pane.act(pane.notice.action)
                }
            }
        }
        Loader {
            x: pages.pageX
            width: parent.width
            height: parent.height
            opacity: pages.come
            enabled: pages.arrived
            active: pages.depth > 0 && (pages.shown !== "event" || pane.event !== null)
            sourceComponent: pages.shown === "account" ? accountPage : eventPage
        }
    }
    Component {
        id: eventPage
        EventDetail {
            shell: pane.shell
            event: pane.event
            tint: pane.tints[pane.event?.color] ?? pane.shell.themeOnSurface
        }
    }
    Component {
        id: accountPage
        AgendaAccount {
            shell: pane.shell
            tints: pane.tints
        }
    }
}
