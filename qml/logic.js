.pragma library

// Pure helpers used by EarbudIsland.qml: no QML objects, no state, so they
// can be tested on their own (tests/qml/tst_logic.qml).

// `index` brought into 0 … count - 1, going round both ways.
function wrap(index, count) { return ((index % count) + count) % count }

// Spotify track ids used by spotifast's on-disk lyrics cache.
function spotifyTrackId(url) {
    const match = String(url || "").trim().match(/^(?:spotify:track:|https?:\/\/open\.spotify\.com\/(?:intl-[a-z-]+\/)?track\/)([A-Za-z0-9]{22})(?:[?#].*)?$/)
    return match ? match[1] : ""
}

// How many steps `index` is from the front of a dial of `count` at `turn`, the
// short way round.
function dialOffset(index, turn, count) {
    const offset = wrap(index - turn, count)
    return offset > count / 2 ? offset - count : offset
}

// A place in a short line: what comes before its address ("Dentist, 5 High
// Street" → "Dentist").
function shortPlace(place) { return String(place || "").split(",")[0].trim() }

// Whether a new brightness is worth announcing: not when the screen dims with
// nobody there (`idle`), nor when it then goes back to where it was.
// `undimmed` is that level, -1 if it has not dimmed by itself.
function brightnessChange(level, last, undimmed, idle) {
    if (last < 0 || Math.abs(level - last) <= 0.001)
        return { announce: false, undimmed: undimmed }
    if (idle)
        return { announce: false, undimmed: undimmed < 0 ? last : undimmed }
    return { announce: undimmed < 0 || Math.abs(level - undimmed) > 0.01, undimmed: -1 }
}

// lyrics.py output: a first line with the kind, then the lyrics. Only
// "SYNCED" (LRC) text yields lines; one line may carry several time tags.
function parseLyricsText(text) {
    const lines = text.split("\n").slice(0, 5001)
    const kind = (lines.shift() || "").trim()
    const parsed = []
    if (kind === "SYNCED") {
        const tag = /\[(\d+):(\d+(?:[.:]\d+)?)\]/g
        for (const rawLine of lines.slice(0, 5000)) {
            const line = rawLine.slice(0, 1000)
            const body = line.replace(/\[[^\[\]]*\]/g, "").trim()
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
// are left out. At most 12, and the focused one is never the one cut off. One
// with a name (`named`) goes last, so that the numbers stay in their places.
function workspaceIdsFor(ids, focusedId, named) {
    const all = [1, 2, 3, 4, 5]
    for (const id of ids)
        if (id > 0 && !all.includes(id))
            all.push(id)
    const others = all.filter(id => id !== focusedId).sort((a, b) => a - b)
        .slice(0, focusedId > 0 || named === true ? 11 : 12)
    if (named === true)
        return others.concat([focusedId])
    if (focusedId > 0)
        others.push(focusedId)
    return others.sort((a, b) => a - b)
}

// One with a name instead of a number: its id is negative, as that of the
// special ones.
function isNamedWorkspace(workspace) {
    return workspace?.id < 0 && String(workspace.name ?? "") !== "" && !/^special(:|$)/.test(workspace.name)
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
    const apps = Object.create(null)
    for (const client of clients) {
        const id = Number(client && client.workspace ? client.workspace.id : 0)
        if (!(id > 0 || isNamedWorkspace(client?.workspace)) || client.mapped === false || client.hidden === true)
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

// The address of a file for an Image: its path may have spaces, accents or "#".
function fileUrl(path) {
    return "file://" + String(path).split("/").map(encodeURIComponent).join("/")
}

// Where each window is on its screen, for the overview: { workspace: [{ address,
// appId, x, y, width, height }] } in fractions of the screen, the topmost
// last. `clients` is `hyprctl clients -j`, whose sizes are the layout's, and
// `screens` [{ id, x, y, width, height, scale, transform }] with the size of
// the panel itself.
function workspaceWindows(clients, screens) {
    let rows
    try {
        rows = JSON.parse(clients)
    } catch (error) {
        return {}
    }
    const result = {}
    // Tiled windows stay under the floating ones, and these under a full screen.
    const layer = row => row.fullscreen > 0 ? 2 : row.floating ? 1 : 0
    const list = (Array.isArray(rows) ? rows : []).filter(row => (row?.workspace?.id > 0 || isNamedWorkspace(row?.workspace)) && row.mapped !== false && row.hidden !== true)
        .sort((a, b) => layer(a) - layer(b) || b.focusHistoryID - a.focusHistoryID)
    for (const row of list) {
        const screen = screens.find(entry => entry.id === row.monitor)
        if (!screen || !Array.isArray(row.at) || !Array.isArray(row.size))
            continue
        const turned = screen.transform % 2 === 1
        const width = (turned ? screen.height : screen.width) / screen.scale
        const height = (turned ? screen.width : screen.height) / screen.scale
        const left = Math.max(0, (row.at[0] - screen.x) / width)
        const top = Math.max(0, (row.at[1] - screen.y) / height)
        const right = Math.min(1, (row.at[0] + row.size[0] - screen.x) / width)
        const bottom = Math.min(1, (row.at[1] + row.size[1] - screen.y) / height)
        if (!(right > left && bottom > top))
            continue
        const entry = { address: String(row.address).replace(/^0x/, ""), appId: String(row["class"] || row.initialClass || ""),
            x: left, y: top, width: right - left, height: bottom - top }
        result[row.workspace.id] = (result[row.workspace.id] ?? []).concat([entry])
    }
    return result
}

// The battery among UPower's devices (the answer of EnumerateDevices), "" for
// none. Not those of a mouse or some headphones.
function upowerBattery(text) {
    return String(text).match(/"(\/org\/freedesktop\/UPower\/devices\/battery_[A-Za-z0-9_]+)"/)?.[1] ?? ""
}
// `busctl get-property` of its ChargeThresholdSupported, ChargeThresholdEnabled
// and ChargeEndThreshold, one to a line.
function parseChargeLimit(text) {
    const [supported, enabled, end] = String(text).trim().split("\n")
    const limit = Number(String(end ?? "").split(" ")[1])
    return { supported: supported === "b true" && limit > 0 && limit < 100, enabled: enabled === "b true", end: limit || 0 }
}

// How a workspace is named: "numbers", "kanji", "dots" or a list of labels.
// Past the end of a list, its number; without a number, the start of its `name`.
var kanjiNumbers = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
function workspaceLabel(id, style, name) {
    if (style === "dots")
        return "•"
    if (id < 0)
        return [...String(name ?? "")].slice(0, 3).join("") || "•"
    const labels = Array.isArray(style) ? style : style === "kanji" ? kanjiNumbers : []
    return labels[id - 1] || String(id)
}

// The first of `wanted` that is installed; the first one, left to the system's
// substitution, if none is.
function pickFont(wanted, installed) {
    const names = wanted.filter(name => name !== "")
    return names.find(name => installed.indexOf(name) >= 0) || names[0] || ""
}

// `hyprctl layers -j`, or [monitors, layers] with `hyprctl monitors -j` before
// it → vertical centre of the top bar in its monitor: Waybar's, or else that of
// anything as wide and flat as a bar. The bar of another monitor only counts
// while this one is not in the list; null if invalid or there is no bar.
function barCenterFromLayers(json, ownScreen) {
    let read
    try {
        read = JSON.parse(json)
    } catch (error) {
        return null
    }
    const [screens, monitors] = Array.isArray(read) ? read : [[], read]
    if (!monitors)
        return null
    // `y` counts from the corner of the whole desktop.
    const origin = name => (Array.isArray(screens) ? screens : []).find(screen => screen.name === name)?.y ?? 0
    const tests = [(layer, top) => layer.namespace === "waybar" && top < 200 && layer.h < 200,
        (layer, top) => layer.namespace !== "earbud-island" && top < 60 && layer.h >= 16 && layer.h <= 100
            && layer.w >= 600]
    const names = monitors[ownScreen] ? [ownScreen] : Object.keys(monitors)
    for (const isBar of tests) {
        for (const name of names) {
            const levels = monitors[name].levels || {}
            const start = origin(name)
            for (const level in levels) {
                const bar = levels[level].find(layer => layer.h > 0 && layer.y - start > -layer.h / 2
                    && isBar(layer, layer.y - start))
                if (bar)
                    return bar.y - start + bar.h / 2
            }
        }
    }
    return null
}

// A text as one word for the shell, whatever is in it.
function shellQuote(text) {
    return "'" + String(text).replace(/'/g, "'\\''") + "'"
}
// A text as a string of Lua: JSON's, but for how each writes "\u001b".
function luaString(text) {
    return JSON.stringify(String(text)).replace(/\\(?:u([0-9a-f]{4})|.)/gi, (found, code) => code ? "\\u{" + code + "}" : found)
}

// Whether one of `names` is on the system bus, there or to be started when it
// is called, from the bus's own lists. With no answer nobody can tell: true.
function onBus(answer, names) {
    const text = String(answer ?? "")
    return text.trim() === "" || names.some(name => text.includes('"' + name + '"'))
}

// What there is of Wi-Fi: "unmanaged" (no NetworkManager to ask), "missing" (no
// adapter), "blocked", "off" or "on".
function wifiState(managed, adapter, blocked, enabled) {
    return !managed ? "unmanaged" : !adapter ? "missing" : blocked ? "blocked" : enabled ? "on" : "off"
}

// Whether the clock counts to 12: `use24h` says, or with "auto" the way the
// system writes the time ("h:mm AP"; what is quoted in it is only text).
function twelveHours(use24h, systemFormat) {
    return use24h === "auto" ? /a/i.test(String(systemFormat ?? "").replace(/'[^']*'/g, "")) : use24h === false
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

// The collapsed view nobody picked: music, the earbuds when summoned, else
// where the island rests. `views` are the ones available right now.
function automaticView(views, defaultView, musicHeld, summoned) {
    if (!musicHeld && views.includes("music"))
        return "music"
    if (summoned && views.includes("device"))
        return "device"
    return defaultView !== "clock" && views.includes("workspaces") ? "workspaces" : "clock"
}

// The collapsed view on screen. `choice` is a view, "" for the automatic one,
// or "default" while nothing was picked.
function collapsedView(views, choice, defaultView, automatic) {
    const wanted = choice === "default" ? defaultView : choice
    return views.includes(wanted) ? wanted : automatic
}

// What to remember of a view picked by a swipe: back on the default one nothing
// is picked any more, and on the automatic one it goes on choosing.
function viewPicked(view, defaultView, automatic) {
    return view === defaultView ? "default" : view === automatic ? "" : view
}

// Whether a picked view is not there (yet, or any more).
function awaitingView(views, choice) {
    return ["music", "clock", "device", "workspaces"].includes(choice) && !views.includes(choice)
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

// Whether a player is a browser: then any page it has open chose its cover.
// By its D-Bus name ("org.mpris.MediaPlayer2.firefox.instance_1_42") or its
// desktop file ("app.zen_browser.zen"). The short names are also words, and
// count only when whole.
function isBrowser(dbusName, desktopEntry) {
    const names = String(dbusName || "").replace(/^org\.mpris\.MediaPlayer2\./i, "") + " " + String(desktopEntry || "")
    return /(?:^|[^a-z])(?:firefox|librewolf|floorp|waterfox|seamonkey|palemoon|icecat|chrom(?:e|ium)|brave|vivaldi|opera|msedge|thorium|qutebrowser|falkon|epiphany|konqueror|(?:browser|zen|edge|helium|mullvad|tor)(?![a-z]))/i.test(names)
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
// The same for { others, own }: Hyprland may take the overview's pictures of
// the windows ("1,1") for one more. Those that start while it takes them
// (`previewing`) are the island's, and so are as many stops.
function sortCaptures(count, eventData, previewing) {
    const [state, owner] = String(eventData || "").split(",")
    const own = owner === "1" && (state === "1" ? previewing : count.own > 0)
    return own ? { others: count.others, own: countCaptures(count.own, eventData) }
        : { others: countCaptures(count.others, eventData), own: count.own }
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
    const best = Object.create(null)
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

// How many notices are up at once, and how many more may wait.
var noticesShown = 3
var noticesWaiting = 4

// The list with a notice more. The same one again (two events may share their
// title) takes the place and the id of the old one. With too many waiting, the
// one that has waited the longest goes: those on screen stay.
function withNotice(list, notice) {
    const same = other => other.title === notice.title && (other.event?.id ?? "") === (notice.event?.id ?? "")
    const old = list.find(same)
    if (old)
        return list.map(other => other === old ? Object.assign({}, notice, { id: old.id }) : other)
    return list.slice(0, noticesShown).concat(list.slice(noticesShown).concat([notice]).slice(-noticesWaiting))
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

// ── Agenda ─────────────────────────────────────────────────────────────────
// What scripts/gcal.py says and keeps (its header has the format). A day is
// its text, "YYYY-MM-DD", in local time: such texts sort and compare as days
// do. Days are counted on the calendar, never in milliseconds: with summer
// time some last 23 or 25 hours.

function dayKey(date) {
    const pad = (value, size) => String(value).padStart(size, "0")
    return pad(date.getFullYear(), 4) + "-" + pad(date.getMonth() + 1, 2) + "-" + pad(date.getDate(), 2)
}

// The day `count` days after (or before) `key`. UTC only does the sums here:
// it has no summer time.
function addDays(key, count) {
    const [year, month, day] = key.split("-").map(Number)
    return new Date(Date.UTC(year, month - 1, day + count)).toISOString().slice(0, 10)
}

// The moment the day begins, as a Date.
function dayStart(key) {
    const [year, month, day] = key.split("-").map(Number)
    return new Date(year, month - 1, day)
}

function isDay(text) {
    return /^\d{4}-\d\d-\d\d$/.test(text) && addDays(text, 0) === text
}

// An event of the cache, ready to use, or null if it makes no sense. `first`
// and `last` are the days it takes, both included: one that ends at midnight
// does not take the next. `start` and `end` are milliseconds, and 0 for an
// all-day event: that one is days, not moments.
function calendarEvent(raw, color) {
    const allDay = raw.allDay === true
    let start = 0, end = 0, first = raw.start, last = raw.start
    if (allDay) {
        if (!isDay(raw.start) || !isDay(raw.end) || raw.end < raw.start)
            return null
        if (raw.end > raw.start)
            last = addDays(raw.end, -1)
    } else {
        const moment = /^\d{4}-\d\d-\d\dT\d\d:\d\d(:\d\d(\.\d+)?)?(Z|[+-]\d\d:\d\d)$/
        if (!moment.test(raw.start) || !moment.test(raw.end))
            return null
        start = Date.parse(raw.start)
        end = Date.parse(raw.end)
        if (!(end >= start))
            return null
        first = dayKey(new Date(start))
        last = end > start ? dayKey(new Date(end - 1)) : first
    }
    const text = value => typeof value === "string" ? value : ""
    const link = value => text(value).startsWith("https://") ? value : ""
    const remind = Array.isArray(raw.remind) ? raw.remind.filter(value => Number.isInteger(value) && value >= 0) : []
    return { id: text(raw.id), calendar: raw.calendar, color: color, title: text(raw.title), place: text(raw.place),
        meet: link(raw.meet), link: link(raw.link), remind: remind, allDay: allDay, start: start, end: end, first: first, last: last }
}

// The cache file → { syncedAt, covers, calendars, events }, null if it is not
// one. What is wrong inside it is left out.
function parseCalendar(text) {
    let cache
    try {
        cache = JSON.parse(text)
    } catch (error) {
        return null
    }
    if (cache?.version !== 1 || !isDay(cache.covers?.from) || !isDay(cache.covers.to)
            || !Array.isArray(cache.calendars) || !Array.isArray(cache.events))
        return null
    const calendars = cache.calendars.filter(calendar => typeof calendar?.id === "string").map(calendar => ({
        id: calendar.id,
        name: typeof calendar.name === "string" ? calendar.name : "",
        color: /^#[0-9a-f]{6}$/i.test(calendar.color) ? calendar.color : "#4285f4",
        primary: calendar.primary === true,
        loaded: calendar.loaded !== false
    }))
    const events = []
    for (const raw of cache.events) {
        const calendar = calendars.find(entry => entry.id === raw?.calendar)
        const event = calendar ? calendarEvent(raw, calendar.color) : null
        if (event)
            events.push(event)
    }
    return { syncedAt: Number.isFinite(cache.syncedAt) ? cache.syncedAt : 0,
        covers: { from: cache.covers.from, to: cache.covers.to }, calendars: calendars, events: events }
}

// { day: [event, …] } for the days in `covers` that have any. Worked out once
// for the whole cache; everything about one day is then a look-up.
function eventsByDay(events, covers) {
    const index = {}
    if (!covers)
        return index
    for (const event of events) {
        let day = event.first > covers.from ? event.first : covers.from
        for (; day <= event.last && day < covers.to; day = addDays(day, 1))
            (index[day] || (index[day] = [])).push(event)
    }
    return index
}

// Which part of an event falls on a day it takes: "all" of the day, the
// event "whole", or only its "start" or its "end".
function dayPart(event, key) {
    if (event.allDay || (event.start <= dayStart(key).getTime() && event.end >= dayStart(addDays(key, 1)).getTime()))
        return "all"
    return event.first < key ? "end" : event.last > key ? "start" : "whole"
}

// What takes the whole day first, then by time.
function agendaOrder(a, b) {
    return (b.part === "all") - (a.part === "all") || a.event.start - b.event.start
        || a.event.end - b.event.end || a.event.title.localeCompare(b.event.title)
}

// The events of a day in order, as [{ event, key, part }] (see dayPart).
function dayAgenda(index, key) {
    return (index[key] || []).map(event => ({ event: event, key: key, part: dayPart(event, key) })).sort(agendaOrder)
}

// What is on or still to come at `from` (a Date), in the `days` days that
// start with that one: at most `max`, like dayAgenda's, each event once, on
// its first day there.
function upcoming(events, from, days, max) {
    const today = dayKey(from)
    const limit = addDays(today, days)
    const now = from.getTime()
    return events.filter(event => event.first < limit && event.last >= today
            && (event.allDay || event.end > now || event.start >= now))
        .map(event => {
            const key = event.first > today ? event.first : today
            return { event: event, key: key, part: dayPart(event, key) }
        })
        .sort((a, b) => a.key < b.key ? -1 : a.key > b.key ? 1 : agendaOrder(a, b))
        .slice(0, max)
}

// Colours of the calendars with something on a day: up to three different
// ones, in the order of `calendars` so each keeps its place.
function dayMarks(index, key, calendars) {
    const events = index[key]
    if (!events)
        return []
    const colors = []
    for (const calendar of calendars)
        if (!colors.includes(calendar.color) && events.some(event => event.calendar === calendar.id))
            colors.push(calendar.color)
    return colors.slice(0, 3)
}

// What stands out in the calendar, from its file (see MarksController).
function parseMarks(text) {
    let read = null
    try { read = JSON.parse(text) } catch (error) {}
    const days = {}
    for (const key in read?.days ?? {})
        if (/^\d{4}-\d\d-\d\d$/.test(key) && /^#[0-9a-f]{6}$/i.test(read.days[key]))
            days[key] = read.days[key]
    return { calendars: Array.isArray(read?.calendars) ? read.calendars.filter(name => typeof name === "string") : [], days: days }
}
// The colours a day can take: those of the user's own calendars, each once, or
// `spare` without any. Few, as they come one after another.
function markColors(calendars, spare) {
    const own = [...new Set(calendars.map(calendar => calendar.color))]
    return (own.length > 0 ? own : spare).slice(0, 6)
}
// The one after `color`, the first for none, and "" after the last.
function nextMark(color, colors) {
    return colors[colors.indexOf(color) + 1] ?? ""
}

// What is known of a day: "full", "partial" (some calendar could not be read)
// or "none". Only a "full" day without events is free.
function dayCoverage(covers, calendars, key) {
    if (!covers || key < covers.from || key >= covers.to)
        return "none"
    const loaded = calendars.filter(calendar => calendar.loaded).length
    return loaded === calendars.length ? "full" : loaded > 0 ? "partial" : "none"
}

// When an entry of dayAgenda or upcoming is. `clock` writes the time of a
// Date (12 or 24 h) and `tr` translates.
function eventWhen(entry, tr, clock) {
    const { event, part } = entry
    if (part === "all")
        return tr("All day")
    if (part === "start")
        return tr("From %1", clock(new Date(event.start)))
    if (part === "end")
        return tr("Until %1", clock(new Date(event.end)))
    const start = clock(new Date(event.start))
    return event.end > event.start ? start + "–" + clock(new Date(event.end)) : start
}

// "1 h 30 min"; "" for an all-day event or one that takes no time.
function eventDuration(event) {
    return formatDuration((event.end - event.start) / 1000)
}

function eventDays(event, tr, formatDate) {
    const first = event.allDay ? event.first : dayKey(new Date(event.start))
    const last = event.allDay ? event.last : dayKey(new Date(Math.max(event.start, event.end - 1)))
    const label = key => {
        const date = dayStart(key)
        const text = formatDate(date, tr("dddd, d MMMM"))
        return text.charAt(0).toUpperCase() + text.slice(1)
    }
    return first === last ? label(first) : label(first) + " – " + label(last)
}

function eventHours(event, tr, clock) {
    if (event.allDay) return tr("All day")
    const duration = eventDuration(event)
    const hours = clock(new Date(event.start)) + (event.end > event.start ? "–" + clock(new Date(event.end)) : "")
    return duration ? hours + " · " + duration : hours
}

// Flatten one chosen day and the following days that have events into a
// stable keyed model for the agenda ListView.
function agendaRows(index, covers, calendars, selected, max, shell, tints, opened, width) {
    const rows = []
    let key = selected
    for (let day = 0; day < 370 && rows.length < max; day++, key = addDays(key, 1)) {
        const events = dayAgenda(index, key)
        if (day > 0 && events.length === 0) continue
        rows.push({ id: "day:" + key, kind: "day", key: key, shell: shell, first: rows.length === 0,
            tint: shell?.themeOnSurface, open: opened, width: width })
        if (events.length) {
            for (const entry of events) rows.push({ id: "event:" + entry.event.calendar + ":" + entry.event.id + ":" + key, kind: "event", key: key,
                entry: entry, shell: shell, first: false, tint: tints?.[entry.event.color] ?? shell?.themeOnSurface, open: opened, width: width })
        } else {
            const coverage = dayCoverage(covers, calendars, key)
            rows.push({ id: "note:" + key, kind: "note", key: key, shell: shell, first: false, tint: shell?.themeOnSurface, open: opened, width: width,
                note: coverage === "full" ? "free" : coverage === "partial" ? "partial" : "unknown" })
        }
    }
    return rows.slice(0, max)
}

// The colour a calendar is drawn in: its own, which tells it from the others in
// any theme, with the lightness that reads over a dark or a light surface.
function calendarLightness(lightness, onDark) {
    return onDark ? Math.max(0.5, lightness) : Math.min(0.45, lightness)
}

// Milliseconds until the next look at the Bluetooth devices: soon after a
// change or before the first answer, else once a minute. While the service
// does not answer it waits twice as long each time, up to that minute.
function scanDelay(soon, failures) {
    return soon ? Math.min(60000, 2500 * Math.pow(2, Math.max(0, Math.min(5, failures)))) : 60000
}

// The events to tell of now, the first to start first: [{ event, keys,
// minutes }], without those in `told`, the keys of the ones before. `mode`:
//   "reminders"  each at the time of its notifications in Google Calendar,
//                once if several are due. One that is over an hour late (the
//                computer slept) is left out, unless the event is that near
//   "all"        `minutes` before each one, but for those of a whole day
// The key has the start in it, so an event that is moved is told of again.
function calendarNotices(events, now, told, mode, minutes) {
    const minute = 60000, hour = 60 * minute
    const found = []
    for (const event of mode === "never" ? [] : events) {
        const start = event.allDay ? dayStart(event.first).getTime() : event.start
        const left = start - now
        // "At the time of the event" is told when it has just begun.
        if (left <= (mode === "all" ? 0 : -5 * minute))
            continue
        const before = mode === "reminders" ? event.remind : event.allDay || minutes <= 0 ? [] : [minutes]
        const keys = before.filter(value => left <= value * minute && (value * minute - left <= hour || left <= hour))
            .map(value => event.calendar + "/" + event.id + "@" + start + "-" + value)
            .filter(key => !told.includes(key))
        if (keys.length > 0)
            found.push({ event: event, keys: keys, start: start, minutes: Math.max(0, Math.ceil(left / minute)) })
    }
    return found.sort((a, b) => a.start - b.start)
}

// When an event is, for its notice: what is left, or the day if it is not today.
function calendarNoticeTime(event, now, tr, clock, shortDate) {
    const today = dayKey(new Date(now))
    const date = event.allDay ? dayStart(event.first) : new Date(event.start)
    const key = dayKey(date)
    const day = key === today ? tr("Today") : key === addDays(today, 1) ? tr("Tomorrow") : shortDate(date)
    if (event.allDay)
        return day
    const minutes = Math.ceil((event.start - now) / 60000)
    if (minutes <= 0)
        return tr("Now")
    if (minutes < 60)
        return tr("In %1 min", minutes)
    return key === today ? tr("In %1", formatDuration(minutes * 60)) : day + " " + clock(date)
}

// What the notice of an event says; `when` is calendarNoticeTime's. With the
// screen shared others read it too: neither its title nor its place.
function eventNotice(event, when, shared, tr) {
    if (shared)
        return { title: tr("Upcoming event"), detail: when }
    const place = shortPlace(event.place)
    return { title: event.title || tr("Untitled"), detail: when + (place !== "" ? " · " + place : "") }
}

function calendarLink(url) {
    return /^https:\/\/(meet\.google\.com\/|calendar\.google\.com\/|www\.google\.com\/calendar\/)/.test(String(url || "")) ? url : ""
}

function calendarNotice(account, signingIn, loaded, calendars, tr) {
    if (signingIn) return { text: tr("Waiting for browser sign-in"), action: "", label: "" }
    if (account.state === "nokeyring") return { text: tr("Secret Service is unavailable"), action: "", label: "" }
    if (!account.configured) return { text: tr("Connect your Google Calendar"), action: "login", label: tr("Connect") }
    if (account.state === "locked") return { text: tr("Keyring is locked"), action: "unlock", label: tr("Unlock") }
    if (account.state === "expired") return { text: tr("Sign in again to continue"), action: "login", label: tr("Sign in") }
    if (account.state === "signedout") return { text: tr("Sign in to Google Calendar"), action: "login", label: tr("Sign in") }
    if (account.state === "offline") return loaded ? null : { text: tr("Offline"), action: "sync", label: tr("Sync now") }
    if (account.state === "error") {
        const text = account.reason === "apidisabled" ? tr("Enable the Google Calendar API")
            : account.reason === "scope" ? tr("Calendar access is missing")
            : account.reason === "client" ? tr("Check the Google client setup") : tr("Calendar could not be loaded")
        return { text: text, action: account.reason === "scope" ? "login" : "", label: account.reason === "scope" ? tr("Sign in") : "" }
    }
    if (loaded && calendars.some(calendar => !calendar.loaded))
        return { text: tr("Some calendars could not be loaded"), action: "sync", label: tr("Sync now") }
    if (!loaded && account.state !== "ok") return { text: tr("Calendar is not loaded"), action: "", label: "" }
    return null
}

// A line of gcal.py → { state, reason, syncedAt }, with 0 when there is no
// cache; null if it is no such line.
function parseCalendarAnswer(line) {
    let answer
    try {
        answer = JSON.parse(line)
    } catch (error) {
        return null
    }
    const states = ["unset", "signedout", "ok", "offline", "expired", "locked", "nokeyring", "error"]
    if (!states.includes(answer?.state))
        return null
    return { state: answer.state, reason: typeof answer.reason === "string" ? answer.reason : "",
        syncedAt: Number.isFinite(answer.syncedAt) ? answer.syncedAt : 0 }
}

// What is known of the account, { state, reason, syncedAt, configured,
// connected }, after gcal.py answered `answer` to `command`. An answer that
// says nothing of the client or the session leaves them as they were; at the
// first one, a cache tells there was a session.
function calendarAfter(known, command, answer) {
    const { state, reason, syncedAt } = answer
    // `status` does not ask Google: it knows nothing of a session that ended,
    // unless someone signed in meanwhile.
    if (command === "status" && state === "ok" && known.state === "expired" && syncedAt <= known.syncedAt)
        return known
    const assumed = known.state === "" && syncedAt > 0
    let configured = known.configured || assumed
    let connected = known.connected || assumed
    if (state === "unset")
        configured = false
    else if (state !== "nokeyring" && state !== "error")
        configured = true
    if (state === "ok" || (state === "offline" && command === "sync"))
        connected = true
    else if (["unset", "signedout", "expired"].includes(state))
        connected = false
    return { state: state, reason: reason, syncedAt: syncedAt, configured: configured, connected: connected }
}

// Whether to sync by itself: data over 5 minutes old as the panel opens, or
// over 6 hours at any time, then not within 30 minutes of a failure. All in
// milliseconds, 0 for never; a moment still to come (the clock was set back)
// tells nothing.
function calendarDue(syncedAt, failedAt, now, opening) {
    const age = moment => moment > 0 && moment <= now ? now - moment : Infinity
    const minute = 60000
    return opening ? age(syncedAt) > 5 * minute
        : age(syncedAt) > 360 * minute && age(failedAt) > 30 * minute
}
