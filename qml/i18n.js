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
    "Earbuds": "Auriculares",

    // ── Control centre and its pages ────────────────────────────────────────
    "Sound output": "Salida de sonido",
    "Privacy": "Privacidad",
    "Nothing uses the microphone or the screen": "Nada usa el micrófono ni la pantalla",
    "Stop charging at %1%": "Parar la carga al %1 %",
    "Up to %1%": "Hasta %1 %",
    "Charged to its limit": "Cargada hasta su límite",
    "Health %1%": "Salud %1 %",
    "%1 W": "%1 W",
    "It will go down once unplugged": "Bajará cuando lo desenchufes",
    "Control centre": "Centro de control",
    "Other Bluetooth devices": "Otros dispositivos Bluetooth",
    "Listening": "Escuchando",
    "In %1 min": "En %1 min",
    "ends %1": "fin %1",
    "Paused": "En pausa",
    "In %1": "En %1",
    "Highlight %1": "Destacar %1",
    "Click a calendar to highlight its days. Right-click a day to give it a colour.": "Pulsa un calendario para destacar sus días. Clic derecho en un día para darle un color.",
    "Now": "Ahora",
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
    "Power saver": "Ahorro",
    "Balanced": "Equilibrado",
    "Performance": "Rendimiento",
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
    "Timer · min": "Temporizador · min",
    "dddd, d MMMM": "dddd, d 'de' MMMM",
    "ddd, d MMMM": "ddd, d 'de' MMMM",
    "Agenda": "Agenda",
    "Event": "Evento",
    "Back to the agenda": "Volver a la agenda",
    "Tomorrow": "Mañana",
    "Nothing planned": "Sin eventos",
    "Some calendars could not be loaded": "No se pudieron cargar algunos calendarios",
    "Not loaded": "Sin cargar",
    "Untitled": "Sin título",
    "Connect your Google Calendar": "Conecta tu Google Calendar",
    "Waiting for browser sign-in": "Esperando al navegador",
    "Secret Service is unavailable": "El llavero no está disponible",
    "Keyring is locked": "El llavero está bloqueado",
    "Unlock": "Desbloquear",
    "Sign in again to continue": "Vuelve a iniciar sesión",
    "Sign in to Google Calendar": "Inicia sesión en Google Calendar",
    "Calendar is not loaded": "El calendario no está cargado",
    "Enable the Google Calendar API": "Activa la API de Google Calendar",
    "Calendar access is missing": "Falta permiso para el calendario",
    "Check the Google client setup": "Revisa la configuración del cliente",
    "Calendar could not be loaded": "No se pudo cargar el calendario",
    "Sign in": "Iniciar sesión",
    "Synced %1": "Sincronizado %1",
    "Synced just now": "Sincronizado ahora",
    "Not synced yet": "Aún no sincronizado",
    "Offline · %1": "Sin conexión · %1",
    "Offline": "Sin conexión",
    "Syncing…": "Sincronizando…",
    "Sync now": "Sincronizar",
    "Join": "Unirse",
    "Join the video call": "Unirse a la videollamada",
    "Open in Google": "Abrir en Google",
    "Main calendar": "Calendario principal",
    "Google Calendar account": "Cuenta de Google Calendar",

    // ── Music, calendar, timer and notices ──────────────────────────────────
    "Add %1 min": "Añadir %1 min",
    "Resume the timer": "Reanudar el temporizador",
    "Pause the timer": "Pausar el temporizador",
    "Cancel the timer": "Cancelar el temporizador",
    "Today": "Hoy",
    "Back to this month": "Volver al mes actual",
    "Previous month": "Mes anterior",
    "Next month": "Mes siguiente",
    "All day": "Todo el día",
    "From %1": "Desde %1",
    "Until %1": "Hasta %1",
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
    "Plugged in": "Enchufada",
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
