pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// Month calendar with only the weeks the month has (the panel grows and
// shrinks with them). Its months are pages hung from their top edge, the
// earlier one over the later one: going on lifts the page off the next month,
// going back lays it down again. Scroll or use the arrows.
Item {
    id: calendar

    required property var shell
    property string selected: Logic.dayKey(shell.now)
    property var tints: {
        const out = ({})
        for (const entry of shell.agenda.calendars) {
            out[entry.color] = shell.calendarTint(entry.color)
        }
        return out
    }
    // Today until a day is picked, also past midnight with the panel open.
    function pickToday() { selected = Qt.binding(() => Logic.dayKey(shell.now)) }
    onVisibleChanged: {
        shell.calendarPage = ""
        if (visible) {
            pickToday()
            showAsked(true)
        }
    }
    // A notice pressed with the calendar already open. Later: opening a panel
    // goes back to its first page.
    Connections {
        target: calendar.shell
        function onCalendarEventChanged() { if (calendar.shell.calendarEvent && calendar.visible) Qt.callLater(calendar.showAsked, false) }
    }
    // From its notice: the event, on its day. `opening`, there from the start.
    function showAsked(opening) {
        const event = shell.calendarEvent
        shell.calendarEvent = null
        if (!event)
            return
        const day = new Date(event.start)
        selected = Logic.dayKey(day)
        go((day.getFullYear() - shell.now.getFullYear()) * 12 + day.getMonth() - shell.now.getMonth())
        pane.event = event
        pane.still = opening
        shell.calendarPage = "event"
        pane.still = false
    }

    // The two months on the pages, as offsets from this one, and where the
    // upper page is heading (see Logic.turnPage).
    property var pages: ({ upper: 0, lower: 0, to: 0 })
    // How far the upper page is turned up: 0 covers the lower one, 1 is gone.
    property real lift: 0
    readonly property bool turning: lift > 0 && lift < 1
    onTurningChanged: shell.pageTurning = turning
    Component.onDestruction: shell.pageTurning = false
    readonly property int monthOffset: pages.to === 1 ? pages.lower : pages.upper

    function monthAt(offset) {
        return new Date(shell.now.getFullYear(), shell.now.getMonth() + offset, 1)
    }
    function go(offset) {
        if (offset === monthOffset)
            return
        turn.stop()
        const next = Logic.turnPage(Object.assign({}, pages, { lift: lift }), offset)
        lift = next.lift
        pages = next
        turn.to = next.to
        // A page caught midway has less way to go.
        turn.duration = Tokens.time.page * Math.max(0.5, Math.abs(next.to - next.lift))
        turn.start()
    }
    NumberAnimation { id: turn; target: calendar; property: "lift"; easing.type: Easing.InOutSine }

    // Weeks the panel makes room for. It grows before the page turns, and only
    // shrinks once nothing of the longer month is left where it will end: the
    // page has come up past it, or down over it.
    readonly property bool clear: turning
        && (pages.to === 1 ? hinge.edge <= lower.height : hinge.edge >= lower.height)
    readonly property int rows: {
        const stays = pages.to === 1 ? lower.layout.rows : upper.layout.rows
        return turn.running && !clear ? Math.max(upper.layout.rows, lower.layout.rows) : stays
    }
    onRowsChanged: if (!shell.agenda.configured) shell.calendarRows = rows
    Component.onCompleted: {
        if (!shell.agenda.configured)
            shell.calendarRows = rows
        showAsked(true)
    }

    AgendaPane {
        id: pane
        visible: calendar.shell.agenda.configured
        x: 296
        y: 0
        width: 244
        height: 312
        shell: calendar.shell
        day: calendar.selected
        tints: calendar.tints
        transform: Rise { shell: calendar.shell; step: 1 }
    }

    MouseArea {
        x: 0
        y: 0
        width: calendar.shell.agenda.configured ? 272 : parent.width
        height: parent.height
        property real accumulated: 0
        onWheel: (wheel) => {
            accumulated += wheel.angleDelta.y
            if (Math.abs(accumulated) < 120)
                return
            calendar.go(calendar.monthOffset + (accumulated > 0 ? -1 : 1))
            accumulated = 0
        }
    }

    Item {
        id: hinge
        x: Tokens.space.panel
        y: 18
        width: calendar.shell.agenda.configured ? 252 : parent.width - 2 * x
        height: parent.height - y
        transform: Rise { shell: calendar.shell; step: 1 }

        readonly property real angle: 90 * calendar.lift
        // Both months fit on the page that turns, whatever their weeks.
        readonly property real sheet: Math.max(upper.height, lower.height)
        readonly property real edge: calendar.turning ? Logic.pageEdge(sheet, angle) : 0

        // The later month, uncovered from below as the page lifts, and in its
        // shade until then.
        Item {
            y: hinge.edge
            width: parent.width
            height: parent.height - y
            clip: calendar.turning
            visible: calendar.lift > 0
            opacity: 0.25 + 0.75 * calendar.lift

            MonthGrid {
                id: lower
                shell: calendar.shell
                y: -hinge.edge
                width: parent.width
                first: calendar.monthAt(calendar.pages.lower)
                selected: calendar.selected
                tints: calendar.tints
                onPicked: (key, offset) => { calendar.selected = key; if (calendar.shell.agenda.configured && offset !== calendar.monthOffset) calendar.go(offset) }
            }
        }

        // The earlier month, on the page that turns.
        Item {
            width: parent.width
            height: hinge.sheet
            visible: calendar.lift < 1
            transform: Rotation {
                axis { x: 1; y: 0; z: 0 }
                origin.x: hinge.width / 2
                angle: hinge.angle
            }

            // The sheet itself: it only shows while it catches the light.
            Rectangle {
                visible: calendar.turning
                anchors.fill: parent
                anchors.leftMargin: -8
                anchors.rightMargin: -8
                radius: Tokens.radius.tile
                antialiasing: true
                readonly property real light: Math.sin(hinge.angle * Math.PI / 180)
                gradient: Gradient {
                    GradientStop { position: 0.2; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0.16) }
                }
                opacity: light
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)
            }
            MonthGrid {
                id: upper
                shell: calendar.shell
                width: parent.width
                first: calendar.monthAt(calendar.pages.upper)
                selected: calendar.selected
                tints: calendar.tints
                onPicked: (key, offset) => { calendar.selected = key; if (calendar.shell.agenda.configured && offset !== calendar.monthOffset) calendar.go(offset) }
            }
        }
    }

    Row {
        // The arrows stay put: "Today" comes in at their left.
        x: (calendar.shell.agenda.configured ? Tokens.space.panel + Tokens.agenda.month + Tokens.agenda.gap / 2 : parent.width - Tokens.space.panel) - width
        y: 18
        height: 32
        spacing: 2
        transform: Rise { shell: calendar.shell; step: 1 }
        Chip {
            shell: calendar.shell
            anchors.verticalCenter: parent.verticalCenter
            height: 26
            text: calendar.shell.tr("Today")
            label: calendar.shell.tr("Back to this month")
            enabled: calendar.monthOffset !== 0
                || calendar.shell.agenda.configured && calendar.selected !== Logic.dayKey(calendar.shell.now)
            opacity: enabled ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
            onClicked: { calendar.pickToday(); calendar.go(0) }
        }
        IslandButton {
            icon: "chevronLeft"; label: calendar.shell.tr("Previous month")
            foreground: calendar.shell.themeOnSurface
            onClicked: calendar.go(calendar.monthOffset - 1)
        }
        IslandButton {
            icon: "chevronRight"; label: calendar.shell.tr("Next month")
            foreground: calendar.shell.themeOnSurface
            onClicked: calendar.go(calendar.monthOffset + 1)
        }
        IslandButton {
            visible: !calendar.shell.agenda.configured
            icon: "sliders"; iconSize: 18
            label: calendar.shell.tr("Control centre")
            foreground: calendar.shell.themeOnSurface
            onClicked: calendar.shell.openPanel("control")
        }
    }
}
