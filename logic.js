.pragma library

// Pure helpers used by EarbudIsland.qml: no QML objects, no state, so they
// can be tested on their own (tests/qml/tst_logic.qml).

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

// `hyprctl clients -j` → { workspaceId: [{ name, count }] }, null if invalid.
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
            list.push({ name: name, count: 1 })
    }
    return apps
}

// `hyprctl layers -j` → vertical centre of Waybar's bar, looking at this
// monitor first; null if invalid or there is no bar.
function barCenterFromLayers(json, ownScreen) {
    let monitors
    try {
        monitors = JSON.parse(json)
    } catch (error) {
        return null
    }
    if (!monitors)
        return null
    const names = Object.keys(monitors).sort((a, b) => (b === ownScreen) - (a === ownScreen))
    for (const name of names) {
        const levels = monitors[name].levels || {}
        for (const level in levels) {
            for (const layer of levels[level]) {
                if (layer.namespace === "waybar" && layer.y < 200 && layer.h > 0 && layer.h < 200)
                    return layer.y + layer.h / 2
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

// playerctl's loop status after `mode` in the repeat button's cycle.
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
