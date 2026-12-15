import Quickshell
import Quickshell.Io
import QtQuick
import "logic.js" as Logic

// Google Calendar, read only: what scripts/gcal.py left in its cache, the
// state of the account, and when to bring it up to date. It shows nothing.
//
// Nothing stays running and there is no timer: it looks at the age of the data
// when the panel opens and on the island's minute tick (Logic.calendarDue).
// Without a Google client there is one `status` at start-up and one each time
// the panel opens, nothing else. Signing in lives here because going to the
// browser closes the panel.
Scope {
    id: controller

    // Translates a text of the interface (see i18n.js).
    property var tr: text => text
    // Changes every minute.
    required property date now
    // The calendar is on screen.
    required property bool open
    // Which events `eventNear` tells of (config.eventNotices), and how long
    // before when it is all of them; 0 for never.
    property string noticeMode: "reminders"
    property int noticeMinutes: 10
    // The names of the calendars whose days stand out (see MarksController), and
    // those of them there are.
    property var highlight: []
    readonly property var highlighted: calendars.filter(calendar => highlight.includes(calendar.name))
    // What it has told of (Logic.calendarNotices).
    property var told: []
    property bool restored: false
    signal eventNear(var event, int minutes)

    // The state and reason of gcal.py's last answer (its header lists them);
    // "" until the first one.
    readonly property string state: account.state
    readonly property string reason: account.reason
    // Milliseconds since 1970, 0 for never.
    readonly property double syncedAt: account.syncedAt
    // There is a Google client: without one the calendar is only a calendar.
    readonly property bool configured: account.configured
    readonly property bool connected: account.connected
    readonly property bool busy: task !== ""
    readonly property bool signingIn: task === "login"

    // See Logic.parseCalendar. The data stays when a sync fails or the session
    // ends; `covers` is null without any.
    readonly property var calendars: cache?.calendars ?? []
    readonly property var events: cache?.events ?? []
    readonly property var covers: cache?.covers ?? null
    readonly property var index: Logic.eventsByDay(events, covers)

    // ── Asked by hand ───────────────────────────────────────────────────────
    // Only these may bring up the keyring's dialog (--ask).

    function sync() {
        if (connected && task !== "sync")
            unlock()
    }
    // Syncs, asking for the keyring's password if it is locked.
    function unlock() {
        if (!signingIn && !(task === "sync" && script.command.includes("--ask")))
            request(["sync", "--ask"])
    }
    // Opens the browser. Again while signing in starts over, for whoever
    // closed that page.
    function login() {
        request(["login", "--ask"])
    }
    function disconnect() {
        if (task !== "disconnect")
            request(["disconnect", "--ask"])
    }

    // ── Running the script ──────────────────────────────────────────────────
    // One command at a time.

    property var account: ({ state: "", reason: "", syncedAt: 0, configured: false, connected: false })
    property var cache: null
    // The command running, "" for none, and its answer.
    property string task: ""
    property var answer: null
    // Arguments of what was asked while another one ran.
    property var queued: null
    property double failedAt: 0
    // The panel opened and the age of the data has not been looked at since.
    property bool opening: false

    Component.onCompleted: {
        if (task === "")
            start(["status"])
    }
    onNowChanged: {
        check()
        notice()
    }
    onEventsChanged: notice()

    function notice() {
        if (!restored)
            return
        const near = Logic.calendarNotices(events, now.getTime(), told, noticeMode, noticeMinutes)
        if (near.length === 0)
            return
        told = told.concat(...near.map(entry => entry.keys)).slice(-256)
        memory.told = JSON.stringify(told)
        near.forEach(entry => eventNear(entry.event, entry.minutes))
    }
    onOpenChanged: {
        if (!open)
            return
        opening = true
        check()
    }

    function check() {
        if (task !== "")
            return
        const opened = opening
        opening = false
        if (account.connected) {
            if (Logic.calendarDue(account.syncedAt, failedAt, Date.now(), opened))
                start(["sync"])
        } else if (opened) {
            // Set up or signed in from a terminal meanwhile?
            start(["status"])
        }
    }

    function request(args) {
        if (task === "") {
            start(args)
            return
        }
        queued = args
        // It may be waiting for the browser for minutes.
        if (signingIn)
            script.running = false
    }

    function start(args) {
        task = args[0]
        answer = null
        script.command = [Quickshell.shellDir + "/scripts/gcal.py", ...args]
        script.running = true
    }

    function finish() {
        if (task === "" || script.running)
            return
        const done = task
        const next = queued
        queued = null
        // Cut short to make way for `next`, it says nothing.
        if (answer || !next) {
            account = Logic.calendarAfter(account, done,
                answer ?? { state: "error", reason: "internal", syncedAt: account.syncedAt })
            failedAt = account.state === "ok" ? 0 : Date.now()
            if (account.syncedAt === 0)
                cache = null
            else if (cache?.syncedAt !== account.syncedAt)
                file.reload()
        }
        // A panel that opened meanwhile already has what just arrived, unless
        // that only said there is a session.
        opening = done === "status" && open && account.state === "ok"
        if (next) {
            start(next)
            return
        }
        task = ""
        check()
    }

    Process {
        id: script
        stdout: SplitParser {
            onRead: line => controller.answer = Logic.parseCalendarAnswer(line) ?? controller.answer
        }
        // Not from its own signal: there it cannot be started again.
        onRunningChanged: if (!running) Qt.callLater(controller.finish)
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache")
            + "/island-shell/calendar/events.json"
        printErrors: false
        onLoaded: controller.cache = Logic.parseCalendar(text())
        onLoadFailed: controller.cache = null
    }

    // A reload of the shell does not tell of them again. As text: an array
    // belongs to the engine that goes.
    PersistentProperties {
        id: memory
        reloadableId: "calendarNotices"
        property string told: "[]"
        onLoaded: {
            controller.told = JSON.parse(told)
            controller.restored = true
            controller.notice()
        }
    }
}
