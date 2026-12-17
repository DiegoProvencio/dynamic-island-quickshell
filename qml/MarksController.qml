import Quickshell
import Quickshell.Io
import QtQuick
import "logic.js" as Logic

// What the user has made stand out in the calendar: some calendars, by name,
// and some days, each with a colour. Kept between sessions, and only here.
Scope {
    id: marks

    // The colours a day can take (see Logic.markColors).
    property var colors: []
    // { calendars: [name], days: { "YYYY-MM-DD": "#rrggbb" } }
    property var chosen: Logic.parseMarks("")
    readonly property var calendars: chosen.calendars
    readonly property var days: chosen.days

    function toggleCalendar(name) {
        const rest = calendars.filter(entry => entry !== name)
        save({ calendars: rest.length < calendars.length ? rest : rest.concat(name), days: days })
    }
    // The next colour, and after the last one, none.
    function turnDay(key) {
        const next = Object.assign({}, days)
        next[key] = Logic.nextMark(days[key], colors)
        if (next[key] === "")
            delete next[key]
        save({ calendars: calendars, days: next })
    }
    function save(next) {
        chosen = next
        write()
    }

    readonly property string folder: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/island-shell"
    // A calendar's name is often an address: the folder is closed to the other
    // users first, and what is marked meanwhile waits to be written.
    property bool folderReady: false
    property bool unsaved: false
    function write() {
        unsaved = !folderReady
        if (folderReady)
            file.setText(JSON.stringify(chosen, null, 2) + "\n")
    }

    FileView {
        id: file
        path: marks.folder + "/marks.json"
        blockLoading: true
        printErrors: false
        onLoaded: marks.chosen = Logic.parseMarks(text())
    }
    Process {
        running: true
        command: ["sh", "-c", "umask 077; mkdir -p -- \"$1\" && chmod 700 -- \"$1\"", "sh", marks.folder]
        onExited: {
            marks.folderReady = true
            if (marks.unsaved)
                marks.write()
        }
    }
}
