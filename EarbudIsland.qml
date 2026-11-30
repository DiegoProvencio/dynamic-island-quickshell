pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import Qt5Compat.GraphicalEffects

Scope {
    id: root

    property string deviceName: ""
    property string battery: ""
    property string deviceAddress: ""
    property string trackTitle: ""
    property string trackArtist: ""
    property string albumArtUrl: ""
    property string coverColorUrl: ""
    property color themeSurface: "#141318"
    property color themeSurfaceLow: "#0f0d13"
    property color themeOnSurface: "#e6e1e9"
    property color themeOnSurfaceVariant: "#c9c4d0"
    property color themePrimary: "#cabeff"
    property color themeSecondary: "#c9c3dc"
    property color themeTertiary: "#edb8cc"
    property color themeError: "#ffb4ab"
    property color themeOutline: "#48454e"
    property color trackPrimary: "#cabeff"
    property color trackSecondary: "#c9c3dc"
    property color trackTertiary: "#edb8cc"
    property color nextTrackPrimary: "#cabeff"
    property color nextTrackSecondary: "#c9c3dc"
    property color nextTrackTertiary: "#edb8cc"
    property real trackGradientProgress: 0
    property real detailsBaseOpacity: 0
    property bool hasTrackPalette: false
    property real trackPosition: 0
    property real trackLength: 0
    property var cavaLevels: []
    property real swipeOffset: 0
    property real swipeDirection: 0
    property bool swipeGestureActive: false
    property var pendingTrackSteps: []
    property int trackChangeGeneration: 0
    property int metadataRequestGeneration: 0
    property int displayedTrackGeneration: 0
    property int trackPaletteGeneration: 0
    property int trackTransitionGeneration: 0
    property int swipeRequestGeneration: 0
    property int trackTransitionSwipeGeneration: 0
    property double metadataWaitStartedAt: 0
    property bool shown: false
    property bool firstPoll: true
    property bool musicPlaying: false
    property bool mediaAvailable: false
    property bool connectionNotice: false
    property bool manualRequested: false
    property bool pinnedOpen: false
    property bool expanded: false
    property bool waitingForTrackMetadata: false
    property bool disconnecting: false
    readonly property string uiFont: "Inter"

    // ── User configuration (config.json, hot-reloaded) ─────────────────────
    readonly property var defaultConfig: ({
        idleClock: false,
        use24h: true,
        hoverEffects: true,
        lyrics: true,
        osd: { volume: true, brightness: true, power: true },
        osdTimeoutMs: 1400,
        theme: "tide",
        blur: true,
        glassOpacity: 0.6
    })
    property var config: defaultConfig
    readonly property bool idleClockEnabled: config.idleClock === true

    // ── Theme ───────────────────────────────────────────────────────────────
    // "tide": graphite glass with compositor blur, white content and violet
    // accents (after Tide Island). "matugen": wallpaper palette + cover tint.
    readonly property bool tideTheme: config.theme !== "matugen"
    readonly property bool glassBlur: tideTheme && config.blur !== false
    readonly property real glassOpacity: glassBlur
        ? Math.max(0.2, Math.min(1, Number(config.glassOpacity) || 0.6)) : 0.94
    readonly property color tidePanel: "#202125"
    readonly property color tideViolet: "#b56cff"
    readonly property color tideVioletPaused: "#5f4b72"
    property string systemCss: ""
    onTideThemeChanged: applySystemPalette(systemCss)
    property bool idleSuppressed: false

    // ── Which content the island shows. One place decides it. ──────────────
    readonly property bool hasDevice: deviceAddress.length > 0
    readonly property string mode: {
        // Connection and disconnection always show the earbuds, so the
        // battery notice and the katana cut are never replaced by the OSD,
        // the clock or the music pill.
        if (disconnecting || connectionNotice)
            return "device"
        if (expanded)
            return mediaAvailable ? "player" : "details"
        if (osdKind !== "")
            return "osd"
        if (musicPlaying)
            return "music"
        if ((manualRequested || pinnedOpen) && hasDevice)
            return "device"
        return "clock"
    }
    property bool hovered: false
    property bool previewingDisconnect: false
    property bool cutQueued: false

    // ── Clock ───────────────────────────────────────────────────────────────
    property date now: new Date()

    // ── OSD (volume, brightness, power) ─────────────────────────────────────
    property string osdKind: ""
    property real osdValue: 0
    property bool osdMuted: false
    property bool osdSummoned: false
    property bool osdArmed: false
    property real lastBrightness: -1
    property string backlightDevice: ""

    // ── Synced lyrics ───────────────────────────────────────────────────────
    property var lyricLines: []
    property bool lyricsSynced: false
    property int lyricIndex: -1
    property string lyricsKey: ""
    property string lyricsRequestKey: ""
    property double positionSampledAt: 0
    readonly property string currentLyric: lyricIndex >= 0 && lyricIndex < lyricLines.length
        ? lyricLines[lyricIndex].text : ""
    readonly property bool showLyrics: config.lyrics !== false && lyricsSynced && musicPlaying

    // Optimistic play/pause: the button flips immediately and holds until
    // playerctl confirms or the prediction times out.
    property var predictedPlaying: undefined
    readonly property bool displayPlaying: predictedPlaying !== undefined ? predictedPlaying : musicPlaying

    Behavior on themeSurface { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeSurfaceLow { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeOnSurface { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Behavior on themeOnSurfaceVariant { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Behavior on themePrimary { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeSecondary { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeTertiary { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeError { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on themeOutline { ColorAnimation { duration: 320; easing.type: Easing.OutCubic } }

    function summonIsland() {
        manualRequested = true
        hideTimer.restart()
        if (shown)
            playEntrance()
        else
            shown = true
    }

    function playEntrance() {
        island.disconnectEffect.reset()
        exitAnimation.stop()
        entranceAnimation.stop()
        morphAnimation.stop()
        trackSwipeAnimation.stop()
        trackEnterAnimation.stop()
        swipeReturnAnimation.stop()
        swipeGestureActive = false
        swipeRequestGeneration += 1
        swipeOffset = 0
        card.y = -88
        card.width = 62
        card.height = 66
        card.radius = 33
        card.opacity = 0
        detailsBaseOpacity = 0
        entranceAnimation.restart()
    }

    function playDisconnect() {
        if (disconnecting)
            return
        disconnecting = true
        expanded = false
        pinnedOpen = false
        osdKind = ""
        hideTimer.stop()
        pollTimer.stop()
        playbackTimer.stop()
        if (!shown) {
            shown = true
            return
        }
        if (entranceAnimation.running)
            return
        // Morph whatever is open back into the earbuds pill, then cut it.
        cutQueued = true
        morphAnimation.restart()
    }

    function previewConnection() {
        if (disconnecting)
            return
        if (deviceName === "")
            deviceName = "Auriculares"
        if (battery === "")
            battery = "76"
        connectionNotice = true
        expanded = false
        pinnedOpen = false
        if (shown)
            playEntrance()
        else
            shown = true
        hideTimer.restart()
    }

    function previewDisconnection() {
        if (disconnecting)
            return
        previewingDisconnect = true
        if (deviceName === "")
            deviceName = "Auriculares"
        expanded = false
        pinnedOpen = false
        playDisconnect()
    }

    function finishDisconnect() {
        card.opacity = 0
        detailsBaseOpacity = 0
        shown = false
        disconnecting = false
        if (!previewingDisconnect) {
            deviceAddress = ""
            battery = ""
        }
        previewingDisconnect = false
        connectionNotice = false
        pollTimer.restart()
        playbackTimer.restart()
        if (idleClockEnabled && !idleSuppressed)
            Qt.callLater(() => { if (!root.shown) root.shown = true })
    }

    function applyCardGeometry() {
        if (!entranceAnimation.running && !exitAnimation.running && !cutQueued)
            morphAnimation.restart()
    }

    function targetCardWidth() {
        const widths = {
            player: 488, details: 390, osd: 300,
            music: showLyrics ? 392 : 326, device: 296, clock: 132
        }
        const preferred = widths[mode] || 296
        const available = island.width > 24 ? island.width - 24 : preferred
        return Math.min(preferred, available)
    }

    function targetCardHeight() {
        const heights = { player: showLyrics ? 200 : 168, details: 164, osd: 46, music: 66, device: 66, clock: 42 }
        return heights[mode] || 66
    }

    function targetCardRadius() {
        return expanded ? 38 : targetCardHeight() / 2
    }

    function releaseIsland() {
        // With the idle clock enabled the island settles into the clock pill
        // instead of hiding; otherwise it hides as before.
        if (idleClockEnabled && !idleSuppressed && !disconnecting) {
            manualRequested = false
            connectionNotice = false
            pinnedOpen = false
            expanded = false
            if (!shown)
                shown = true
            else
                applyCardGeometry()
            return
        }
        shown = false
    }

    function showOsd(kind, value, muted) {
        if (!osdArmed || disconnecting || expanded)
            return
        if (!config.osd || config.osd[kind] === false)
            return
        osdKind = kind
        osdValue = Math.max(0, Math.min(1.5, value))
        osdMuted = muted === true
        osdTimer.interval = Number(config.osdTimeoutMs) || 1400
        osdTimer.restart()
        if (!shown) {
            osdSummoned = true
            shown = true
        }
    }

    function togglePlayback() {
        if (togglePlaybackProcess.running)
            return
        predictedPlaying = !displayPlaying
        predictionTimeout.restart()
        togglePlaybackProcess.running = true
    }

    function changeVolume(delta) {
        const sink = Pipewire.defaultAudioSink
        if (!sink || !sink.audio)
            return
        sink.audio.muted = false
        sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + delta))
    }

    function estimatedPosition() {
        if (!musicPlaying || positionSampledAt <= 0)
            return trackPosition
        return trackPosition + (Date.now() - positionSampledAt) / 1000
    }

    function parseLyrics(text) {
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
        lyricLines = parsed
        lyricsSynced = parsed.length > 0
        lyricIndex = -1
        updateLyricIndex()
    }

    function clearLyrics() {
        lyricLines = []
        lyricsSynced = false
        lyricIndex = -1
    }

    function updateLyricIndex() {
        if (!lyricsSynced)
            return
        // Show each line slightly early so it lands with the vocal.
        const position = estimatedPosition() + 0.25
        let low = 0
        let high = lyricLines.length - 1
        let found = -1
        while (low <= high) {
            const middle = (low + high) >> 1
            if (lyricLines[middle].time <= position) {
                found = middle
                low = middle + 1
            } else {
                high = middle - 1
            }
        }
        if (found !== lyricIndex)
            lyricIndex = found
    }

    function requestLyrics() {
        if (config.lyrics === false || trackTitle === "") {
            clearLyrics()
            lyricsKey = ""
            return
        }
        const key = trackArtist + "\u001f" + trackTitle
        if (key === lyricsKey)
            return
        lyricsKey = key
        clearLyrics()
        if (lyricsProcess.running) {
            lyricsRestart.restart()
            return
        }
        lyricsRequestKey = key
        lyricsProcess.command = ["python3", "-I", Quickshell.shellDir + "/lyrics.py",
            trackArtist, trackTitle, "", String(Math.round(trackLength))]
        lyricsProcess.running = true
    }

    function formatClock(date, withDate) {
        if (withDate)
            return Qt.formatDate(date, "ddd d MMM")
        return config.use24h === false
            ? Qt.formatTime(date, "h:mm ap")
            : Qt.formatTime(date, "HH:mm")
    }

    function playerCoverSize() {
        return Math.max(52, Math.min(96, (card.width - 36) * 0.21, card.height - 36))
    }

    function playerCavaWidth() {
        const contentWidth = card.width - 36
        const controlReserve = contentWidth - playerCoverSize() - 30 - 190
        return Math.max(44, Math.min(108, contentWidth * 0.24, controlReserve))
    }

    function expandIsland() {
        if (!shown) {
            // A short downward gesture reveals the compact, medium state.
            manualRequested = true
            pinnedOpen = false
            expanded = false
            shown = true
            hideTimer.restart()
            refreshPlayerState()
            return
        }
        pinnedOpen = true
        expanded = true
        hideTimer.stop()
        refreshPlayerState()
    }

    function expandFully() {
        manualRequested = false
        pinnedOpen = true
        expanded = true
        hideTimer.stop()
        if (!shown)
            shown = true
        refreshPlayerState()
    }

    function refreshPlayerState() {
        if (mediaAvailable) {
            refreshMetadata()
            if (!positionWatcher.running)
                positionWatcher.running = true
        }
        if (musicPlaying && !cavaProcess.running)
            cavaProcess.running = true
    }

    function collapseIsland() {
        if (expanded) {
            expanded = false
            pinnedOpen = false
            return
        }
        pinnedOpen = false
        manualRequested = false
        connectionNotice = false
        hideTimer.stop()
        releaseIsland()
    }

    function hideIsland() {
        pinnedOpen = false
        expanded = false
        manualRequested = false
        connectionNotice = false
        hideTimer.stop()
        // An explicit hide also dismisses the idle clock until the next event.
        idleSuppressed = idleClockEnabled
        shown = false
    }

    function updateSpectrum(frame) {
        const values = frame.trim().split(";").filter(value => value.length > 0).map(value => Number(value))
        cavaLevels = values
    }

    function colorFromCss(css, role, fallback) {
        const match = css.match(new RegExp("@define-color\\s+" + role + "\\s+(#[0-9a-fA-F]{6});"))
        return match ? match[1] : fallback
    }

    function applySystemPalette(css) {
        systemCss = css
        if (tideTheme) {
            themeSurface = "#26272b"
            themeSurfaceLow = tidePanel
            themeOnSurface = "#f5f5f7"
            themeOnSurfaceVariant = "#8e8e93"
            themePrimary = tideViolet
            themeSecondary = "#c58cff"
            themeTertiary = "#d9a8ff"
            themeError = "#ff453a"
            themeOutline = Qt.rgba(1, 1, 1, 0.15)
            trackPrimary = "#9f5cff"
            trackSecondary = tideViolet
            trackTertiary = "#d08cff"
            nextTrackPrimary = trackPrimary
            nextTrackSecondary = trackSecondary
            nextTrackTertiary = trackTertiary
            return
        }
        themeSurface = colorFromCss(css, "surface", themeSurface)
        themeSurfaceLow = colorFromCss(css, "surface_container_lowest", themeSurfaceLow)
        themeOnSurface = colorFromCss(css, "on_surface", themeOnSurface)
        themeOnSurfaceVariant = colorFromCss(css, "on_surface_variant", themeOnSurfaceVariant)
        themePrimary = colorFromCss(css, "primary", themePrimary)
        themeSecondary = colorFromCss(css, "secondary", themeSecondary)
        themeTertiary = colorFromCss(css, "tertiary", themeTertiary)
        themeError = colorFromCss(css, "error", themeError)
        themeOutline = colorFromCss(css, "outline_variant", themeOutline)
        if (!hasTrackPalette) {
            trackPrimary = themePrimary
            trackSecondary = themeSecondary
            trackTertiary = themeTertiary
        }
    }

    function interpolateColor(start, end, amount) {
        const t = Math.max(0, Math.min(1, amount))
        return Qt.rgba(
            start.r * (1 - t) + end.r * t,
            start.g * (1 - t) + end.g * t,
            start.b * (1 - t) + end.b * t,
            start.a * (1 - t) + end.a * t
        )
    }

    function blendTint(base, accent, amount) {
        return Qt.tint(base, Qt.rgba(accent.r, accent.g, accent.b, amount))
    }

    function batteryColor() {
        if (battery === "")
            return themeOnSurfaceVariant
        return batteryColorFor(Number(battery))
    }

    function batteryColorFor(level) {
        if (!Number.isFinite(level))
            return themeOnSurfaceVariant
        if (tideTheme) {
            // iOS-style system colours: red, amber, then green.
            const t = Math.max(0, Math.min(100, level)) / 100
            return t < 0.4
                ? interpolateColor("#ff453a", "#ffcc00", t / 0.4)
                : interpolateColor("#ffcc00", "#34c759", Math.min(1, (t - 0.4) / 0.3))
        }
        // Matugen has no success role. Keep full charge semantically green,
        // while deriving its brightness and saturation from the active theme.
        const saturation = Math.max(0.62, Math.min(0.82, themePrimary.hslSaturation))
        const lightness = Math.max(0.42, Math.min(0.56, themePrimary.hslLightness))
        const fullCharge = Qt.hsla(1 / 3, saturation, lightness, 1)
        return interpolateColor(themeError, fullCharge, Math.max(0, Math.min(100, level)) / 100)
    }

    function queueTrackChange(direction) {
        if (pendingTrackSteps.length >= 8)
            return
        trackChangeGeneration += 1
        const steps = pendingTrackSteps.slice()
        steps.push(direction)
        pendingTrackSteps = steps
        dispatchTrackChange()
    }

    function dispatchTrackChange() {
        if (trackChangeProcess.running || pendingTrackSteps.length === 0)
            return
        const steps = pendingTrackSteps.slice()
        const step = steps.shift()
        pendingTrackSteps = steps
        trackChangeProcess.command = ["playerctl", step > 0 ? "next" : "previous"]
        trackChangeProcess.running = true
    }

    function finishTrackChangeCommand() {
        if (pendingTrackSteps.length !== 0) {
            dispatchTrackChange()
            return
        }
        trackChangeRefreshTimer.restart()
    }

    function refreshMetadata() {
        if (trackChangeProcess.running || pendingTrackSteps.length !== 0 || metadataWatcher.running) {
            return
        }
        metadataRequestGeneration = trackChangeGeneration
        metadataWatcher.running = true
    }

    function applyTrackPalette(jsonText) {
        let palette
        try {
            palette = JSON.parse(jsonText)
        } catch (error) {
            return false
        }
        const colors = palette.colors || {}
        function role(name, fallback) {
            return colors[name]?.default?.color || fallback
        }
        // The Tide theme keeps its fixed violet accents; the palette run still
        // paces the swipe hand-off, so the transition itself is kept.
        const primary = tideTheme ? trackPrimary : role("primary", themePrimary)
        const secondary = tideTheme ? trackSecondary : role("secondary", themeSecondary)
        const tertiary = tideTheme ? trackTertiary : role("tertiary", themeTertiary)
        if (trackGradientAnimation.running) {
            trackPrimary = interpolateColor(trackPrimary, nextTrackPrimary, trackGradientProgress)
            trackSecondary = interpolateColor(trackSecondary, nextTrackSecondary, trackGradientProgress)
            trackTertiary = interpolateColor(trackTertiary, nextTrackTertiary, trackGradientProgress)
            trackGradientAnimation.stop()
            trackGradientProgress = 0
        }
        nextTrackPrimary = primary
        nextTrackSecondary = secondary
        nextTrackTertiary = tertiary
        trackTransitionGeneration = trackPaletteGeneration
        trackTransitionSwipeGeneration = swipeRequestGeneration
        trackGradientProgress = 0
        trackGradientAnimation.restart()
        return true
    }

    function finishTrackPaletteTransition() {
        trackPrimary = nextTrackPrimary
        trackSecondary = nextTrackSecondary
        trackTertiary = nextTrackTertiary
        hasTrackPalette = true
        trackGradientProgress = 0
        if (waitingForTrackMetadata
                && trackTransitionGeneration === trackPaletteGeneration
                && trackTransitionSwipeGeneration === swipeRequestGeneration
                && coverColorUrl === albumArtUrl
                && !trackPaletteProcess.running)
            beginTrackEntry()
    }

    function formatTime(seconds) {
        const safeSeconds = Math.max(0, Math.floor(Number(seconds) || 0))
        const minutes = Math.floor(safeSeconds / 60)
        const remainder = safeSeconds % 60
        return minutes + ":" + (remainder < 10 ? "0" : "") + remainder
    }

    function requestTrackPalette() {
        if (trackPaletteProcess.running)
            return
        trackPaletteGeneration += 1
        coverColorUrl = albumArtUrl
        trackPaletteProcess.running = true
    }

    onAlbumArtUrlChanged: requestTrackPalette()

    function seekToFraction(fraction) {
        if (trackLength <= 0 || seekProcess.running)
            return
        trackPosition = Math.max(0, Math.min(trackLength, fraction * trackLength))
        positionSampledAt = Date.now()
        updateLyricIndex()
        seekProcess.running = true
    }

    function beginTrackEntry() {
        waitingForTrackMetadata = false
        trackMetadataTimeout.stop()
        swipeOffset = -swipeDirection * card.width
        trackEnterAnimation.restart()
    }

    function startSwipe() {
        trackSwipeAnimation.stop()
        trackEnterAnimation.stop()
        swipeReturnAnimation.stop()
        swipeGestureActive = true
        swipeRequestGeneration += 1
        waitingForTrackMetadata = false
        trackMetadataTimeout.stop()
        swipeOffset = 0
    }

    function moveSwipeTo(offset) {
        if (!swipeGestureActive)
            return
        if (!musicPlaying || !shown) {
            swipeOffset = 0
            return
        }
        swipeReturnAnimation.stop()
        swipeOffset = Math.max(-card.width, Math.min(card.width, offset))
    }

    function finishSwipe(offset) {
        if (!swipeGestureActive)
            swipeRequestGeneration += 1
        swipeGestureActive = true
        moveSwipeTo(offset)
        swipeGestureActive = false
        if (!musicPlaying || Math.abs(swipeOffset) < 56) {
            swipeReturnAnimation.restart()
            return
        }
        swipeDirection = swipeOffset < 0 ? -1 : 1
        trackEnterAnimation.stop()
        trackSwipeAnimation.restart()
    }

    function cancelSwipe() {
        swipeGestureActive = false
        swipeRequestGeneration += 1
        waitingForTrackMetadata = false
        trackMetadataTimeout.stop()
        trackSwipeAnimation.stop()
        trackEnterAnimation.stop()
        swipeReturnAnimation.restart()
    }

    onModeChanged: {
        if (shown && !entranceAnimation.running && !exitAnimation.running && !disconnecting)
            applyCardGeometry()
    }

    onShowLyricsChanged: {
        if (shown && !entranceAnimation.running && !exitAnimation.running && !disconnecting)
            applyCardGeometry()
    }

    onIdleClockEnabledChanged: {
        if (idleClockEnabled && !shown)
            shown = true
        else if (!idleClockEnabled && shown && mode === "clock" && !manualRequested)
            shown = false
    }

    onTrackTitleChanged: lyricsDebounce.restart()
    onTrackArtistChanged: lyricsDebounce.restart()

    Component.onCompleted: {
        applySystemPalette(systemCss)
        if (idleClockEnabled)
            shown = true
    }

    onExpandedChanged: {
        if (shown && !entranceAnimation.running && !exitAnimation.running)
            applyCardGeometry()
    }

    onMusicPlayingChanged: {
        if (disconnecting)
            return
        if (musicPlaying) {
            hideTimer.stop()
            if (shown)
                applyCardGeometry()
            if (!shown)
                shown = true
            refreshMetadata()
            if (!cavaProcess.running)
                cavaProcess.running = true
            if (!positionWatcher.running)
                positionWatcher.running = true
        } else if (mediaAvailable && expanded) {
            hideTimer.stop()
            cavaProcess.running = false
            cavaLevels = []
        } else if (pinnedOpen) {
            hideTimer.stop()
            if (!shown)
                shown = true
            trackTitle = ""
            trackArtist = ""
            trackPosition = 0
            trackLength = 0
            cavaLevels = []
            albumArtUrl = ""
            cavaProcess.running = false
        } else if (manualRequested || connectionNotice) {
            hideTimer.restart()
            trackTitle = ""
            trackArtist = ""
            trackPosition = 0
            trackLength = 0
            cavaLevels = []
            albumArtUrl = ""
            cavaProcess.running = false
        } else {
            releaseIsland()
            trackTitle = ""
            trackArtist = ""
            trackPosition = 0
            trackLength = 0
            cavaLevels = []
            albumArtUrl = ""
            cavaProcess.running = false
        }
        if (shown && !expanded && !entranceAnimation.running && !exitAnimation.running)
            applyCardGeometry()
    }

    onMediaAvailableChanged: {
        if (mediaAvailable)
            refreshPlayerState()
        if (shown && !entranceAnimation.running && !exitAnimation.running)
            applyCardGeometry()
        if (!mediaAvailable && !musicPlaying) {
            trackTitle = ""
            trackArtist = ""
            trackPosition = 0
            trackLength = 0
            albumArtUrl = ""
            cavaLevels = []
            cavaProcess.running = false
            if (!pinnedOpen && !manualRequested && !connectionNotice)
                releaseIsland()
        }
    }

    IpcHandler {
        target: "island"
        function show() { root.summonIsland() }
        function expand() { root.expandIsland() }
        function expandFully() { root.expandFully() }
        function collapse() { root.collapseIsland() }
        function hide() { root.hideIsland() }
        function nextTrack() { root.queueTrackChange(1) }
        function previousTrack() { root.queueTrackChange(-1) }
        function togglePlayback() { root.togglePlayback() }
        function volumeUp() { root.changeVolume(0.05) }
        function volumeDown() { root.changeVolume(-0.05) }
        // Replay the connection notice or the katana cut without hardware.
        function previewConnect() { root.previewConnection() }
        function previewDisconnect() { root.previewDisconnection() }
        function toggleIdleClock() {
            const next = Object.assign({}, root.config)
            next.idleClock = !root.idleClockEnabled
            root.config = next
        }
        function swipeStart() { root.startSwipe() }
        function swipeTo(offset: int) { root.moveSwipeTo(offset) }
        function swipeFinish(offset: int) { root.finishSwipe(offset) }
        function swipeCancel() { root.cancelSwipe() }
    }

    onShownChanged: {
        if (shown) {
            idleSuppressed = false
            exitAnimation.stop()
            playEntrance()
        } else {
            if (disconnecting)
                return
            entranceAnimation.stop()
            morphAnimation.stop()
            exitAnimation.restart()
            trackSwipeAnimation.stop()
            trackEnterAnimation.stop()
            swipeReturnAnimation.stop()
            swipeGestureActive = false
            swipeRequestGeneration += 1
            waitingForTrackMetadata = false
            trackMetadataTimeout.stop()
            swipeOffset = 0
            expanded = false
            pinnedOpen = false
        }
    }

    Process {
        id: watcher
        command: root.firstPoll
            ? [Quickshell.shellDir + "/earbud-island-watch.sh", "--prime"]
            : [Quickshell.shellDir + "/earbud-island-watch.sh"]
        stdout: StdioCollector { id: output }
        onExited: {
            const initialScan = root.firstPoll
            const lines = output.text.trim().split("\n").filter(line => line.length > 0)
            const scanFailed = lines.includes("SCAN_ERROR")
            if (!scanFailed)
                root.firstPoll = false
            for (const line of lines) {
                const fields = line.split("\t")
                if (fields[0] === "SCAN_ERROR")
                    continue
                if (fields[0] === "DISCONNECTED") {
                    if (fields[1] === root.deviceAddress)
                        root.playDisconnect()
                    continue
                }
                root.deviceName = fields[0] || "Bluetooth audio"
                root.battery = fields[1] || ""
                root.deviceAddress = fields[2] || ""
                if (!initialScan && root.deviceAddress.length > 0) {
                    root.connectionNotice = true
                    if (root.shown)
                        root.playEntrance()
                    else
                        root.shown = true
                    hideTimer.restart()
                }
            }
            if (!root.disconnecting)
                pollTimer.start()
        }
    }

    Process {
        id: playbackWatcher
        command: ["playerctl", "-a", "status"]
        stdout: StdioCollector { id: playbackOutput }
        onExited: {
            const states = playbackOutput.text.trim().split(/\s+/)
            root.musicPlaying = states.includes("Playing")
            root.mediaAvailable = states.includes("Playing") || states.includes("Paused")
            if (root.predictedPlaying === root.musicPlaying)
                root.predictedPlaying = undefined
            playbackTimer.start()
        }
    }

    Process {
        id: metadataWatcher
        command: ["playerctl", "metadata", "--format", "{{title}}\u001f{{artist}}\u001f{{mpris:artUrl}}\u001f{{mpris:length}}"]
        stdout: StdioCollector { id: metadataOutput }
        onExited: {
            if (root.metadataRequestGeneration !== root.trackChangeGeneration
                    || trackChangeProcess.running || root.pendingTrackSteps.length !== 0) {
                if (!trackChangeProcess.running && root.pendingTrackSteps.length === 0)
                    trackChangeRefreshTimer.restart()
                return
            }
            const metadataText = metadataOutput.text.replace(/[\r\n]+$/, "")
            const fields = metadataText.split("\u001f")
            root.displayedTrackGeneration = root.metadataRequestGeneration
            root.trackTitle = fields[0] || ""
            root.trackArtist = fields[1] || ""
            root.albumArtUrl = fields[2] || ""
            root.trackLength = (Number(fields[3]) || 0) / 1000000
            if (root.waitingForTrackMetadata) {
                if (root.coverColorUrl === root.albumArtUrl && !trackPaletteProcess.running)
                    root.beginTrackEntry()
                else
                    trackMetadataTimeout.restart()
            }
            metadataTimer.start()
        }
    }

    FileView {
        id: matugenSystemPalette
        path: Quickshell.env("HOME") + "/.config/waybar/colors.css"
        watchChanges: true
        printErrors: false
        onLoaded: root.applySystemPalette(text())
        onFileChanged: reload()
    }

    Process {
        id: trackPaletteProcess
        command: [Quickshell.shellDir + "/matugen-palette.sh", root.coverColorUrl]
        stdout: StdioCollector { id: trackPaletteOutput }
        onExited: {
            if (root.coverColorUrl !== root.albumArtUrl) {
                root.requestTrackPalette()
                return
            }
            if (!root.applyTrackPalette(trackPaletteOutput.text.trim()) && root.waitingForTrackMetadata)
                trackMetadataTimeout.restart()
        }
    }

    Process {
        id: positionWatcher
        command: ["playerctl", "position"]
        stdout: StdioCollector { id: positionOutput }
        onExited: {
            const position = Number(positionOutput.text.trim())
            if (Number.isFinite(position)) {
                root.trackPosition = position
                root.positionSampledAt = Date.now()
                root.updateLyricIndex()
            }
        }
    }

    Process {
        id: seekProcess
        command: ["playerctl", "position", root.trackPosition.toString()]
    }

    Process {
        id: batteryWatcher
        command: ["bluetoothctl", "info", root.deviceAddress]
        stdout: StdioCollector { id: batteryOutput }
        onExited: {
            const info = batteryOutput.text
            const match = info.match(/Battery Percentage:.*\(([0-9]+)\)/)
                || info.match(/Battery Percentage:\s*([0-9]+)/)
            if (match)
                root.battery = match[1]
        }
    }

    Process {
        id: trackChangeProcess
        command: ["playerctl", "next"]
        onExited: root.finishTrackChangeCommand()
    }
    Process {
        id: togglePlaybackProcess
        command: ["playerctl", "play-pause"]
        onExited: if (!playbackWatcher.running) playbackWatcher.running = true
    }
    Process { id: volumeDownProcess; command: ["playerctl", "volume", "0.05-"] }
    Process { id: volumeUpProcess; command: ["playerctl", "volume", "0.05+"] }

    Process {
        id: cavaProcess
        command: ["cava", "-p", Quickshell.shellDir + "/cava.conf"]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root.updateSpectrum(data)
        }
    }

    Timer {
        id: pollTimer
        interval: 2500
        running: true
        repeat: false
        onTriggered: watcher.running = true
    }
    Timer {
        id: hideTimer
        interval: 4500
        onTriggered: {
            root.manualRequested = false
            root.connectionNotice = false
            if (!root.musicPlaying && !root.pinnedOpen && !root.hovered)
                root.releaseIsland()
        }
    }
    Timer {
        id: playbackTimer
        interval: 1500
        running: true
        repeat: false
        onTriggered: playbackWatcher.running = true
    }
    Timer {
        id: metadataTimer
        interval: 3000
        running: root.musicPlaying
        repeat: true
        onTriggered: {
            root.refreshMetadata()
        }
    }
    Timer {
        id: trackChangeRefreshTimer
        interval: 180
        repeat: false
        onTriggered: root.refreshMetadata()
    }
    Timer {
        id: positionTimer
        interval: 1000
        running: root.musicPlaying
        repeat: true
        onTriggered: {
            if (!positionWatcher.running)
                positionWatcher.running = true
        }
    }
    Timer {
        id: batteryTimer
        interval: 30000
        running: root.deviceAddress.length > 0
        repeat: true
        onTriggered: {
            if (!batteryWatcher.running)
                batteryWatcher.running = true
        }
    }
    Timer {
        id: trackMetadataTimeout
        interval: 1500
        repeat: false
        onTriggered: {
            if (!root.waitingForTrackMetadata)
                return
            if ((trackChangeProcess.running || root.pendingTrackSteps.length !== 0 || metadataWatcher.running || trackPaletteProcess.running)
                    && Date.now() - root.metadataWaitStartedAt < 9000) {
                restart()
                return
            }
            if (root.displayedTrackGeneration !== root.trackChangeGeneration) {
                root.trackTitle = ""
                root.trackArtist = ""
            }
            root.beginTrackEntry()
        }
    }

    NumberAnimation {
        id: swipeReturnAnimation
        target: root
        property: "swipeOffset"
        to: 0
        duration: 220
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: trackSwipeAnimation
        NumberAnimation {
            target: root
            property: "swipeOffset"
            to: root.swipeDirection * card.width
            duration: 180
            easing.type: Easing.InCubic
        }
        ScriptAction {
            script: {
                root.waitingForTrackMetadata = true
                root.metadataWaitStartedAt = Date.now()
                trackMetadataTimeout.restart()
                root.queueTrackChange(root.swipeDirection < 0 ? 1 : -1)
            }
        }
    }

    NumberAnimation {
        id: trackEnterAnimation
        target: root
        property: "swipeOffset"
        to: 0
        duration: 260
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: trackGradientAnimation
        target: root
        property: "trackGradientProgress"
        from: 0
        to: 1
        duration: 520
        easing.type: Easing.InOutCubic
        onFinished: root.finishTrackPaletteTransition()
    }

    ParallelAnimation {
        id: morphAnimation
        onFinished: {
            if (root.cutQueued) {
                root.cutQueued = false
                island.disconnectEffect.play()
            }
        }
        NumberAnimation { target: card; property: "width"; to: root.targetCardWidth(); duration: 460; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        NumberAnimation { target: card; property: "height"; to: root.targetCardHeight(); duration: 440; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
        NumberAnimation { target: card; property: "radius"; to: root.targetCardRadius(); duration: 340; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
        id: entranceAnimation
        NumberAnimation { target: card; property: "y"; from: -88; to: 8; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
        NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 180 }
        NumberAnimation { target: card; property: "width"; from: 62; to: root.targetCardWidth(); duration: 480; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        NumberAnimation { target: card; property: "height"; from: 66; to: root.targetCardHeight(); duration: 360; easing.type: Easing.OutCubic }
        NumberAnimation { target: card; property: "radius"; from: 33; to: root.targetCardRadius(); duration: 360; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: 100 }
            NumberAnimation { target: root; property: "detailsBaseOpacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
        }
        onFinished: if (root.disconnecting) island.disconnectEffect.play()
    }

    SequentialAnimation {
        id: exitAnimation
        ParallelAnimation {
            NumberAnimation { target: card; property: "width"; to: 62; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: card; property: "height"; to: 66; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: card; property: "radius"; to: 33; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "detailsBaseOpacity"; to: 0; duration: 150 }
        }
        ParallelAnimation {
            NumberAnimation { target: card; property: "y"; to: -88; duration: 260; easing.type: Easing.InCubic }
            NumberAnimation { target: card; property: "opacity"; to: 0; duration: 220 }
        }
    }

    FileView {
        id: configFile
        path: Quickshell.shellDir + "/config.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                const merged = Object.assign({}, root.defaultConfig, parsed)
                merged.osd = Object.assign({}, root.defaultConfig.osd, parsed.osd || {})
                root.config = merged
            } catch (error) {
                console.warn("island: config.json is not valid JSON; using defaults")
            }
        }
    }

    Timer {
        id: clockTimer
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const current = new Date()
            if (current.getMinutes() !== root.now.getMinutes() || current.getDate() !== root.now.getDate())
                root.now = current
        }
    }

    Timer {
        id: osdTimer
        interval: 1400
        onTriggered: {
            root.osdKind = ""
            if (root.osdSummoned) {
                root.osdSummoned = false
                if (!root.musicPlaying && !root.manualRequested && !root.connectionNotice
                        && !root.pinnedOpen && !root.hovered)
                    root.releaseIsland()
            }
        }
    }

    // Ignore the initial values and device switches so they do not flash an OSD.
    Timer {
        id: osdArmTimer
        interval: 2500
        running: true
        onTriggered: root.osdArmed = true
    }

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() {
            root.osdArmed = false
            osdArmTimer.restart()
        }
    }

    Connections {
        target: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
        function onVolumeChanged() {
            const audio = Pipewire.defaultAudioSink.audio
            root.showOsd("volume", audio.volume, audio.muted)
        }
        function onMutedChanged() {
            const audio = Pipewire.defaultAudioSink.audio
            root.showOsd("volume", audio.volume, audio.muted)
        }
    }

    Process {
        id: backlightFinder
        running: true
        command: ["sh", "-c", "ls /sys/class/backlight 2>/dev/null | head -n 1"]
        stdout: StdioCollector {
            onStreamFinished: root.backlightDevice = text.trim()
        }
    }

    FileView {
        id: maxBrightnessFile
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/max_brightness" : ""
        printErrors: false
    }

    FileView {
        id: brightnessFile
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/brightness" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const maximum = Number(maxBrightnessFile.text()) || 0
            const value = Number(text())
            if (maximum <= 0 || !Number.isFinite(value))
                return
            const level = value / maximum
            if (root.lastBrightness >= 0 && Math.abs(level - root.lastBrightness) > 0.001)
                root.showOsd("brightness", level, false)
            root.lastBrightness = level
        }
    }

    Connections {
        target: UPower
        function onOnBatteryChanged() {
            const device = UPower.displayDevice
            root.showOsd("power", device && device.ready ? device.percentage : 0, false)
        }
    }

    Timer {
        id: predictionTimeout
        interval: 1500
        onTriggered: root.predictedPlaying = undefined
    }

    Timer {
        id: lyricsDebounce
        interval: 400
        onTriggered: root.requestLyrics()
    }

    Timer {
        id: lyricsRestart
        interval: 300
        onTriggered: {
            root.lyricsKey = ""
            root.requestLyrics()
        }
    }

    Timer {
        id: lyricTicker
        interval: 150
        repeat: true
        running: root.lyricsSynced && root.musicPlaying && root.shown
        onTriggered: root.updateLyricIndex()
    }

    Process {
        id: lyricsProcess
        stdout: StdioCollector { id: lyricsOutput }
        onExited: {
            if (root.lyricsRequestKey !== root.lyricsKey) {
                lyricsRestart.restart()
                return
            }
            root.parseLyrics(lyricsOutput.text)
        }
    }

    PanelWindow {
        id: island
        property alias disconnectEffect: disconnectEffect
        anchors { top: true; left: true; right: true }
        implicitWidth: 520
        implicitHeight: 250
        color: "transparent"
        // Keep the layer surface alive for the whole transition. In particular,
        // do not let a transient opacity value unmap the surface mid-exit.
        visible: root.shown || entranceAnimation.running || exitAnimation.running
            || island.disconnectEffect.active || card.opacity > 0
        onWidthChanged: {
            if (root.shown && !entranceAnimation.running && !exitAnimation.running)
                root.applyCardGeometry()
        }
        mask: Region { item: card; radius: card.radius }
        exclusiveZone: 0

        // Compositor blur behind the glass, kept one pixel inside the outline
        // and following the hover scale. It is dropped while the card is off
        // screen or shattering, so no stray blurred rectangle is left behind.
        readonly property bool blurActive: root.glassBlur && card.opacity > 0.02
            && card.y + card.height > 4 && !disconnectEffect.active
        BackgroundEffect.blurRegion: blurActive ? glassBlurRegion : null

        readonly property Region glassBlurRegions: Region {
            id: glassBlurRegion
            readonly property real visualWidth: card.width * card.scale
            readonly property real visualHeight: card.height * card.scale
            x: Math.ceil(card.x + (card.width - visualWidth) / 2 + 1)
            y: Math.ceil(card.y + (card.height - visualHeight) / 2 + 1)
            width: Math.max(0, Math.floor(visualWidth - 2))
            height: Math.max(0, Math.floor(visualHeight - 2))
            radius: Math.max(0, Math.floor(card.radius * card.scale - 1))

            Region {
                intersection: Intersection.Intersect
                width: island.width
                height: island.height
            }
        }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "earbud-island"

        // Soft drop shadow: a wide ambient haze plus a tighter contact shadow.
        Item {
            id: cardShadow
            x: card.x
            y: card.y
            width: card.width
            height: card.height
            // A shadow would show through translucent glass, so only the opaque
            // Matugen surface casts one.
            opacity: island.disconnectEffect.active || root.glassOpacity < 0.9 ? 0 : card.opacity * card.opacity
            visible: opacity > 0.01
            scale: card.scale

            RectangularGlow {
                x: 0; y: 10
                width: parent.width; height: parent.height
                glowRadius: 22
                spread: 0
                cornerRadius: card.radius + glowRadius
                color: Qt.rgba(0, 0, 0, 0.34)
            }
            RectangularGlow {
                x: 0; y: 3
                width: parent.width; height: parent.height
                glowRadius: 6
                spread: 0.1
                cornerRadius: card.radius + glowRadius
                color: Qt.rgba(0, 0, 0, 0.42)
            }
        }

        Rectangle {
            id: card
            x: (parent.width - width) / 2
            y: -88
            width: 62
            height: 66
            radius: 33
            // The compositor blur cannot follow the flying shards, so the glass
            // turns nearly opaque while the cut plays.
            color: root.tideTheme
                ? Qt.rgba(root.tidePanel.r, root.tidePanel.g, root.tidePanel.b,
                    root.disconnecting ? Math.max(0.92, root.glassOpacity) : root.glassOpacity)
                : root.themeSurfaceLow
            Behavior on color { ColorAnimation { duration: 160 } }
            opacity: 0
            clip: true
            antialiasing: true
            scale: root.hovered && !root.expanded && root.config.hoverEffects !== false ? 1.035 : 1
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }

            HoverHandler {
                onHoveredChanged: {
                    root.hovered = hovered
                    // Keep a summoned island open while the pointer rests on it.
                    if (hovered)
                        hideTimer.stop()
                    else if (root.manualRequested || root.connectionNotice)
                        hideTimer.restart()
                    else if (root.osdSummoned && !osdTimer.running)
                        osdTimer.restart()
                }
            }

            // Click to expand, right-click to fold, middle-click to play/pause,
            // scroll to change the volume. Buttons inside the player sit above
            // this area and keep their own clicks.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: root.expanded ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton)
                        root.collapseIsland()
                    else if (mouse.button === Qt.MiddleButton)
                        root.togglePlayback()
                    else if (!root.expanded && (root.mediaAvailable || root.hasDevice))
                        root.expandFully()
                }
                onWheel: (wheel) => {
                    if (wheel.angleDelta.y !== 0)
                        root.changeVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
                }
            }

            // Theme-tinted surface used while no media is available.
            TrackBackdrop {
                anchors.fill: parent
                radius: parent.radius
                opacity: root.mediaAvailable || root.tideTheme ? 0 : 0.55
                visible: opacity > 0
                surface: root.themeSurface
                surfaceLow: root.themeSurfaceLow
                primary: root.themePrimary
                secondary: root.themeSecondary
                tertiary: root.themeTertiary
                Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            }

            TrackBackdrop {
                id: coverBackdrop
                anchors.fill: parent
                radius: parent.radius
                visible: root.mediaAvailable && !root.tideTheme
                opacity: 1 - root.trackGradientProgress
                surface: root.themeSurface
                surfaceLow: root.themeSurfaceLow
                primary: root.trackPrimary
                secondary: root.trackSecondary
                tertiary: root.trackTertiary
            }

            TrackBackdrop {
                id: nextCoverBackdrop
                anchors.fill: parent
                radius: parent.radius
                visible: root.mediaAvailable && !root.tideTheme
                opacity: root.trackGradientProgress
                surface: root.themeSurface
                surfaceLow: root.themeSurfaceLow
                primary: root.nextTrackPrimary
                secondary: root.nextTrackSecondary
                tertiary: root.nextTrackTertiary
            }

            // Glass sheen: a faint white lift at the top that settles into a
            // barely darker base, as on Tide Island's material.
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(0, parent.radius - 1)
                antialiasing: true
                visible: root.tideTheme
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.06) }
                    GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.012) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.05) }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                antialiasing: true
                visible: !root.tideTheme
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.07) }
                    GradientStop { position: 0.42; color: "transparent" }
                }
            }

            Item {
                id: viewport
                anchors.fill: parent
                clip: true

                Item {
                    id: roundedContentLayer
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: roundedViewportMask
                    }

                    Item {
                        id: details
                        x: root.swipeOffset
                        width: card.width
                        height: card.height
                        opacity: root.detailsBaseOpacity * Math.max(0, Math.min(1,
                            1 - Math.max(0, Math.abs(root.swipeOffset) - card.width * 0.72) / Math.max(1, card.width * 0.28)))

                        // ── Compact: clock (idle / manual without device) ──────
                        Item {
                            anchors.fill: parent
                            readonly property bool activeContent: root.mode === "clock"
                            visible: activeContent || opacity > 0
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            FadingText {
                                anchors.centerIn: parent
                                width: parent.width - 24
                                height: 18
                                text: root.formatClock(root.now, root.hovered)
                                color: root.themeOnSurface
                                fontFamily: root.uiFont
                                pixelSize: 14
                                weight: Font.DemiBold
                                tabular: true
                            }
                        }

                        // ── Compact: OSD (volume / brightness / power) ─────────
                        Item {
                            id: osdView
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 18
                            readonly property bool activeContent: root.mode === "osd"
                            readonly property bool isPower: root.osdKind === "power"
                            readonly property real shownValue: root.osdMuted ? 0 : Math.min(1, root.osdValue)
                            readonly property color accent: isPower
                                ? root.batteryColorFor(root.osdValue * 100)
                                : Qt.lighter(root.themePrimary, 1.05)
                            visible: activeContent || opacity > 0
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                            IslandIcon {
                                id: osdIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                size: 19
                                color: osdView.isPower ? osdView.accent : root.themeOnSurface
                                name: root.osdKind === "brightness" ? "brightness"
                                    : osdView.isPower ? "bolt"
                                    : root.osdMuted || root.osdValue <= 0.001 ? "volumeMute"
                                    : root.osdValue < 0.5 ? "volumeLow" : "volumeHigh"
                            }

                            Text {
                                anchors.left: osdIcon.right
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                visible: osdView.isPower
                                text: UPower.onBattery ? "Con batería" : "Cargando"
                                color: root.themeOnSurface
                                font.family: root.uiFont
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                id: osdTrack
                                visible: !osdView.isPower
                                anchors.left: osdIcon.right
                                anchors.leftMargin: 12
                                anchors.right: osdValueText.left
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                height: 6
                                radius: 3
                                antialiasing: true
                                color: Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.14)

                                Rectangle {
                                    width: Math.max(parent.height, parent.width * osdView.shownValue)
                                    height: parent.height
                                    radius: parent.radius
                                    antialiasing: true
                                    opacity: osdView.shownValue > 0 ? 1 : 0
                                    color: root.themeOnSurface
                                    gradient: root.tideTheme ? null : osdGradient
                                    Gradient {
                                        id: osdGradient
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: root.themePrimary }
                                        GradientStop { position: 1.0; color: Qt.lighter(root.themeTertiary, 1.05) }
                                    }
                                    Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                    Behavior on opacity { NumberAnimation { duration: 140 } }
                                }
                            }

                            Text {
                                id: osdValueText
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 38
                                horizontalAlignment: Text.AlignRight
                                text: root.osdMuted ? "Mudo" : Math.round(root.osdValue * 100) + "%"
                                color: root.themeOnSurface
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                font.features: { "tnum": 1 }
                            }
                        }

                        // ── Compact: device connected ──────────────────────────
                        Item {
                            id: connectionCompact
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 22
                            readonly property bool activeContent: root.mode === "device"
                            visible: activeContent || opacity > 0
                            enabled: activeContent
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            Rectangle {
                                id: compactChip
                                width: 38
                                height: 38
                                radius: 19
                                anchors.verticalCenter: parent.verticalCenter
                                antialiasing: true
                                color: Qt.rgba(root.batteryColor().r, root.batteryColor().g, root.batteryColor().b, 0.15)
                                border.width: 1
                                border.color: Qt.rgba(root.batteryColor().r, root.batteryColor().g, root.batteryColor().b, 0.22)

                                Image {
                                    id: compactEarbudIcon
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 22
                                    sourceSize: Qt.size(44, 44)
                                    source: Qt.resolvedUrl("earbuds.svg")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    visible: false
                                }
                                ColorOverlay {
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 22
                                    source: compactEarbudIcon
                                    color: root.batteryColor()
                                    antialiasing: true
                                }
                            }

                            Column {
                                anchors.left: compactChip.right
                                anchors.leftMargin: 11
                                anchors.right: compactBattery.left
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: root.deviceName || "Auriculares"
                                    color: root.themeOnSurface
                                    font.family: root.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Row {
                                    spacing: 5
                                    Rectangle {
                                        width: 5; height: 5; radius: 2.5
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: root.batteryColor()
                                    }
                                    Text {
                                        text: "Conectado"
                                        color: root.themeOnSurfaceVariant
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        opacity: 0.85
                                    }
                                }
                            }

                            Row {
                                id: compactBattery
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.battery === "" ? "—" : root.battery + "%"
                                    color: root.themeOnSurface
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    font.features: { "tnum": 1 }
                                }
                                BatteryGlyph {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 23
                                    height: 11.5
                                    level: root.battery === "" ? -1 : (Number(root.battery) || 0)
                                    fillColor: root.batteryColor()
                                    outlineColor: root.themeOnSurface
                                }
                            }
                        }

                        // ── Compact: now playing ───────────────────────────────
                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 52
                            spacing: 6
                            readonly property bool activeContent: root.mode === "music"
                            visible: activeContent || opacity > 0
                            enabled: activeContent
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            FadingText {
                                width: parent.width
                                height: 17
                                text: root.showLyrics && root.currentLyric !== "" ? root.currentLyric : (root.trackTitle || "Reproduciendo")
                                color: root.themeOnSurface
                                fontFamily: root.uiFont
                                pixelSize: 13
                                weight: Font.DemiBold
                            }

                            SpectrumBars {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 150
                                height: 18
                                levels: root.cavaLevels
                                barCount: 22
                                gap: 3
                                maxHeight: 18
                                minimumHeight: 3
                                amplitudeScale: 0.17
                                primary: root.trackPrimary
                                secondary: root.trackSecondary
                                tertiary: root.trackTertiary
                            }
                        }

                        // ── Expanded: media player ─────────────────────────────
                        Item {
                            id: mediaExpanded
                            anchors.fill: parent
                            anchors.margins: 18
                            readonly property bool activeContent: root.mode === "player"
                            readonly property real progress: root.trackLength > 0
                                ? Math.max(0, Math.min(1, root.trackPosition / root.trackLength)) : 0
                            visible: activeContent || opacity > 0
                            enabled: activeContent
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                            Item {
                                id: playerTop
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 132

                            Item {
                                id: cover
                                width: root.playerCoverSize()
                                height: width
                                anchors.verticalCenter: parent.verticalCenter

                                RectangularGlow {
                                    x: 0; y: 5
                                    width: parent.width; height: parent.height
                                    glowRadius: 12
                                    spread: 0
                                    cornerRadius: coverFrame.radius + glowRadius
                                    color: Qt.rgba(0, 0, 0, 0.42)
                                }

                                Rectangle {
                                    id: coverFrame
                                    anchors.fill: parent
                                    radius: 18
                                    antialiasing: true
                                    color: "#2c2c2e"
                                    gradient: root.tideTheme ? null : coverPlaceholderGradient
                                    Gradient {
                                        id: coverPlaceholderGradient
                                        GradientStop { position: 0.0; color: root.blendTint(root.themeSurface, root.trackPrimary, 0.38) }
                                        GradientStop { position: 1.0; color: root.blendTint(root.themeSurfaceLow, root.trackTertiary, 0.22) }
                                    }

                                    IslandIcon {
                                        anchors.centerIn: parent
                                        name: "music"
                                        size: parent.width * 0.38
                                        color: root.themeOnSurface
                                        opacity: coverThumbnail.status === Image.Ready ? 0 : 0.55
                                    }
                                }

                                Image {
                                    id: coverThumbnail
                                    anchors.fill: parent
                                    source: root.albumArtUrl
                                    sourceSize: Qt.size(256, 256)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                    mipmap: true
                                    visible: false
                                }
                                Rectangle {
                                    id: thumbnailMask
                                    anchors.fill: parent
                                    radius: coverFrame.radius
                                    visible: false
                                    color: "white"
                                }
                                OpacityMask {
                                    anchors.fill: parent
                                    source: coverThumbnail
                                    maskSource: thumbnailMask
                                    opacity: coverThumbnail.status === Image.Ready ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: coverFrame.radius
                                    color: "transparent"
                                    antialiasing: true
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.10)
                                }
                            }

                            Column {
                                id: mediaInfo
                                anchors.left: cover.right
                                anchors.leftMargin: 16
                                anchors.right: mediaSpectrum.left
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0

                                Text {
                                    width: parent.width
                                    text: root.trackTitle || "Reproduciendo"
                                    color: root.themeOnSurface
                                    font.family: root.uiFont
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    topPadding: 1
                                    text: root.trackArtist || "Artista desconocido"
                                    color: root.themeOnSurfaceVariant
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    opacity: root.trackArtist ? 0.9 : 0.55
                                    elide: Text.ElideRight
                                }

                                Item { width: 1; height: 11 }

                                Item {
                                    id: seekBar
                                    width: parent.width
                                    height: 10
                                    readonly property bool active: seekMouse.containsMouse || seekMouse.pressed

                                    Rectangle {
                                        id: progressTrack
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: seekBar.active ? 6 : 4
                                        radius: height / 2
                                        antialiasing: true
                                        color: Qt.rgba(1, 1, 1, root.tideTheme ? 0.16 : 0.14)
                                        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                        Rectangle {
                                            width: Math.max(parent.height, parent.width * mediaExpanded.progress)
                                            height: parent.height
                                            radius: parent.radius
                                            antialiasing: true
                                            visible: root.trackLength > 0
                                            color: root.themeOnSurface
                                            gradient: root.tideTheme ? null : progressGradient
                                            Gradient {
                                                id: progressGradient
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0.0; color: root.trackPrimary }
                                                GradientStop { position: 1.0; color: Qt.lighter(root.trackTertiary, 1.08) }
                                            }
                                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                        }
                                    }

                                    Rectangle {
                                        x: progressTrack.width * mediaExpanded.progress - width / 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: seekBar.active ? 13 : 9
                                        height: width
                                        radius: width / 2
                                        antialiasing: true
                                        color: root.themeOnSurface
                                        visible: root.trackLength > 0
                                        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                        Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: parent.width * 0.42
                                            height: width
                                            radius: width / 2
                                            color: root.trackPrimary
                                            opacity: seekBar.active ? 1 : 0
                                            Behavior on opacity { NumberAnimation { duration: 160 } }
                                        }
                                    }

                                    MouseArea {
                                        id: seekMouse
                                        anchors.fill: parent
                                        anchors.topMargin: -6
                                        anchors.bottomMargin: -6
                                        hoverEnabled: true
                                        enabled: root.trackLength > 0
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => root.seekToFraction(mouse.x / seekBar.width)
                                    }
                                }

                                Item {
                                    width: parent.width
                                    height: 16
                                    Text {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        text: root.formatTime(root.trackPosition)
                                        color: root.themeOnSurfaceVariant
                                        font.family: root.uiFont
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        font.features: { "tnum": 1 }
                                        opacity: 0.8
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        text: root.trackLength > 0 ? "\u2212" + root.formatTime(root.trackLength - root.trackPosition) : "—"
                                        color: root.themeOnSurfaceVariant
                                        font.family: root.uiFont
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        font.features: { "tnum": 1 }
                                        opacity: 0.8
                                    }
                                }

                                Item { width: 1; height: 6 }

                                Item {
                                    width: parent.width
                                    height: 36

                                    Row {
                                        anchors.left: parent.left
                                        anchors.leftMargin: -4
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4

                                        IslandButton {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 32; height: 32
                                            icon: "previous"
                                            iconSize: root.tideTheme ? 19 : 16
                                            label: "Canción anterior"
                                            foreground: root.themeOnSurface
                                            onClicked: root.queueTrackChange(-1)
                                        }
                                        IslandButton {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 38; height: 38
                                            icon: root.displayPlaying ? "pause" : "play"
                                            iconSize: root.tideTheme ? 24 : 17
                                            filled: !root.tideTheme
                                            label: root.displayPlaying ? "Pausar" : "Reproducir"
                                            accent: root.themeOnSurface
                                            contrastColor: root.themeSurfaceLow
                                            foreground: root.themeOnSurface
                                            onClicked: root.togglePlayback()
                                        }
                                        IslandButton {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 32; height: 32
                                            icon: "next"
                                            iconSize: root.tideTheme ? 19 : 16
                                            label: "Canción siguiente"
                                            foreground: root.themeOnSurface
                                            onClicked: root.queueTrackChange(1)
                                        }
                                    }

                                    Row {
                                        anchors.right: parent.right
                                        anchors.rightMargin: -3
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 0

                                        IslandButton {
                                            width: 28; height: 28
                                            icon: "volumeLow"
                                            iconSize: 16
                                            label: "Bajar volumen"
                                            foreground: root.themeOnSurfaceVariant
                                            onClicked: if (!volumeDownProcess.running) volumeDownProcess.running = true
                                        }
                                        IslandButton {
                                            width: 28; height: 28
                                            icon: "volumeHigh"
                                            iconSize: 16
                                            label: "Subir volumen"
                                            foreground: root.themeOnSurfaceVariant
                                            onClicked: if (!volumeUpProcess.running) volumeUpProcess.running = true
                                        }
                                    }
                                }
                            }

                            SpectrumBars {
                                id: mediaSpectrum
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.playerCavaWidth()
                                height: Math.min(parent.height, 96)
                                levels: root.cavaLevels
                                barCount: 12
                                gap: Math.max(2, width / 30)
                                maxHeight: height
                                minimumHeight: 4
                                amplitudeScale: height / 100
                                primary: root.tideTheme && !root.musicPlaying ? root.tideVioletPaused : root.trackPrimary
                                secondary: root.tideTheme && !root.musicPlaying ? root.tideVioletPaused : root.trackSecondary
                                tertiary: root.tideTheme && !root.musicPlaying ? root.tideVioletPaused : root.trackTertiary
                            }
                            }

                            // Current synced lyric line, under the player.
                            Item {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 22
                                opacity: root.showLyrics ? 1 : 0
                                visible: opacity > 0
                                Behavior on opacity { NumberAnimation { duration: 220 } }

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.topMargin: -6
                                    width: parent.width
                                    height: 1
                                    color: Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.08)
                                }
                                FadingText {
                                    anchors.fill: parent
                                    anchors.topMargin: 2
                                    text: root.currentLyric !== "" ? root.currentLyric : "♪"
                                    color: root.tideTheme ? root.themeOnSurface : Qt.lighter(root.trackPrimary, 1.15)
                                    fontFamily: root.uiFont
                                    pixelSize: 13
                                    weight: Font.DemiBold
                                }
                            }
                        }

                        // ── Expanded: device details (no media) ────────────────
                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 52
                            spacing: 18
                            readonly property bool activeContent: root.mode === "details"
                            visible: activeContent || opacity > 0
                            enabled: activeContent
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                            Item {
                                width: parent.width
                                height: 48

                                Rectangle {
                                    id: expandedChip
                                    width: 48; height: 48; radius: 24
                                    anchors.verticalCenter: parent.verticalCenter
                                    antialiasing: true
                                    color: Qt.rgba(root.batteryColor().r, root.batteryColor().g, root.batteryColor().b, 0.15)
                                    border.width: 1
                                    border.color: Qt.rgba(root.batteryColor().r, root.batteryColor().g, root.batteryColor().b, 0.24)

                                    Image {
                                        id: expandedEarbudIcon
                                        anchors.centerIn: parent
                                        width: 28; height: 28
                                        sourceSize: Qt.size(56, 56)
                                        source: Qt.resolvedUrl("earbuds.svg")
                                        fillMode: Image.PreserveAspectFit
                                        visible: false
                                    }
                                    ColorOverlay {
                                        anchors.centerIn: parent
                                        width: 28; height: 28
                                        source: expandedEarbudIcon
                                        color: root.batteryColor()
                                        antialiasing: true
                                    }
                                }

                                Column {
                                    anchors.left: expandedChip.right
                                    anchors.leftMargin: 14
                                    anchors.right: expandedPercent.left
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    Text {
                                        width: parent.width
                                        text: root.deviceName || "Auriculares"
                                        color: root.themeOnSurface
                                        font.family: root.uiFont
                                        font.pixelSize: 16
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Row {
                                        spacing: 6
                                        Rectangle {
                                            width: 6; height: 6; radius: 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: root.batteryColor()
                                        }
                                        Text {
                                            text: root.hasDevice ? "Conectado · audio listo" : "Sin auriculares conectados"
                                            color: root.themeOnSurfaceVariant
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            opacity: 0.85
                                        }
                                    }
                                }

                                Text {
                                    id: expandedPercent
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.battery === "" ? "—" : root.battery + "%"
                                    color: root.themeOnSurface
                                    font.family: root.uiFont
                                    font.pixelSize: 22
                                    font.weight: Font.DemiBold
                                    font.features: { "tnum": 1 }
                                }
                            }

                            Column {
                                width: parent.width
                                spacing: 7

                                Item {
                                    width: parent.width
                                    height: 14
                                    Text {
                                        anchors.left: parent.left
                                        text: "Batería"
                                        color: root.themeOnSurfaceVariant
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        text: {
                                            const level = Number(root.battery)
                                            if (root.battery === "" || !Number.isFinite(level))
                                                return "Sin datos"
                                            return level >= 80 ? "Carga alta" : level >= 35 ? "Carga media" : level >= 15 ? "Carga baja" : "Cargar pronto"
                                        }
                                        color: root.batteryColor()
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 8
                                    radius: 4
                                    antialiasing: true
                                    color: Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.10)
                                    Rectangle {
                                        width: root.battery === "" ? 0
                                            : Math.max(parent.height, parent.width * Math.max(0, Math.min(100, Number(root.battery) || 0)) / 100)
                                        height: parent.height
                                        radius: parent.radius
                                        antialiasing: true
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: Qt.darker(root.batteryColor(), 1.12) }
                                            GradientStop { position: 1.0; color: Qt.lighter(root.batteryColor(), 1.1) }
                                        }
                                        Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: roundedViewportMask
                    width: card.width
                    height: card.height
                    radius: card.radius
                    color: "white"
                    visible: false
                }
            }

            // Hairline rim drawn above everything so the edge stays crisp.
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: "transparent"
                antialiasing: true
                border.width: 1
                border.color: root.tideTheme ? Qt.rgba(1, 1, 1, 0.15)
                    : root.mediaAvailable
                    ? Qt.rgba(root.trackPrimary.r, root.trackPrimary.g, root.trackPrimary.b, 0.22)
                    : Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.09)
                Behavior on border.color { ColorAnimation { duration: 320 } }
            }
        }

        DisconnectEffect {
            id: disconnectEffect
            target: card
            accent: root.themePrimary
            highlight: root.themeOnSurface
            onFinished: root.finishDisconnect()
        }
    }
}
