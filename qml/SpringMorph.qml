import QtQuick
import "logic.js" as Logic

// Moves several numeric properties to their targets with one spring, so the
// card, the cover and the clock travel as one object. Unlike a
// NumberAnimation it can be sent elsewhere midway without losing speed.
FrameAnimation {
    id: morph

    property real response: 0.4
    property real damping: 0.8
    // How much sooner than a fifth of a pixel away it counts as there.
    property real slack: 1
    // { item, name, to, velocity } for each property on its way.
    property var tracks: []

    // Everything reached its target (not emitted by halt()).
    signal settled()

    // `moves` is a list of [item, property name, target]. Properties already
    // moving and not listed keep going to where they were sent.
    function go(moves, spring) {
        response = spring.response
        damping = spring.damping
        const next = tracks.slice()
        for (const [item, name, to] of moves) {
            const track = next.find(entry => entry.item === item && entry.name === name)
            if (track)
                track.to = to
            else
                next.push({ item: item, name: name, to: to, velocity: 0 })
        }
        tracks = next
        if (!running)
            start()
    }

    function halt() {
        stop()
        tracks = []
    }

    onTriggered: {
        // A long frame (a hitch) must not skip the movement.
        const elapsed = Math.min(frameTime, 0.034)
        let moving = false
        for (const track of tracks) {
            const state = Logic.springStep(track.item[track.name] - track.to, track.velocity,
                elapsed, response, damping)
            // What goes from 0 to 1 needs finer limits than pixels.
            const unit = (["scale", "opacity", "detach"].includes(track.name) ? 0.002 : 0.2) * slack
            if (Math.abs(state.offset) < unit && Math.abs(state.velocity) < unit * 20) {
                track.velocity = 0
                track.item[track.name] = track.to
                continue
            }
            track.velocity = state.velocity
            track.item[track.name] = track.to + state.offset
            moving = true
        }
        if (moving)
            return
        halt()
        settled()
    }
}
