.pragma library

// The design scale every view draws from. Sizes are logical pixels, times
// milliseconds. Add a value here before using a new one in a view.

// Text: caption (notes), label (buttons, secondary), body (default), title
// (names, the clock), heading (panel titles, counters), display (big clock).
var text = { caption: 11, label: 12, body: 13, title: 16, heading: 20, display: 28 }

// From the top edge to a panel that came off it (see EarbudIsland.detach).
var afloat = 8

// Corner radii of tiles, of expanded cards and of the cover in a pill.
var radius = { tile: 20, panel: 32, cover: 7 }

// Margin between a panel's content and its edge, and between its rows.
var space = { panel: 20, row: 14 }

// Collapsed views. From the end of the pill to a drawing (`art`: what leaves a
// cover as far from the curve as from the straight edges) and to a text
// (`text`), between what is in it (`gap`), the size of a cover or a ring,
// and what the privacy dots take.
var pill = { art: 11, text: 18, gap: 9, cover: 24, dots: 10 }

// Header of the control centre: two tiles as wide as those below, seen only
// under the pointer. From the edge of a tile to its text, and the middle of the
// time and of the date from the top. The cover has its middle over the round
// buttons of the tiles.
var header = { height: 56, inset: 12, title: 20, note: 43, cover: { x: 10, size: 40, corner: 12 } }

// The pills that float beside the island: the gap to it, how far from the
// edge of the screen (and from the bottom of the notch) they stay, the margin
// to what is in them, a ring or the plate of an icon, and the margin of a text.
var satellite = { gap: 8, apart: 4, inset: 3, ring: 18, chip: 20, text: 9 }

// Minutes its dial offers to add, and its measures: the margin at each side,
// what is between its parts and the widest number.
var dial = { steps: [1, 2, 3, 5, 10, 15, 20, 30, 45, 60], height: 28, side: 9, gap: 3, digits: 18 }

// The earbuds in their panel: each one and their case, to scale, and where the
// case stands, from the top.
var earbuds = { bud: 78, box: 94, floor: 181 }
// The tiles of the overview, how many go in a row and the middle of their label.
var overview = {
    gap: 8, margin: 18,
    plain: { width: 84, height: 84, columns: 6, label: 20, x: 22, y: 22 },
    preview: { width: 148, height: 112, columns: 3, label: 16, x: 18, y: 99, inset: 7, strip: 26 }
}
// Connected calendar: fixed two-column panel and compact agenda rows.
var agenda = { month: 252, gap: 24, pane: 244, event: 38, heading: 22, note: 30, apart: 5, bar: 3, notice: 38 }

// `out` old content leaves, `handover` the new one waits before entering,
// `enter` it fades in and `unfold` its rows settle; `quick` hover and colour
// feedback, `base` state changes; `page` a page of the calendar turning. A
// satellite appears in `satellite`, takes `unroll` to show what it has and
// folds once the pointer has been out of it for `linger`.
var time = { out: 110, handover: 50, enter: 200, unfold: 520, quick: 140, base: 200, page: 400, satellite: 300, unroll: 420, linger: 260 }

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
