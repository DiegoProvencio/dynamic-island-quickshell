.pragma library

// Pure helpers used by EarbudIsland.qml: no QML objects, no state, so they
// can be tested on their own (tests/qml/tst_logic.qml).

// Geometry for the independent timer pill.
function bubbleShape(slot, gap, height) {
    const width = Math.max(0, Number(slot) - Number(gap))
    const h = Math.min(Math.max(0, Number(height)), width)
    return { width: width, height: h, radius: h / 2 }
}
function evenPixels(size, scale, down) {
    const physical = Math.max(0, Number(size) * Number(scale))
    let pixels = down ? Math.floor(physical / 2) * 2 : Math.round(physical / 2) * 2
    return pixels / Number(scale)
}
function overviewColumns(count, room) {
    return Math.max(1, Math.min(6, Number(count), Math.floor(Math.max(1, Number(room)) / 92)))
}
function overlap(now, before) {
    const left = Math.max(now.x, before.x), top = Math.max(now.y, before.y)
    const right = Math.min(now.x + now.width, before.x + before.width)
    const bottom = Math.min(now.y + now.height, before.y + before.height)
    return { x: left, y: top, width: Math.max(0, right - left), height: Math.max(0, bottom - top) }
}
function timeTemplate(secondsLeft, total) {
    const value = Math.max(0, Math.floor(Number(secondsLeft) || 0))
    const minutes = Math.floor(value / 60), seconds = value % 60
    const totalMinutes = Math.floor(Math.max(0, Number(total) || 0) / 60)
    return String(minutes).padStart(Math.max(1, String(totalMinutes).length), "0") + ":" + String(seconds).padStart(2, "0")
}

// lyrics.py output: a first line with the kind, then the lyrics. Only
// "SYNCED" (LRC) text yields lines; one line may carry several time tags.
function parseLyricsText(text) {
    const lines = text.split("\n")
    const kind = (lines.shift() || "").trim()
    const parsed = []
    if (kind === "SYNCED") {
        const tag = /\[(\d+):(\d+(?:[.:]\d+)?)\]/g
        for (const line of lines) {
            const body = line.replace(/\[[^\]]*\]/g, "").trim()
            let match
            tag.lastIndex = 0
            while ((match = tag.exec(line)) !== null)
                parsed.push({ time: Number(match[1]) * 60 + Number(match[2].replace(":", ".")), text: body })
        }
        parsed.sort((a, b) => a.time - b.time)
    }
    return { lines: parsed, synced: parsed.length > 0 }
}

// Index of the last line starting at or before `position`, -1 if none.
// `lines` must be sorted by time.
function lyricIndexAt(lines, position) {
    let low = 0
    let high = lines.length - 1
    let found = -1
    while (low <= high) {
        const middle = (low + high) >> 1
        if (lines[middle].time <= position) {
            found = middle
            low = middle + 1
        } else {
            high = middle - 1
        }
    }
    return found
}

// The line to show at `position` when `shown` is on screen. The position is
// corrected by fractions of a second now and then: that never takes back a
// line already shown.
function lyricIndexFrom(lines, position, shown) {
    const found = lyricIndexAt(lines, position)
    if (found < shown && shown < lines.length && lines[shown].time - position < 1.2)
        return shown
    return found
}

// Where a player was and when ({ position: s, at: ms }), from
// player-position.sh. Players may publish their position in steps (spotifast,
// one a second), so only a step tells the moment. Null when it does not move.
function playerClock(text) {
    const samples = text.trim().split("\n").map(line => line.split(" ").map(Number))
        .filter(sample => sample.length === 2 && sample.every(Number.isFinite))
    for (let index = samples.length - 1; index > 0; index--) {
        const [at, position] = samples[index]
        const [before, previous] = samples[index - 1]
        if (position !== previous)
            return { position: position / 1e6, at: (at + before) / 2000 }
    }
    return null
}

// "m:ss"
function formatTime(seconds) {
    const safeSeconds = Math.max(0, Math.floor(Number(seconds) || 0))
    const minutes = Math.floor(safeSeconds / 60)
    const remainder = safeSeconds % 60
    return minutes + ":" + (remainder < 10 ? "0" : "") + remainder
}

// Workspaces to draw, given the existing ids and the focused one. 1-5 are
// always shown, like Waybar's persistent-workspaces; special (negative) ids
// are left out. At most 12, and the focused one is never the one cut off.
function workspaceIdsFor(ids, focusedId) {
    const all = [1, 2, 3, 4, 5]
    for (const id of ids)
        if (id > 0 && !all.includes(id))
            all.push(id)
    const others = all.filter(id => id !== focusedId).sort((a, b) => a - b)
        .slice(0, focusedId > 0 ? 11 : 12)
    if (focusedId > 0)
        others.push(focusedId)
    return others.sort((a, b) => a - b)
}

