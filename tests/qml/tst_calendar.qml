import QtQuick
import QtTest
import "../../qml"

// When CalendarController runs gcal.py, and what it makes of each answer.
// Quickshell's types are the stand-ins in mocks/: nothing is run.
TestCase {
    id: test
    name: "Calendar"

    readonly property int minute: 60000
    property var agenda: null
    property var script: null
    property var file: null

    Component {
        id: controller
        CalendarController {
            now: new Date()
            open: false
        }
    }

    function init() {
        agenda = controller.createObject(test)
        script = agenda.children[0]
        file = agenda.children[1]
    }
    function cleanup() { agenda.destroy() }

    // The arguments of the command running, "" for none.
    function running() { return script.running ? script.command.slice(1).join(" ") : "" }
    // Ends it; `age` is that of the data in minutes, -1 for none.
    function answer(state, age, reason) {
        const syncedAt = age < 0 ? null : Date.now() - age * minute
        file.content = age < 0 ? "" : JSON.stringify({ version: 1, syncedAt: syncedAt,
            covers: { from: "2026-10-01", to: "2028-01-01" },
            calendars: [{ id: "c0", name: "Work", color: "#16a765", primary: true, loaded: true }],
            events: [{ id: "a", calendar: "c0", title: "Trip", start: "2026-12-14", end: "2026-12-16", allDay: true }] })
        script.end(JSON.stringify({ state: state, reason: reason ?? "", syncedAt: syncedAt }))
        wait(0)
    }
    function tick() { agenda.now = new Date(agenda.now.getTime() + minute) }
    function reopen() {
        agenda.open = false
        agenda.open = true
    }

    function test_without_a_client() {
        compare(script.command[0], "/shell/scripts/gcal.py")
        compare(running(), "status")
        answer("unset", -1)
        compare(agenda.configured, false)
        compare(agenda.busy, false)
        for (let count = 0; count < 5; count++)
            tick()
        compare(script.starts, 1)
        reopen()
        compare(running(), "status")
        answer("unset", -1)
        tick()
        compare(script.starts, 2)
    }

    function test_opened_during_the_first_status() {
        agenda.open = true
        answer("unset", -1)
        compare(script.starts, 1)
    }

    function test_opened_during_the_first_status_with_a_session() {
        agenda.open = true
        answer("ok", 10)
        compare(running(), "sync")
        answer("offline", 10, "network")
        compare(running(), "")
    }

    function test_when_it_syncs() {
        answer("ok", 4)
        compare(agenda.connected, true)
        compare(running(), "")
        reopen()
        compare(running(), "")
        agenda.disconnect()
        answer("signedout", -1)
        compare(agenda.connected, false)
        compare(agenda.configured, true)
        compare(agenda.events.length, 0)
        compare(agenda.covers, null)
        reopen()
        answer("ok", 10)
        // The panel is open and what it has is over five minutes old.
        compare(running(), "sync")
        answer("ok", 0)
        compare(running(), "")
        tick()
        compare(running(), "")
        compare(agenda.index["2026-12-15"][0].title, "Trip")
    }

    function test_in_the_background() {
        answer("ok", 300)
        compare(running(), "")
        agenda.account = Object.assign({}, agenda.account, { syncedAt: Date.now() - 361 * minute })
        tick()
        compare(running(), "sync")
        answer("offline", 361, "network")
        compare(agenda.state, "offline")
        compare(agenda.reason, "network")
        compare(agenda.connected, true)
        compare(agenda.events.length, 1)
        // Not again for half an hour…
        tick()
        compare(running(), "")
        agenda.failedAt = Date.now() - 31 * minute
        tick()
        compare(running(), "sync")
        answer("offline", 362, "network")
        // …unless the panel opens, and then only once.
        reopen()
        compare(running(), "sync")
        answer("offline", 362, "network")
        compare(running(), "")
    }

    function test_locked_at_startup() {
        answer("locked", 500)
        compare(agenda.connected, true)
        compare(running(), "")
        tick()
        compare(running(), "")
        agenda.unlock()
        compare(running(), "sync --ask")
        // One dialog is enough.
        agenda.unlock()
        agenda.sync()
        answer("locked", 500)
        compare(running(), "")
    }

    function test_no_keyring_yet() {
        answer("nokeyring", -1)
        compare(agenda.configured, false)
        tick()
        compare(script.starts, 1)
    }

    function test_unlock_during_a_background_sync() {
        answer("ok", 400)
        compare(running(), "sync")
        agenda.sync()
        agenda.unlock()
        compare(running(), "sync")
        answer("locked", 400)
        compare(running(), "sync --ask")
        answer("ok", 0)
        compare(running(), "")
        compare(agenda.state, "ok")
    }

    function test_login() {
        answer("signedout", -1)
        agenda.open = true
        answer("signedout", -1)
        agenda.login()
        compare(running(), "login --ask")
        compare(agenda.signingIn, true)
        // Going to the browser closes the panel.
        agenda.open = false
        tick()
        agenda.unlock()
        compare(running(), "login --ask")
        compare(script.starts, 3)
        // Started over: the first one is ended and says nothing.
        agenda.login()
        wait(0)
        compare(running(), "login --ask")
        compare(script.starts, 4)
        compare(agenda.state, "signedout")
        answer("ok", 0)
        compare(agenda.signingIn, false)
        compare(agenda.connected, true)
        compare(agenda.events.length, 1)
        compare(running(), "")
    }

    function test_login_denied() {
        answer("signedout", -1)
        agenda.login()
        answer("error", -1, "denied")
        compare(agenda.state, "error")
        compare(agenda.reason, "denied")
        compare(agenda.configured, true)
        compare(agenda.connected, false)
        tick()
        compare(running(), "")
    }

    function test_session_ended() {
        answer("ok", 400)
        answer("expired", 400)
        compare(agenda.connected, false)
        compare(agenda.events.length, 1)
        tick()
        compare(running(), "")
        const before = agenda.syncedAt
        reopen()
        compare(running(), "status")
        // The token is still there, but Google no longer takes it.
        script.end(JSON.stringify({ state: "ok", reason: "", syncedAt: before }))
        wait(0)
        compare(agenda.state, "expired")
        compare(running(), "")
        // Signed in from a terminal.
        reopen()
        answer("ok", 0)
        compare(agenda.state, "ok")
        compare(agenda.connected, true)
    }

    function test_no_answer() {
        answer("ok", 0)
        agenda.sync()
        compare(running(), "sync --ask")
        script.end("")
        wait(0)
        compare(agenda.state, "error")
        compare(agenda.reason, "internal")
        compare(agenda.connected, true)
        compare(agenda.events.length, 1)
        compare(agenda.busy, false)
    }
}
