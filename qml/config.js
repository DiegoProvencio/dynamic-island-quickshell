.pragma library

// Settings of the island: defaults and validation of config.json.

var defaults = {
    language: "auto",
    idleClock: false,
    use24h: true,
    hoverEffects: true,
    lyrics: true,
    osd: { volume: true, brightness: true, power: true, workspace: true },
    osdTimeoutMs: 1400,
    theme: "tide",
    blur: true,
    glassOpacity: 0.85,
    coverAccent: true,
    batteryWarnings: true,
    privacy: true,
    earbudDetails: true,
    timerSound: true,
    nightTemperature: 4500,
    barScale: 1.15,
    barMode: false,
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
    foldUntouchedMs: [300, 60000]
}

var themes = ["tide", "matugen"]
var languages = ["auto", "en", "es"]

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function booleanOr(value, fallback) {
    return value === true || value === false ? value : fallback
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
        }
    }
    result.theme = themes.indexOf(source.theme) >= 0 ? source.theme : defaults.theme
    result.language = languages.indexOf(source.language) >= 0 ? source.language : defaults.language
    const osd = isObject(source.osd) ? source.osd : {}
    result.osd = {}
    for (const kind in defaults.osd)
        result.osd[kind] = booleanOr(osd[kind], defaults.osd[kind])
    return result
}

// The values of the file with the runtime overrides on top.
function merge(fileValues, overrides) {
    return sanitize(Object.assign({}, fileValues, overrides))
}
