.pragma library

// The interface's languages. English is the source text, written where it is
// used: `shell.tr("Disconnect")`, `shell.tr("%1 min left", minutes)`. Every
// other language maps from it; what is missing stays in English.

var languages = ["en", "es"]

var es = {
    // ── Earbuds ─────────────────────────────────────────────────────────────
    "Headphones": "Auriculares",
    "Speaker": "Altavoz",
    "Earbuds": "Auriculares",
    "In your ears": "Puestos",
    "Only the left one on": "Solo el izquierdo puesto",
    "Only the right one on": "Solo el derecho puesto",
    "Charging in the case": "Cargando en la caja",
    "In the case": "En la caja",
    "Not worn": "Sin poner",
    "Connected": "Conectado",
    "L %1 · R %2": "I %1 · D %2",
    "%1 min ago": "hace %1 min",
    "%1 h ago": "hace %1 h",
    "%1 d ago": "hace %1 d",
    "Other Bluetooth devices": "Otros dispositivos Bluetooth",
    "Disconnect": "Desconectar",
    "%1 · charge them soon": "%1 · cárgalos pronto",
    "%1 · battery low": "%1 · batería baja",
    "Battery": "Batería",
    "Left": "Izquierdo",
    "Right": "Derecho",
    "Case": "Caja",
    "Case · open it to see": "Caja · ábrela para verla",
    "Case · %1": "Caja · %1",
    "Cancelling": "Cancelación",
    "Normal": "Normal",
    "Ambient": "Ambiente",

    // ── Control centre and its pages ────────────────────────────────────────

    // ── Music, calendar, timer and notices ──────────────────────────────────

    // ── System, settings and errors ─────────────────────────────────────────

}

var tables = { es: es }

// "auto" follows the system's locale ("es_ES"); anything unknown is English.
function resolve(choice, locale) {
    const wanted = choice && choice !== "auto" ? choice : String(locale || "").slice(0, 2).toLowerCase()
    return languages.indexOf(wanted) >= 0 ? wanted : "en"
}

// `text` in `language`, with %1, %2… replaced by `args`.
function translate(language, text, args) {
    const table = tables[language]
    const found = table && table[text] !== undefined ? table[text] : text
    return (args || []).reduce((result, value, index) => result.split("%" + (index + 1)).join(String(value)), found)
}