// Short display name from a window class ("org.gnome.Nautilus" → "Nautilus").
function appName(windowClass) {
    const last = String(windowClass || "").split(".").pop()
    const word = last.split(/[-_ ]/)[0]
    return word.length > 0 ? word.charAt(0).toUpperCase() + word.slice(1) : ""
}

// `hyprctl clients -j` → { workspaceId: [{ name, count, appId }] }, null if
// invalid. `appId` is the window class, to look its icon up.
function groupWorkspaceApps(text) {
    let clients
    try {
        clients = JSON.parse(text)
    } catch (error) {
        return null
    }
    if (!Array.isArray(clients))
        return null
    const apps = {}
    for (const client of clients) {
        const id = Number(client && client.workspace ? client.workspace.id : 0)
        if (!(id > 0) || client.mapped === false || client.hidden === true)
            continue
        const name = appName(client["class"] || client.initialClass || client.title)
        if (name === "")
            continue
        const list = apps[id] || (apps[id] = [])
        const entry = list.find(app => app.name === name)
        if (entry)
            entry.count++
        else
            list.push({ name: name, count: 1, appId: String(client["class"] || client.initialClass || "") })
    }
    return apps
}

// How a workspace is named: "numbers", "kanji", "dots" or a list of labels.
// Past the end of a list, its number.
var kanjiNumbers = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
function workspaceLabel(id, style) {
    if (style === "dots")
        return "•"
    const labels = Array.isArray(style) ? style : style === "kanji" ? kanjiNumbers : []
    return labels[id - 1] || String(id)
}

// The first of `wanted` that is installed; the first one, left to the system's
// substitution, if none is.
function pickFont(wanted, installed) {
    const names = wanted.filter(name => name !== "")
    return names.find(name => installed.indexOf(name) >= 0) || names[0] || ""
}

// `hyprctl layers -j` → vertical centre of the top bar: Waybar's, or else that
// of anything as wide and flat as a bar. Looks at this monitor first; null if
// invalid or there is no bar.
function barCenterFromLayers(json, ownScreen) {
    let monitors
    try {
        monitors = JSON.parse(json)
    } catch (error) {
        return null
    }
    if (!monitors)
        return null
    const tests = [layer => layer.namespace === "waybar" && layer.y < 200 && layer.h < 200,
        // `y` counts from the corner of the whole desktop: monitors below
        // another one only find Waybar.
        layer => layer.namespace !== "earbud-island" && layer.y < 60 && layer.h >= 16 && layer.h <= 100
            && layer.w >= 600]
    const names = Object.keys(monitors).sort((a, b) => (b === ownScreen) - (a === ownScreen))
    for (const isBar of tests) {
        for (const name of names) {
            const levels = monitors[name].levels || {}
            for (const level in levels) {
                const bar = levels[level].find(layer => layer.h > 0 && isBar(layer))
                if (bar)
                    return bar.y + bar.h / 2
            }
        }
    }
    return null
}

function specialName(name) {
    return String(name || "").replace(/^special:/, "")
}

// activespecial>>special:magic,eDP-1 when it opens, >>,eDP-1 when it closes.
// Returns the special name ("" when closed), or null for another monitor.
function parseSpecialEvent(data, ownScreen) {
    const comma = data.lastIndexOf(",")
    const monitor = comma >= 0 ? data.slice(comma + 1) : ""
    if (ownScreen !== "" && monitor !== "" && monitor !== ownScreen)
        return null
    return specialName(comma >= 0 ? data.slice(0, comma) : data)
}

// `hyprctl monitors -j` → special workspace open on this monitor (else the
// focused or first one), "" when none, null if invalid.
function specialFromMonitors(json, ownScreen) {
    let monitors
    try {
        monitors = JSON.parse(json)
    } catch (error) {
        return null
    }
    if (!Array.isArray(monitors))
        return null
    const monitor = monitors.find(entry => entry.name === ownScreen) || monitors.find(entry => entry.focused) || monitors[0]
    return monitor && monitor.specialWorkspace ? specialName(monitor.specialWorkspace.name) : ""
}

// "@define-color role #rrggbb;" from a GTK colours file.
function colorFromCss(css, role, fallback) {
    const match = css.match(new RegExp("@define-color\\s+" + role + "\\s+(#[0-9a-fA-F]{6});"))
    return match ? match[1] : fallback
}

