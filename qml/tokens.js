.pragma library

// The design scale every view draws from. Sizes are logical pixels, times
// milliseconds. Add a value here before using a new one in a view.

// Text: caption (notes), label (buttons, secondary), body (default), title
// (names, the clock), heading (panel titles, counters), display (big clock).
var text = { caption: 11, label: 12, body: 13, title: 16, heading: 20, display: 28 }

// Corner radii of tiles, and of expanded cards.
var radius = { tile: 20, panel: 32 }

// Margin between a panel's content and its edge, and between its rows.
var space = { panel: 20, row: 14 }

// `out` old content leaves, `handover` the new one waits before entering,
// `enter` it fades in and `unfold` its rows settle; `quick` hover and colour
// feedback, `base` state changes.
var time = { out: 110, handover: 70, enter: 220, unfold: 520, quick: 140, base: 200 }

// Springs for the card and what travels with it (see SpringMorph). Opening a
// panel overshoots by under 2 %, folding it not at all; `adjust` is for one
// compact view turning into another, `revive` for the island growing back
// after the katana cut.
var spring = {
    open: { response: 0.42, damping: 0.8 },
    close: { response: 0.34, damping: 1 },
    adjust: { response: 0.36, damping: 0.9 },
    revive: { response: 0.46, damping: 0.72 }
}

// The colours with a meaning, as in the Tide theme (see ThemeController.toneFor).
var tone = { blue: "#0a84ff", green: "#34c759", orange: "#ff9f0a", red: "#ff453a", indigo: "#5e5ce6", brown: "#bf8f5f" }
