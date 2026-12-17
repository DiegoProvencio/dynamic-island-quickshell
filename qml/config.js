.pragma library

// Settings of the island: defaults and validation of config.json. The file in
// the repository holds these same defaults; the user's own goes in
// ~/.config/island-shell/config.json and only needs the keys it changes.

var defaults = {
    language: "auto",
    idleClock: false,
    defaultView: "auto",
    use24h: "auto",
    hoverEffects: true,
    lyrics: true,
    osd: { volume: true, brightness: true, power: true, workspace: true },
    osdTimeoutMs: 1400,
    shape: "pill",
    theme: "tide",
    blur: true,
    glassOpacity: 0.85,
    coverAccent: true,
    batteryWarnings: true,
    privacy: true,
    earbudDetails: true,
    timerSound: true,
    eventNotice: 10,
    eventNotices: "reminders",
    overviewPreviews: true,
    wallpaper: "auto",
    nightTemperature: 4500,
    barScale: 1.15,
    barMode: true,
    monitor: "",
    workspaceLabels: "numbers",
    firstDayOfWeek: "auto",
    font: "",
    colorsCss: "",
    matugenConfig: "",
    autoFold: true,
    foldDelayMs: 1500,
    foldUntouchedMs: 3000
}

var ranges = {
    osdTimeoutMs: [300, 10000],
    glassOpacity: [0.2, 1],
    nightTemperature: [1000, 20000],
    barScale: [0.8, 1.6],
    foldDelayMs: [300, 60000],
    foldUntouchedMs: [300, 60000],
    eventNotice: [0, 60]
}

var shapes = ["pill", "notch"]
var defaultViews = ["auto", "clock", "workspaces"]
var themes = ["tide", "matugen"]
var languages = ["auto", "en", "es"]
var labelStyles = ["numbers", "kanji", "dots"]
var weekdays = ["auto", "monday", "sunday"]

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function booleanOr(value, fallback) {
    return value === true || value === false ? value : fallback
}

function oneOf(list, value, fallback) {
    return list.indexOf(value) >= 0 ? value : fallback
}

// A style by name, or the labels themselves: up to 20 short texts.
function labelsOr(value, fallback) {
    if (!Array.isArray(value))
        return oneOf(labelStyles, value, fallback)
    const labels = value.slice(0, 20).map(label => String(label ?? "").slice(0, 3))
    return labels.length > 0 ? labels : fallback
}

// A complete, valid configuration from anything: unknown keys are dropped,
// invalid values take the default and numbers are clamped to their range.
function sanitize(raw) {
    const source = isObject(raw) ? raw : {}
    const result = {}
    for (const key in defaults) {
        const fallback = defaults[key]
        const value = source[key]
        if (typeof fallback === "boolean") {
            result[key] = booleanOr(value, fallback)
        } else if (typeof fallback === "number") {
            const number = Number.isFinite(value)
                ? Math.max(ranges[key][0], Math.min(ranges[key][1], value)) : fallback
            result[key] = key === "nightTemperature" ? Math.round(number) : number
        } else if (typeof fallback === "string") {
            result[key] = typeof value === "string" ? value.trim() : fallback
        }
    }
    result.eventNotices = oneOf(["reminders", "all", "never"], source.eventNotices,
        source.eventNotice === 0 ? "never" : defaults.eventNotices)
    result.defaultView = oneOf(defaultViews, source.defaultView, defaults.defaultView)
    result.shape = oneOf(shapes, source.shape, defaults.shape)
    result.theme = oneOf(themes, source.theme, defaults.theme)
    result.language = oneOf(languages, source.language, defaults.language)
    result.firstDayOfWeek = oneOf(weekdays, source.firstDayOfWeek, defaults.firstDayOfWeek)
    result.use24h = booleanOr(source.use24h, defaults.use24h)
    result.workspaceLabels = labelsOr(source.workspaceLabels, defaults.workspaceLabels)
    const osd = isObject(source.osd) ? source.osd : {}
    result.osd = {}
    for (const kind in defaults.osd)
        result.osd[kind] = booleanOr(osd[kind], defaults.osd[kind])
    // Only what its keys do (see OsdController).
    if (osd.brightness === "keys")
        result.osd.brightness = "keys"
    return result
}

// The repository's file with the user's own on top, key by key; also inside
// `osd`, so the user's can name a single one.
function layer(base, user) {
    const below = isObject(base) ? base : {}
    const above = isObject(user) ? user : {}
    const result = Object.assign({}, below, above)
    if (above.eventNotice === 0 && !Object.prototype.hasOwnProperty.call(above, "eventNotices"))
        result.eventNotices = "never"
    if (isObject(below.osd) && isObject(above.osd))
        result.osd = Object.assign({}, below.osd, above.osd)
    return result
}

// "~/x" and "$HOME/x" as a full path; "" stays empty.
function expandPath(path, home) {
    return String(path || "").replace(/^(~|\$HOME)(?=\/|$)/, home)
}

// Where another program keeps `path`: under $XDG_CONFIG_HOME, or ~/.config.
function configPath(configHome, home, path) {
    return (configHome || home + "/.config") + "/" + path
}

// The values of the file with the runtime overrides on top.
function merge(fileValues, overrides) {
    const merged = Object.assign({}, fileValues, overrides)
    if (overrides?.eventNotice === 0 && !Object.prototype.hasOwnProperty.call(overrides, "eventNotices"))
        merged.eventNotices = "never"
    return sanitize(merged)
}
