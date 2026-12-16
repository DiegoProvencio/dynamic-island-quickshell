.pragma library

// The design scale every view draws from. Sizes are logical pixels, times
// milliseconds. Add a value here before using a new one in a view.

// Text: caption (notes), label (buttons, secondary), body (default), notice
// (what a notification says), title (names, the clock), heading (panel titles,
// counters), display (big clock).
var text = { caption: 11, label: 12, body: 13, notice: 14, title: 16, heading: 20, display: 28 }

// From the top edge to a panel that came off it (see EarbudIsland.detach).
var afloat = 8

// How far the light of a special workspace gets from the island.
var halo = 14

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

// A notice: its card, the gap to the next one, how far it stays from the corner
// of the screen, its margin at both sides, the square of its icon and the room
// that its shadow needs.
var notice = { width: 340, height: 74, radius: 22, gap: 10, apart: 8, side: 15, tile: 44, shade: 36 }

// The countdown beside the island: the gap to it, how far from the edge of the
// screen it stays beside the notch, how much taller it grows under the pointer,
// and the size of what it uncovers (`control`) and the gap between its parts.
// In its plate, `inset` from the edge: the middle of the icon, where the text
// starts and what follows it, at rest and open.
var timer = { apart: 2, beside: 8, growth: 16, inset: 3, gap: 6, control: 32,
    mark: 15, text: 28, end: 12, openMark: 22, openText: 40, openEnd: 16 }

// Minutes its dial offers to add, and its measures: the margin at each side,
// what is between its parts and the widest number.
var dial = { steps: [1, 2, 3, 5, 10, 15, 20, 30, 45, 60], height: 28, side: 9, gap: 3, digits: 18 }

// How far a thick slider gives when it is dragged past its end.
var slider = { stretch: 8 }

// The earbuds in their panel: each one and their case, to scale, and where the
// case stands, from the top.
var earbuds = { bud: 78, box: 94, floor: 181 }
// The tiles of the overview, how many go in a row and the middle of their label.
var overview = {
    gap: 8, margin: 18,
    entrance: { distance: 8, stagger: 25 },
    plain: { width: 84, height: 84, columns: 6, label: 20, x: 22, y: 22 },
    preview: { width: 176, height: 126, columns: 3, label: 16, x: 19, y: 112, inset: 7, strip: 28 }
}
// Connected calendar: fixed two-column panel and compact agenda rows.
// `entrance`: how far the parts of an event come up as it opens and the wait
// between one and the next, in milliseconds.
var agenda = {
    month: 252, gap: 24, pane: 244, event: 38, heading: 22, note: 30, apart: 5, bar: 3, notice: 38,
    entrance: { distance: 6, stagger: 30 }
}

// `out` old content leaves, `handover` the new one waits before entering,
// `enter` it fades in and `unfold` its rows settle; `quick` hover and colour
// feedback, `base` state changes; `page` a page of the calendar turning, `roll`
// the figures of a time, `pick` the mark of a day going to another, `fill` the
// colour of a button turned on and a switch changing sides. The countdown
// appears in `appear`, takes `unroll` to show what it has and folds once the
// pointer has been out of it for `linger`. A pointer that has not moved for
// `parked` holds no notice.
var time = { out: 110, handover: 50, enter: 200, unfold: 520, quick: 140, base: 200, page: 400, roll: 420, appear: 300, pick: 300, fill: 260, unroll: 420, linger: 260, parked: 10000 }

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
var tone = { blue: "#0a84ff", green: "#34c759", orange: "#ff9f0a", red: "#ff453a", indigo: "#5e5ce6", brown: "#bf8f5f", fire: "#ff5a1f", calm: "#3d9be9" }
// Those of the power modes, in every theme: as with the battery, a fire that is
// not orange would not be one.
var power = { saver: tone.green, balanced: tone.calm, performance: tone.fire }
// The same as a plain fill, for white to be read on it: about what the living
// scene of each comes to (see ModeDisc).
var powerFill = { saver: "#309c48", balanced: "#3585c8", performance: "#e0531f" }

// The scene of the power mode's button (see ModeDisc), in milliseconds: a turn
// of all that moves in it, what its gust takes to die down, how long it takes to
// come, stays and takes to leave, and how long the mist that it leaves in lasts:
// a little more, to clear over the plain colour.
var mode = { turn: 24000, gust: 600, come: 180, show: 900, leave: 300, mist: 480 }

// Small movements. `nudge` is how far a button that skips pushes its icon,
// `slide` how far a title travels as it leaves and as it comes (up is negative)
// and `lyric` the opacity of a line of the lyrics by its distance to the current
// one (the last holds for all further); `lineFade` and `lineGrow`, how long it
// takes to change.
var motion = { nudge: 3, slide: { out: -4, come: 5 }, lyric: [1, 0.5, 0.34, 0.22], lineFade: 360, lineGrow: 400 }