// The loop mode after `mode` in the repeat button's cycle.
function nextLoopMode(mode) {
    const next = { None: "Playlist", Playlist: "Track", Track: "None" }
    return next[mode] || "None"
}

// The view `step` places from `current`, wrapping around; "" if there is
// nowhere to go.
function neighbourView(views, current, step) {
    const index = views.indexOf(current)
    if (index < 0 || views.length < 2)
        return ""
    return views[(index + step + views.length) % views.length]
}

// ── Media ──────────────────────────────────────────────────────────────────

// The MPRIS player to follow, from descriptors {id, playing, paused}. The
// current one stays while it plays, or while it is paused and nothing else
// plays; with `holding` (a pause so short it may be a seek) it stays anyway.
// Otherwise the first playing, else the first paused, else "".
function pickPlayer(players, currentId, holding) {
    const current = players.find(player => player.id === currentId)
    const playing = players.find(player => player.playing)
    if (current && (current.playing || (current.paused && (holding || !playing))))
        return current.id
    if (playing)
        return playing.id
    const paused = players.find(player => player.paused)
    return paused ? paused.id : ""
}

// What the island should make of the followed player:
//   "playing"  show the music as playing
//   "paused"   keep the music on screen, shown as paused
//   "idle"     the music no longer holds the island
// `raw` is "playing", "paused" or "gone" (stopped, or off the bus) and
// `elapsed` the milliseconds since it last was "playing". Browsers report a
// pause while the seek bar is held, so a short one (limits.glitch) does not
// show at all and a longer one keeps the view for limits.pause. A player that
// left gets limits.gone, enough for the gap between two tracks.
function mediaPhase(previous, raw, elapsed, limits) {
    if (raw === "playing")
        return "playing"
    if (previous === "idle")
        return "idle"
    const limit = raw === "paused" ? limits.pause : limits.gone
    if (elapsed >= limit)
        return "idle"
    return elapsed < limits.glitch ? "playing" : "paused"
}

// Milliseconds until mediaPhase() changes by itself; -1 if it will not.
function mediaPhaseDelay(phase, raw, elapsed, limits) {
    if (raw === "playing" || phase === "idle")
        return -1
    const limit = raw === "paused" ? limits.pause : limits.gone
    const next = phase === "playing" ? Math.min(limits.glitch, limit) : limit
    return Math.max(1, next - elapsed)
}

// ── Navigation ─────────────────────────────────────────────────────────────

// The panel a collapsed view expands into, by click or gesture: what relates
// to what the island was showing. "" is the media player. Clicking the
// workspace pill outside a kanji opens the control centre; the gesture, which
// has no pointer to pick a workspace with, opens their overview.
function expansionPanelFor(view, gesture) {
    const panels = { clock: "control", timer: "control", osd: "control", device: "details",
        workspaces: gesture ? "overview" : "control" }
    return panels[view] || ""
}

// ── Motion ─────────────────────────────────────────────────────────────────

// Advances a damped spring by `dt` seconds. `offset` is the distance to the
// target; `response` the period of the undamped spring in seconds; `damping`
// 1 for no overshoot, lower for some. The exact solution, so the result does
// not depend on the frame rate and an interrupted movement keeps its speed.
function springStep(offset, velocity, dt, response, damping) {
    const omega = 2 * Math.PI / response
    const ratio = Math.min(0.999, damping)
    const decay = ratio * omega
    const wave = omega * Math.sqrt(1 - ratio * ratio)
    const fade = Math.exp(-decay * dt)
    const cosine = Math.cos(wave * dt)
    const sine = Math.sin(wave * dt)
    return {
        offset: fade * (offset * (cosine + decay / wave * sine) + velocity / wave * sine),
        velocity: fade * (velocity * (cosine - decay / wave * sine) - offset * omega * omega / wave * sine)
    }
}

// ── System ─────────────────────────────────────────────────────────────────

// "3 h 10 min", "42 min"; "" when unknown or under a minute.
function formatDuration(seconds) {
    const minutes = Math.round(Number(seconds) / 60)
    if (!(minutes > 0))
        return ""
    const hours = Math.floor(minutes / 60)
    if (hours === 0)
        return minutes + " min"
    return hours + " h" + (minutes % 60 > 0 ? " " + minutes % 60 + " min" : "")
}

// Names of the programs behind some streams, each once and in order. A
// browser opens one stream per tab, all with the same name. `tr` translates.
function appNames(names, tr) {
    const seen = []
    for (const name of names) {
        const clean = String(name || "").replace(/ input$/i, "").trim() || tr("An app")
        if (!seen.includes(clean))
            seen.push(clean)
    }
    return seen
}

