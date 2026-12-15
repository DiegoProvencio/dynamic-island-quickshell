pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "logic.js" as Logic

// Owns the countdown: its state (persisted across shell reloads), the
// seconds left, start / pause / cancel and the 250 ms tick. It shows nothing:
// `finished` hands the notice and the sound to EarbudIsland, and `restored`
// lets it bring the island back after a reload with a timer running.
//
// A Scope, like the other controllers: its PersistentProperties is found
// again on every reload. Only the reload that moved the state here from
// EarbudIsland could not carry over a timer that was running.
Scope {
    id: controller

    // Translates a text of the interface (see i18n.js).
    property var tr: text => text

    // True during the katana cut: a countdown that ends then is held until
    // the cut is over, as its notice could not show.
    required property bool disconnecting

    // The countdown reached zero; `detail` reads "5 minutes" or "m:ss".
    signal finished(string detail)
    // The persisted state was loaded (start-up or reload).
    signal restored()

    property int timerSeconds: 0
    readonly property bool timerActive: timerState.total > 0
    readonly property bool timerPaused: timerActive && timerState.left > 0
    readonly property real timerFraction: timerActive ? timerSeconds / timerState.total : 0

    // When it ends, unless it is paused.
    readonly property date ends: new Date(timerState.endsAt)

    // Returns whether a countdown of `seconds` (1 s to 24 h) was started.
    function start(seconds) {
        const total = Math.round(Number(seconds))
        if (!(total > 0) || total > 86400)
            return false
        timerState.left = 0
        timerState.endsAt = Date.now() + total * 1000
        timerState.total = total
        timerSeconds = total
        return true
    }

    // Pauses or resumes.
    function toggle() {
        if (!timerActive)
            return
        if (timerPaused) {
            timerState.endsAt = Date.now() + timerState.left * 1000
            timerState.left = 0
        } else {
            timerState.left = Math.max(0.1, (timerState.endsAt - Date.now()) / 1000)
        }
        update()
    }

    // Adds time to the countdown, running or paused.
    function extend(seconds) {
        if (!timerActive || timerSeconds + seconds > 86400)
            return
        timerState.total += seconds
        if (timerPaused)
            timerState.left += seconds
        else
            timerState.endsAt += seconds * 1000
        update()
    }

    function cancel() {
        timerState.total = 0
        timerState.left = 0
    }

    function update() {
        if (!timerActive)
            return
        const left = timerPaused ? timerState.left : (timerState.endsAt - Date.now()) / 1000
        timerSeconds = Math.max(0, Math.ceil(left))
        if (left > 0 || disconnecting)
            return
        const minutes = timerState.total / 60
        const detail = timerState.total % 60 === 0
            ? minutes === 1 ? tr("1 minute") : tr("%1 minutes", minutes) : Logic.formatTime(timerState.total)
        timerState.total = 0
        finished(detail)
    }

    // Persisted across config reloads; `left` is only used while paused.
    PersistentProperties {
        id: timerState
        reloadableId: "islandTimer"
        property real total: 0
        property double endsAt: 0
        property real left: 0
        onLoaded: {
            controller.update()
            controller.restored()
        }
    }

    Timer {
        interval: 250
        repeat: true
        running: controller.timerActive && !controller.timerPaused
        onTriggered: controller.update()
    }
}
