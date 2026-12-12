.pragma library

// The interface's languages. English is the source text, written where it is
// used: `shell.tr("Disconnect")`, `shell.tr("%1 min left", minutes)`. Every
// other language maps from it; what is missing stays in English.

var languages = ["en", "es"]

var es = {
    // ── Earbuds ─────────────────────────────────────────────────────────────
    "Headphones": "Auriculares",
    "Speaker": "Altavoz",
    "In your ears": "Puestos",
    "Only the left one on": "Solo el izquierdo puesto",
    "Only the right one on": "Solo el derecho puesto",
    "Charging in the case": "Cargando en la caja",
    "In the case": "En la caja",
    "Not worn": "Sin poner",
    "L %1 · R %2": "I %1 · D %2",
    "%1 min ago": "hace %1 min",
    "%1 h ago": "hace %1 h",
    "%1 d ago": "hace %1 d",
    "Other Bluetooth devices": "Otros dispositivos Bluetooth",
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
    "Left %1% · right %2%": "Izquierdo %1 % · derecho %2 %",
    "Earbuds almost empty": "Auriculares casi sin batería",
    "Earbuds running low": "Auriculares con poca batería",
    "Earbuds": "Auriculares",

    // ── Control centre and its pages ────────────────────────────────────────
    "Sound output": "Salida de sonido",
    "No sound outputs": "No hay salidas de sonido",
    "On mute": "En silencio",
    "In use": "En uso",
    "Volume": "Volumen",
    "Other outputs": "Otras salidas",
    "%1%": "%1 %",
    "This computer has no Bluetooth": "Este equipo no tiene Bluetooth",
    "Bluetooth is off": "El Bluetooth está desactivado",
    "No paired devices": "No hay dispositivos emparejados",
    "Disconnect": "Desconectar",
    "Disconnecting…": "Desconectando…",
    "Other devices": "Otros dispositivos",
    "Paired devices": "Dispositivos emparejados",
    "Connecting…": "Conectando…",
    "Not connected": "Sin conectar",
    "Connected": "Conectado",
    "Connected · %1% battery": "Conectado · %1 % de batería",
    "Power": "Energía",
    "Power mode": "Modo de energía",
    "Power saver": "Ahorro",
    "Lasts longer": "Alarga la batería",
    "Balanced": "Equilibrado",
    "For every day": "Para el día a día",
    "Performance": "Rendimiento",
    "Uses more power": "Gasta más batería",
    "Back to the control centre": "Volver al centro de control",
    "Wi-Fi is blocked": "El Wi-Fi está bloqueado",
    "Wi-Fi is off": "El Wi-Fi está desactivado",
    "Looking for networks…": "Buscando redes…",
    "Weak signal": "Señal débil",
    "Fair signal": "Señal media",
    "Good signal": "Buena señal",
    "Other networks": "Otras redes",
    "Available networks": "Redes disponibles",
    "Could not connect": "No se pudo conectar",
    "Needs a login: set it up in settings": "Requiere usuario: configúrala en los ajustes",
    "Saved": "Guardada",
    "Password": "Contraseña",
    "Connect": "Conectar",
    "Connected · %1": "Conectada · %1",
    "Password for %1": "Contraseña de %1",
    "Open the calendar": "Abrir el calendario",
    "Battery and power": "Batería y energía",
    "Open the player": "Abrir el reproductor",
    "Blocked": "Bloqueado",
    "Off": "Desactivado",
    "No network": "Sin conexión",
    "Unavailable": "No disponible",
    "Do not disturb": "No molestar",
    "Night light": "Luz nocturna",
    "Caffeine": "Cafeína",
    "Muted": "Silenciado",
    "Microphone": "Micrófono",
    "Choose the sound output": "Elegir la salida de sonido",
    "Brightness": "Brillo",
    "Timer": "Temporizador",
    "dddd, d MMMM": "dddd, d 'de' MMMM",

    // ── Music, calendar, timer and notices ──────────────────────────────────
    "Add five minutes": "Añadir cinco minutos",
    "Resume the timer": "Reanudar el temporizador",
    "Pause the timer": "Pausar el temporizador",
    "Cancel the timer": "Cancelar el temporizador",
    "Today": "Hoy",
    "Back to this month": "Volver al mes actual",
    "Previous month": "Mes anterior",
    "Next month": "Mes siguiente",
    "Control centre": "Centro de control",
    "%1 minute timer": "Temporizador de %1 minutos",
    "Pause": "Pausar",
    "Play": "Reproducir",
    "Back to the player": "Volver al reproductor",
    "Looking for the lyrics…": "Buscando la letra…",
    "No synced lyrics for this song": "No hay letra sincronizada para esta canción",
    "Five more minutes": "Cinco minutos más",
    "Now playing": "Reproduciendo",
    "Unknown artist": "Artista desconocido",
    "Position": "Posición",
    "Shuffle": "Reproducción aleatoria",
    "Previous track": "Canción anterior",
    "Next track": "Canción siguiente",
    "Repeat": "Repetir",
    "Show the whole lyrics": "Ver letra completa",
    "Unmute": "Activar el sonido",
    "Mute": "Silenciar",

    // ── System, settings and errors ─────────────────────────────────────────
    "On battery": "Con batería",
    "Charging": "Cargando",
    "Microphone in use": "Micrófono en uso",
    "Screen being shared": "Pantalla compartida",
    "Workspace %1, empty": "Espacio %1, vacío",
    "Workspace %1: %2": "Espacio %1: %2",
    "%1 devices": "%1 dispositivos",
    "Fully charged": "Cargada",
    "Plugged in": "Conectada",
    "Full in %1": "Llena en %1",
    "%1 left": "Quedan %1",
    "An app": "Una aplicación",
    "Display": "Pantalla",
    "Display %1": "Pantalla %1",
    "Wired headphones": "Auriculares con cable",
    "Speakers": "Altavoces",
    "%1 minutes": "%1 minutos",
    "1 minute": "1 minuto",
    "Battery almost empty": "Batería muy baja",
    "Low battery": "Batería baja",
    "%1% left": "Queda un %1 %",
    "Time's up": "Tiempo cumplido",

}

var tables = { es: es }

// "auto" follows the system's locale ("es_ES"); anything unknown is English.
function resolve(choice, locale) {
    const wanted = choice && choice !== "auto" ? choice : String(locale || "").slice(0, 2).toLowerCase()
    return languages.indexOf(wanted) >= 0 ? wanted : "en"
}

// The locale its dates are written in: the system's own if it is of that
// language, so "en_US" and "en_GB" keep their names.
function localeName(language, system) {
    if (language === "es")
        return "es_ES"
    return String(system || "").slice(0, 2) === language ? system : "en_GB"
}

// Initials of the days, Monday first.
var weekdays = {
    en: ["M", "T", "W", "T", "F", "S", "S"],
    es: ["L", "M", "X", "J", "V", "S", "D"]
}

// `text` in `language`, with %1, %2… replaced by `args`.
function translate(language, text, args) {
    const table = tables[language]
    const found = table && table[text] !== undefined ? table[text] : text
    return (args || []).reduce((result, value, index) => result.split("%" + (index + 1)).join(String(value)), found)
}
