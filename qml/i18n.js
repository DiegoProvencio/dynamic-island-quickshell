.pragma library

// The interface's languages. English is the source text, written where it is
// used: `shell.tr("Disconnect")`, `shell.tr("%1 min left", minutes)`. Every
// other language maps from it; what is missing stays in English.

var languages = ["en", "es"]

var es = {
    // ── Earbuds ─────────────────────────────────────────────────────────────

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