// Programs capturing the screen after Hyprland's "screencast" event: "1,…"
// when one starts and "0,…" when it stops. The stop of a capture older than
// the island must not take the count below zero.
function countCaptures(count, eventData) {
    const state = String(eventData || "").split(",")[0]
    return state === "1" ? count + 1 : state === "0" ? Math.max(0, count - 1) : count
}

// Readable name of a PipeWire output (`tr` translates). Bluetooth ones carry the device's; the
// sound card's say "Raptor Lake-P/U/H cAVS HDMI / DisplayPort 3 Output".
function outputName(node, description, tr) {
    const text = String(description || node || "")
    if (!/^alsa_output/.test(node))
        return text
    const port = text.match(/(?:HDMI|DisplayPort)\D*(\d*)/i)
    if (port)
        return port[1] ? tr("Display %1", port[1]) : tr("Display")
    if (/headphone|headset/i.test(text))
        return tr("Wired headphones")
    return /speaker|analog/i.test(text) ? tr("Speakers") : text
}

// Networks for the Wi-Fi list, from {name, connected, known, signal}: named
// ones only, the connected first, then known, then by signal; one per name.
function sortNetworks(networks) {
    const best = {}
    for (const network of networks) {
        if (!network.name)
            continue
        const seen = best[network.name]
        if (!seen || (network.connected && !seen.connected)
                || (network.connected === seen.connected && network.signal > seen.signal))
            best[network.name] = network
    }
    return Object.keys(best).map(name => best[name]).sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signal - a.signal)
        || a.name.localeCompare(b.name))
}

// Days before the 1st and rows the month needs, weeks starting on Monday.
// `weekStart` is the day weeks begin on, as Date.getDay() counts them.
function monthGrid(year, month, weekStart) {
    const leading = (new Date(year, month, 1).getDay() - (weekStart ?? 1) + 7) % 7
    const days = new Date(year, month + 1, 0).getDate()
    return { leading: leading, rows: Math.ceil((leading + days) / 7) }
}

// The calendar's pages hang from their top edge, the earlier month over the
// later one. `pages` is { upper, lower, lift, to }: two months, how far the
// upper page is turned up (0 covers the lower one, 1 is gone) and where it is
// heading. Returns the pages that lead to `target` from there, even midway:
// the page most in sight stays and only the other one changes month.
function turnPage(pages, target) {
    const { upper, lower, lift, to } = pages
    const current = to === 1 ? lower : upper
    if (target === current)
        return pages
    const turning = lift !== to
    if (target > current) {
        if (turning && (lift < 0.5 || lower >= target))
            return { upper: upper, lower: target, lift: lift, to: 1 }
        return { upper: current, lower: target, lift: 0, to: 1 }
    }
    if (turning && (lift >= 0.5 || upper <= target))
        return { upper: target, lower: lower, lift: lift, to: 0 }
    return { upper: target, lower: current, lift: 1, to: 0 }
}

// How far below its hinge the free edge of a page `height` tall is seen when
// it is turned `degrees` towards the eye (QtQuick's Rotation looks at it from
// 1024 px away).
function pageEdge(height, degrees) {
    const angle = degrees * Math.PI / 180
    return height * Math.cos(angle) / (1 - height * Math.sin(angle) / 1024)
}

// Milliseconds a notice stays: what it takes to read, more if it offers
// something to press.
function noticeDuration(text, offers) {
    return Math.min(offers ? 12000 : 9000, (offers ? 9000 : 4000) + 60 * String(text).length)
}

// ── Earbuds ────────────────────────────────────────────────────────────────

// A line of earbuds.py → { left, right, case, noise }, each part
// { level, charging, place, at, open } with -1, false, "", 0 and false for the
// unknown; null if the line is no such report. Only the case can be `open`.
function parseEarbuds(line) {
    let report
    try {
        report = JSON.parse(line)
    } catch (error) {
        return null
    }
    if (!report || typeof report !== "object" || (!report.left && !report.right))
        return null
    const part = value => ({
        level: Number.isFinite(value?.level) ? Math.max(0, Math.min(100, value.level)) : -1,
        charging: value?.charging === true,
        place: ["ear", "out", "case"].includes(value?.place) ? value.place : "",
        at: Number.isFinite(value?.at) ? value.at : 0,
        open: value?.open === true
    })
    return { left: part(report.left), right: part(report.right), "case": part(report["case"]),
        noise: ["cancel", "off", "ambient"].includes(report.noise) ? report.noise : "" }
}

// What the earbuds are doing, in a couple of words.
function earbudsStatus(left, right, tr) {
    const worn = [left, right].filter(bud => bud.place === "ear").length
    if (worn === 2)
        return tr("In your ears")
    if (worn === 1)
        return left.place === "ear" ? tr("Only the left one on") : tr("Only the right one on")
    if (left.place === "case" && right.place === "case")
        return left.charging || right.charging ? tr("Charging in the case") : tr("In the case")
    return left.place !== "" && right.place !== "" ? tr("Not worn") : tr("Connected")
}

// Brands whose earbuds speak the protocol of scripts/earbuds.py, by the start
// of their name, and whether their noise modes are known to be told apart
// (NOISE_BRANDS there). Another that speaks it only needs its line here.
var earbudBrands = [
    { name: "realme", noise: true },
    { name: "oppo", noise: false },
    { name: "oneplus", noise: false }
]
function earbudBrand(name) {
    const first = String(name || "").trim().split(/[\s_-]/)[0].toLowerCase()
    return earbudBrands.find(brand => brand.name === first) ?? null
}

// "earbuds", "headphones" or "speaker", from BlueZ's icon for the device and
// its name. Most earbuds say they are a headset, so the name decides.
function audioKind(icon, name) {
    const text = String(name || "")
    if (icon === "audio-card" || icon === "audio-speakers"
            || /speaker|soundbar|soundlink|soundcore [23]\b|\bboom|\bjbl (go|flip|charge|clip|xtreme|pulse)|\broam\b|altavoz|homepod|\becho\b/i.test(text))
        return "speaker"
    return /buds?\b|buds|\bpods?\b|airpods|earpods|earphone|earbud|\btws\b|\bwf-|\bear\b|airdots|freeclip|\bdots\b|liberty|elite \d|momentum true|quietcomfort (ultra )?earbuds|in-ear/i.test(text)
        ? "earbuds" : "headphones"
}

// The panel of the earbuds as each one goes into the case, 0 (out) to 1 (in):
// the centre (from the middle) and the height of the case and of the buds that
// are out, and the centres of the readings under them. Each combination has
// its own arrangement and a trip blends one into the other, so whatever is
// left makes room meanwhile.
function earbudStage(left, right) {
    const ease = t => t * t * (3 - 2 * t)
    const l = ease(left), r = ease(right)
    const blend = (none, onlyLeft, onlyRight, both) =>
        none * (1 - l) * (1 - r) + onlyLeft * l * (1 - r) + onlyRight * (1 - l) * r + both * l * r
    return {
        box: { x: blend(0, -66, 66, 0), size: blend(94, 106, 106, 110) },
        left: { x: -125 * (1 - r) - 112 * r, size: 78 + 6 * r },
        right: { x: 125 * (1 - l) + 112 * l, size: 78 + 6 * l },
        readings: {
            left: blend(-125, -111, -112, -96),
            "case": blend(0, -21, 21, 0),
            right: blend(125, 112, 111, 96)
        }
    }
}

// The way of a bud into its case, `progress` 0 (outside) to 1 (seated): how
// far it has been raised over the case, how far across and how far down into
// its well, each 0 to 1. Up first, so it never crosses the case's side.
function dockPath(progress) {
    const part = (from, to) => {
        const t = Math.max(0, Math.min(1, (progress - from) / (to - from)))
        return t * t * (3 - 2 * t)
    }
    return { raised: part(0, 0.4), across: part(0.08, 0.6), down: part(0.6, 1) }
}

// "5 min ago", "2 h ago", "3 d ago"; "" for less than two minutes.
function formatAgo(seconds, tr) {
    const minutes = Math.floor(seconds / 60)
    if (!(minutes >= 2))
        return ""
    if (minutes < 60)
        return tr("%1 min ago", minutes)
    const hours = Math.floor(minutes / 60)
    return hours < 24 ? tr("%1 h ago", hours) : tr("%1 d ago", Math.floor(hours / 24))
}

// The warning threshold a falling level has just crossed (20 or 10), 0 for
// none. `warned` is the last one announced, 100 after a charge.
function lowBatteryStep(level, warned) {
    const threshold = level < 0 ? 100 : level <= 10 ? 10 : level <= 20 ? 20 : 100
    return threshold < warned ? threshold : 0
}

// `next` in the order of `previous`: what was there stays in its place, what is
// new goes last and what has gone is left out.
function keepOrder(previous, next) {
    const kept = previous.filter(entry => next.includes(entry))
    return kept.concat(next.filter(entry => !kept.includes(entry)))
}
