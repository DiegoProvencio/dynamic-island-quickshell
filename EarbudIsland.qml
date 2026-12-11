pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Mpris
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
    // Matugen palettes already computed, by cover URL (recent tracks and the
    // predicted next one), so a swipe to them needs no palette run.
    property var paletteCache: ({})
    property var paletteCacheOrder: []
    property string paletteProcessUrl: ""
    // Covers of the previous track and of the one spotifast will play next,
    // kept decoded (see coverPreloads) for an instant swipe.
    property string lastArtUrl: ""
    property string previousArtUrl: ""
    property string nextArtUrl: ""
    property int spotifastSessionTries: 0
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
    property string shuffleMode: ""
    property string loopMode: ""
    property bool disconnecting: false
    readonly property string uiFont: "Inter"

    // ── User configuration (config.json, hot-reloaded) ─────────────────────
    readonly property var defaultConfig: ({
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
        timerSound: true,
        nightTemperature: 4500,
        barScale: 1.15,
        barMode: false,
        autoFold: true,
        foldDelayMs: 1500,
        foldUntouchedMs: 3000
    })
    property var config: defaultConfig
    readonly property bool idleClockEnabled: config.idleClock === true

    // ── Theme ───────────────────────────────────────────────────────────────
    // "tide": graphite glass with compositor blur, white content and violet
    // accents (after Tide Island). "matugen": wallpaper palette + cover tint.
    readonly property bool tideTheme: config.theme !== "matugen"
    readonly property bool glassBlur: tideTheme && config.blur !== false
    readonly property real glassOpacity: glassBlur
        ? Math.max(0.2, Math.min(1, Number(config.glassOpacity) || 0.85)) : 0.94
    // Glossy black glass (darker than Tide Island's graphite).
    readonly property color tidePanel: "#08080a"
    // Waybar's sizes are physical pixels; Qt scales this shell by
    // QT_SCALE_FACTOR (1.2 here), so convert them to logical pixels.
    // `barScale` (config) enlarges the collapsed bar relative to Waybar.
    readonly property real barScale: Math.max(0.8, Math.min(1.6, Number(config.barScale) || 1.15))
    readonly property real qtScale: Number(Quickshell.env("QT_SCALE_FACTOR")) || 1
    readonly property real wb: barScale / qtScale
    // Collapsed height = Waybar's workspace pill (41 px on screen).
    readonly property real compactHeight: 41 * wb

    // ── Bar mode ────────────────────────────────────────────────────────────
    // The island becomes the centre of the top bar: it sits on Waybar's bar,
    // rests as Waybar's workspace pill and morphs into music, OSD, notices and
    // panels from there. Waybar's own workspaces module is then left out.
    readonly property bool barMode: config.barMode === true
    // Vertical centre of Waybar's bar in screen pixels (read from Hyprland's
    // layer list; Waybar's margin-top 3 + height 45 until then).
    property real barCenterY: 25.5
    // Never closer than 4 screen pixels to the top edge, even when the pill
    // is taller than Waybar's bar.
    readonly property real restY: barMode ? Math.max(4 / qtScale, barCenterY / qtScale - compactHeight / 2) : 8
    readonly property color tideViolet: "#b56cff"
    readonly property color tideVioletPaused: "#5f4b72"
    readonly property bool coverAccent: !tideTheme || config.coverAccent !== false
    readonly property color accentPrimary: interpolateColor(trackPrimary, nextTrackPrimary, trackGradientProgress)
    readonly property color accentSecondary: interpolateColor(trackSecondary, nextTrackSecondary, trackGradientProgress)
    readonly property color accentTertiary: interpolateColor(trackTertiary, nextTrackTertiary, trackGradientProgress)
    onCoverAccentChanged: {
        if (tideTheme && !coverAccent)
            hasTrackPalette = false
        applySystemPalette(systemCss)
        if (coverAccent && albumArtUrl !== "")
            requestTrackPalette()
    }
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
        // An open panel is never replaced: a notice waits until it closes.
        if (expanded) {
            if (panel === "control" || panel === "calendar" || panel === "overview")
                return panel
            if (panel === "details" && hasDevice)
                return "details"
            if (mediaAvailable)
                return panel === "lyrics" ? "lyrics" : "player"
            return hasDevice ? "details" : "control"
        }
        if (noticeTitle !== "")
            return "notice"
        if (osdKind !== "")
            return "osd"
        return baseView
    }
    // The collapsed view under any OSD or notice: one picked with a
    // three-finger swipe while it is available, else the automatic one.
    readonly property string baseView: viewChoice !== "" && compactViews.includes(viewChoice)
        ? viewChoice : autoView
    readonly property string autoView: musicPlaying ? "music"
        : (manualRequested || pinnedOpen) && hasDevice ? "device"
        : timerActive ? "timer" : barMode ? "workspaces" : "clock"

    // ── Collapsed views ─────────────────────────────────────────────────────
    // A three-finger horizontal swipe steps through the views available right
    // now (music, timer, clock, earbuds, workspaces), so the clock or the
    // earbuds' battery can stay on screen while music plays. "" follows the
    // automatic choice above; a picked view lasts until it is unavailable.
    // Changing track takes Super + three fingers, on the music view only.
    property string viewChoice: ""
    readonly property var compactViews: {
        const views = []
        if (musicPlaying)
            views.push("music")
        if (timerActive)
            views.push("timer")
        views.push("clock")
        if (hasDevice)
            views.push("device")
        if (barMode)
            views.push("workspaces")
        return views
    }
    onCompactViewsChanged: if (viewChoice !== "" && !compactViews.includes(viewChoice)) viewChoice = ""
    function neighbourView(step) {
        const views = compactViews
        const index = views.indexOf(baseView)
        if (index < 0 || views.length < 2)
            return ""
        return views[(index + step + views.length) % views.length]
    }
    function stepView(step) {
        const next = neighbourView(step)
        if (next !== "")
            viewChoice = next === autoView ? "" : next
    }
    // Plain three-finger swipe, sent once when the gesture ends: left shows
    // the next view, right the previous one. Ignored while a panel is open.
    function swipeView(offset) {
        if (!shown || expanded || disconnecting || Math.abs(offset) < 60)
            return
        // A Super + three-finger track swipe in progress owns the gesture.
        if (swipeGestureActive || trackSwipeAnimation.running)
            return
        stepView(offset < 0 ? 1 : -1)
        // Over a volume or workspace OSD, end it now (through its usual path)
        // so the new view shows at once.
        if (mode === "osd" && osdTimer.running) {
            osdTimer.interval = 1
            osdTimer.restart()
        }
    }
    onHoveredChanged: if (hovered && expanded) pointerVisited = true

    // ── Auto fold ───────────────────────────────────────────────────────────
    // An expanded island folds back once the pointer has stayed away from it
    // for `foldDelayMs` (1.5 s). Opened by gesture or shortcut, the pointer
    // may never have been on it: then it gets `foldUntouchedMs` (3 s). Only the
    // system panels also fold on a click elsewhere (see the focus grab).
    property bool pointerVisited: false

    // Click outside: the player, lyrics and earbud panels take no focus, so
    // there is no focus grab to tell a click elsewhere. While one is open the
    // island adds a non-consuming left-click bind to Hyprland (Lua config):
    // the click still reaches the window under the pointer, and the bind asks
    // the island to fold unless the pointer is on it. The bind is removed as
    // soon as the panel folds, and once more at start-up in case a previous
    // instance left it behind.
    readonly property bool clickOutsideWanted: Hyprland.usingLua && expanded && shown
        && !systemPanel && !disconnecting
    onClickOutsideWantedChanged: setClickOutsideBind(clickOutsideWanted)
    function setClickOutsideBind(on) {
        if (!Hyprland.usingLua)
            return
        const remove = "if island_fold_bind then island_fold_bind:remove() island_fold_bind = nil end"
        if (!on) {
            Hyprland.dispatch("function() " + remove + " end")
            return
        }
        const command = JSON.stringify("qs -n -p " + Quickshell.shellDir + " ipc call island clickOutside")
        Hyprland.dispatch("function() " + remove
            + " island_fold_bind = hl.bind(\"mouse:272\", function() hl.exec_cmd(" + command + ") end,"
            + " { non_consuming = true }) end")
    }
    function clickOutside() {
        if (expanded && !hovered && !systemPanel)
            closePanel()
    }

    Timer {
        id: autoFoldTimer
        interval: root.pointerVisited ? (Number(root.config.foldDelayMs) || 1500)
            : (Number(root.config.foldUntouchedMs) || 3000)
        running: root.config.autoFold !== false && root.expanded && root.shown
            && !root.hovered && !root.disconnecting
        onTriggered: root.closePanel()
    }
    // Which panel the expanded island shows: "", "control", "calendar" or
    // "lyrics". Empty means the player (or the device details).
    property string panel: ""
    readonly property bool systemPanel: mode === "control" || mode === "calendar"
    readonly property var uiLocale: Qt.locale("es_ES")

    // ── Notices (timer finished, low battery, IPC messages) ────────────────
    property string noticeTitle: ""
    property string noticeIcon: "bell"
    property string noticeText: ""
    property string noticeDetail: ""
    property color noticeColor: "#ffffff"

    // ── Timer ───────────────────────────────────────────────────────────────
    // Persisted across config reloads; `left` is only used while paused.
    PersistentProperties {
        id: timerState
        reloadableId: "islandTimer"
        property real total: 0
        property double endsAt: 0
        property real left: 0
        onLoaded: {
            root.updateTimer()
            if (root.timerActive && !root.shown)
                root.shown = true
        }
    }
    property int timerSeconds: 0
    readonly property bool timerActive: timerState.total > 0
    readonly property bool timerPaused: timerActive && timerState.left > 0
    readonly property real timerFraction: timerActive ? timerSeconds / timerState.total : 0
    // The island rests as a pill instead of hiding while this is true.
    readonly property bool restingVisible: (idleClockEnabled || timerActive || barMode) && !idleSuppressed

    // ── Quick toggles ───────────────────────────────────────────────────────
    property string dndState: "na"
    property string nightState: "na"
    property bool caffeine: false
    property var pendingToggles: []
    // True between a queued toggle's assignment and its deferred start.
    property bool toggleStarting: false
    property real pendingBrightness: -1
    property int batteryWarned: 100
    property bool hovered: false
    property bool previewingDisconnect: false
    property bool cutQueued: false

    // ── Clock ───────────────────────────────────────────────────────────────
    property date now: new Date()

    // ── OSD (volume, brightness, power) ─────────────────────────────────────
    property string osdKind: ""
    // Keeps the last kind so the OSD does not change while it fades out.
    property string osdShownKind: "volume"
    property real osdValue: 0
    property bool osdMuted: false
    property bool osdSummoned: false
    property bool osdArmed: false
    property int osdSinkId: -1
    property real osdLastVolume: -1
    property bool osdLastMuted: false
    property real lastBrightness: -1
    property string backlightDevice: ""

    // ── Synced lyrics ───────────────────────────────────────────────────────
    property var lyricLines: []
    property bool lyricsSynced: false
    property int lyricIndex: -1
    property string lyricsKey: ""
    // xesam:url of the track (spotify:track:… for Spotify clients), so the
    // lyrics come from Spotify itself when spotifast has them cached.
    property string trackUrl: ""
    property string lyricsRequestKey: ""
    property double positionSampledAt: 0
    // Compact music pill, fitted to what it shows: the lyric line alone, or
    // the cover plus the title when there is no line to show. Rounded to 8 px
    // so near-equal lines do not make the island twitch.
    readonly property bool showingLyricLine: showLyrics && currentLyric !== ""
    readonly property string musicPillText: showingLyricLine ? currentLyric : (trackTitle || "Reproduciendo")
    readonly property real musicCoverSize: Math.min(32, compactHeight - 8)
    TextMetrics {
        id: musicTextMetrics
        font.family: root.uiFont
        font.pixelSize: 13
        font.weight: Font.DemiBold
        text: root.musicPillText
    }
    readonly property real musicPillWidth: {
        const text = Math.ceil(musicTextMetrics.advanceWidth) + 2
        const timer = timerActive ? 32 : 0
        const width = showingLyricLine
            ? Math.max(120, Math.min(420, 18 + text + 18)) + timer
            : Math.max(150, Math.min(360, 8 + musicCoverSize + 10 + text + 18)) + timer
        return Math.ceil(width / 8) * 8
    }
    onMusicPillWidthChanged: if (shown && mode === "music") applyCardGeometry()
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
        if (shown && barMode)
            applyCardGeometry()   // already on the bar: just morph
        else if (shown)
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
        card.width = 46
        card.height = 46
        card.radius = 23
        card.opacity = 0
        detailsBaseOpacity = 0
        entranceWidth.to = targetCardWidth()
        entranceHeight.to = targetCardHeight()
        entranceRadius.to = targetCardRadius()
        entranceAnimation.restart()
    }

    function playDisconnect() {
        if (disconnecting)
            return
        disconnecting = true
        disconnectWatchdog.restart()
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
        startMorph()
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
        disconnectWatchdog.stop()
        cutQueued = false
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
        checkLaptopBattery()
        if (restingVisible)
            Qt.callLater(() => { if (!root.shown) root.shown = true })
    }

    // Size changes run from property-change handlers (mode, expanded, …).
    // Inside such a handler other bindings may not have caught up yet, so a
    // morph started there could aim at the old size: opening a panel from the
    // workspace pill sometimes left the island pill-sized with the panel
    // clipped inside. The morph is therefore started once everything has
    // settled, with its targets read at that moment.
    function applyCardGeometry() {
        Qt.callLater(applyCardGeometryNow)
    }
    function applyCardGeometryNow() {
        if (!entranceAnimation.running && !exitAnimation.running && !cutQueued)
            startMorph()
    }
    function startMorph() {
        morphWidth.to = targetCardWidth()
        morphHeight.to = targetCardHeight()
        morphRadius.to = targetCardRadius()
        morphAnimation.restart()
    }

    function osdWidth() {
        if (osdShownKind === "power")
            return 208
        if (osdShownKind === "workspace")
            return workspacePillWidth()
        return 248
    }

    // Workspace overview: 84×92 px tiles, 8 px apart, up to six per row.
    readonly property int overviewColumns: Math.max(1, Math.min(6, workspaceIds.length))
    readonly property int overviewRows: Math.ceil(workspaceIds.length / overviewColumns)
    function overviewWidth() {
        return overviewColumns * 84 + (overviewColumns - 1) * 8 + 36
    }
    function overviewHeight() {
        return overviewRows * 92 + (overviewRows - 1) * 8 + 36
    }

    // Waybar's pill: 15.5 px padding each side around the workspace row.
    function workspacePillWidth() {
        return (31 + 33 + 27 * Math.max(0, workspaceSlots - 1)) * wb
    }

    function targetCardWidth() {
        const widths = {
            player: 488, details: 390, osd: osdWidth(), control: 420, calendar: 380, lyrics: 460,
            overview: overviewWidth(),
            music: musicPillWidth,
            device: 296, notice: 316, timer: 148, clock: 132, workspaces: workspacePillWidth()
        }
        const preferred = widths[mode] || 296
        const available = island.width > 24 ? island.width - 24 : preferred
        return Math.min(preferred, available)
    }

    function targetCardHeight() {
        const heights = {
            player: showLyrics ? 200 : 168, details: 164, control: backlightDevice !== "" ? 384 : 334, calendar: 340, lyrics: 340,
            overview: overviewHeight(),
            osd: compactHeight, music: compactHeight, device: 66, notice: 60, timer: compactHeight, clock: compactHeight,
            workspaces: compactHeight
        }
        return heights[mode] || 66
    }

    function targetCardRadius() {
        const radii = { player: 36, details: 36, control: 32, calendar: 32, lyrics: 32, overview: 32 }
        return radii[mode] || targetCardHeight() / 2
    }

    // Semantic colour in the Tide theme, wallpaper accent in the Matugen one.
    function toneFor(tone) {
        return tideTheme ? tone : themePrimary
    }

    function formatDate(date, format) {
        return date.toLocaleDateString(uiLocale, format)
    }

    // ── Panels ─────────────────────────────────────────────────────────────
    function openPanel(name) {
        if (disconnecting)
            return
        manualRequested = false
        connectionNotice = false   // otherwise mode stays "device" over the panel
        pinnedOpen = true
        panel = name
        expanded = true
        hideTimer.stop()
        if (!shown)
            shown = true
        refreshPlayerState()
    }

    function togglePanel(name) {
        // Without media there are no lyrics: don't open another panel instead.
        if (name === "lyrics" && !mediaAvailable && !(expanded && panel === "lyrics"))
            return
        if (shown && expanded && (mode === name || panel === name))
            closePanel()
        else
            openPanel(name)
    }

    function closePanel() {
        if (!expanded)
            return
        expanded = false
        pinnedOpen = false
        if (!musicPlaying && !connectionNotice && noticeTitle === "")
            releaseIsland()
    }

    // ── Notices ────────────────────────────────────────────────────────────
    // Returns whether the notice was shown (not during the katana cut).
    function showNotice(icon, title, detail, tone) {
        if (disconnecting || title === "")
            return false
        noticeIcon = icon
        noticeText = title
        noticeDetail = detail
        noticeColor = tone
        noticeTitle = title
        // Its time starts when it can actually be seen (see onExpandedChanged).
        if (!expanded)
            noticeTimer.restart()
        if (!shown)
            shown = true
        return true
    }

    function dismissNotice() {
        noticeTimer.stop()
        noticeTitle = ""
        if (!musicPlaying && !manualRequested && !connectionNotice && !pinnedOpen)
            releaseIsland()
    }

    // ── Timer ──────────────────────────────────────────────────────────────
    function startTimer(seconds) {
        const total = Math.round(Number(seconds))
        if (!(total > 0) || total > 86400)
            return
        timerState.left = 0
        timerState.endsAt = Date.now() + total * 1000
        timerState.total = total
        timerSeconds = total
        idleSuppressed = false
        if (!shown)
            shown = true
    }

    function toggleTimer() {
        if (!timerActive)
            return
        if (timerPaused) {
            timerState.endsAt = Date.now() + timerState.left * 1000
            timerState.left = 0
        } else {
            timerState.left = Math.max(0.1, (timerState.endsAt - Date.now()) / 1000)
        }
        updateTimer()
    }

    function cancelTimer() {
        timerState.total = 0
        timerState.left = 0
        if (shown && !expanded && !musicPlaying && !manualRequested && !connectionNotice && noticeTitle === "")
            releaseIsland()
    }

    function updateTimer() {
        if (!timerActive)
            return
        const left = timerPaused ? timerState.left : (timerState.endsAt - Date.now()) / 1000
        timerSeconds = Math.max(0, Math.ceil(left))
        if (left > 0 || disconnecting)
            return
        const minutes = timerState.total / 60
        const detail = timerState.total % 60 === 0
            ? minutes + (minutes === 1 ? " minuto" : " minutos") : formatTime(timerState.total)
        timerState.total = 0
        showNotice("timer", "Tiempo cumplido", detail, toneFor("#ff9f0a"))
        if (config.timerSound !== false)
            timerSoundProcess.running = true
    }

    // ── System toggles and levels ──────────────────────────────────────────
    function refreshQuickToggles() {
        if (toggleProcess.running || toggleStarting)
            return
        toggleProcess.command = [Quickshell.shellDir + "/quick-toggles.sh", "status"]
        toggleProcess.running = true
    }

    function setQuickToggle(name, enabled) {
        if ((name === "dnd" ? dndState : nightState) === "na")
            return
        if (name === "dnd")
            dndState = enabled ? "on" : "off"
        else
            nightState = enabled ? "on" : "off"
        const command = [Quickshell.shellDir + "/quick-toggles.sh", name, enabled ? "on" : "off",
            String(Math.round(Number(config.nightTemperature) || 4500))]
        if (toggleProcess.running || toggleStarting) {
            pendingToggles = pendingToggles.concat([command])
            return
        }
        toggleProcess.command = command
        toggleProcess.running = true
    }

    function setVolume(level) {
        const sink = Pipewire.defaultAudioSink
        if (!sink || !sink.audio)
            return
        sink.audio.muted = false
        // Above 100 % (set elsewhere), a full slider keeps the level.
        if (level >= 1 && sink.audio.volume > 1)
            return
        sink.audio.volume = Math.max(0, Math.min(1, level))
    }

    function setBrightness(level) {
        // Never fully dark: one percent is the floor.
        pendingBrightness = Math.max(0.01, Math.min(1, level))
        if (!brightnessProcess.running)
            flushBrightness()
    }

    function flushBrightness() {
        if (pendingBrightness < 0)
            return
        brightnessProcess.command = ["brightnessctl", "-q", "-d", backlightDevice, "set",
            Math.round(pendingBrightness * 100) + "%"]
        pendingBrightness = -1
        brightnessProcess.running = true
    }

    function checkLaptopBattery() {
        const device = UPower.displayDevice
        if (!device || !device.ready || !device.isLaptopBattery)
            return
        if (!UPower.onBattery) {
            batteryWarned = 100
            return
        }
        const level = Math.round(device.percentage * 100)
        const threshold = level <= 10 ? 10 : level <= 20 ? 20 : 100
        if (threshold >= batteryWarned)
            return
        if (config.batteryWarnings === false) {
            batteryWarned = threshold
            return
        }
        // Retried after the cut (finishDisconnect) if it could not show now.
        if (showNotice("bolt", threshold === 10 ? "Batería muy baja" : "Batería baja",
                "Queda un " + level + " %", batteryColorFor(level)))
            batteryWarned = threshold
    }

    // ── Playback modes ─────────────────────────────────────────────────────
    function toggleShuffle() {
        if (playerModeProcess.running)
            return
        playerModeProcess.command = ["playerctl", "shuffle", "Toggle"]
        playerModeProcess.running = true
    }

    function cycleLoop() {
        if (playerModeProcess.running)
            return
        const next = { None: "Playlist", Playlist: "Track", Track: "None" }
        playerModeProcess.command = ["playerctl", "loop", next[loopMode] || "None"]
        playerModeProcess.running = true
    }

    // Left click on the compact island.
    function primaryAction() {
        if (mode === "notice")
            dismissNotice()
        else if (mode === "clock" || mode === "timer" || mode === "osd" || mode === "workspaces")
            openPanel("control")
        else if (!expanded && (mediaAvailable || hasDevice))
            expandFully()
    }

    function releaseIsland() {
        // A notice stays until its own timer (or a click) dismisses it.
        if (noticeTitle !== "" && !disconnecting) {
            if (!shown)
                shown = true
            return
        }
        // With the idle clock or a timer the island settles into that pill
        // instead of hiding; otherwise it hides as before.
        if (restingVisible && !disconnecting) {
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
        osdShownKind = kind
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
        const current = sink.audio.volume
        // Up steps stop at 100 % but never lower a level that is already above it.
        sink.audio.volume = delta > 0 ? Math.max(current, Math.min(1, current + delta))
            : Math.max(0, current + delta)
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
        const key = trackArtist + "\u001f" + trackTitle + "\u001f" + trackUrl
        if (key === lyricsKey)
            return
        lyricsKey = key
        clearLyrics()
        if (lyricsProcess.running) {
            // Stop the stale lookup; its onExited asks again for this track.
            lyricsProcess.running = false
            return
        }
        lyricsRequestKey = key
        lyricsProcess.command = ["python3", "-I", Quickshell.shellDir + "/lyrics.py",
            trackArtist, trackTitle, "", String(Math.round(trackLength)), trackUrl]
        lyricsProcess.running = true
    }

    function formatClock(date, withDate) {
        if (withDate)
            return formatDate(date, "ddd d MMM").replace(/\./g, "")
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

    // The panel each collapsed view expands into, so expanding (gesture or
    // click) opens what relates to what the island was showing: music → the
    // player, clock → calendar, earbuds → their details, timer → control
    // centre (where the timer lives), workspaces → the workspace overview.
    function expansionPanel() {
        if (mode === "device" || mode === "details")
            return "details"
        const panels = { clock: "calendar", device: "details", timer: "control", workspaces: "overview" }
        return panels[baseView] || ""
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
        // Pick the panel before expanding, so the player never flashes first.
        panel = expansionPanel()
        pinnedOpen = true
        expanded = true
        hideTimer.stop()
        refreshPlayerState()
    }

    function expandFully() {
        const target = expansionPanel()   // before the connection card goes
        manualRequested = false
        connectionNotice = false
        panel = target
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
            if (!playerModeWatcher.running)
                playerModeWatcher.running = true
        }
        if (cavaWanted && !cavaProcess.running)
            cavaProcess.running = true
    }

    // The player panel is the only place with a spectrum: CAVA runs just
    // while it is open.
    readonly property bool cavaWanted: musicPlaying && mode === "player"
    onCavaWantedChanged: {
        if (cavaWanted) {
            if (!cavaProcess.running)
                cavaProcess.running = true
        } else if (cavaProcess.running) {
            cavaProcess.running = false
            cavaLevels = []
        }
    }

    function collapseIsland() {
        if (expanded) {
            expanded = false
            pinnedOpen = false
            if (!musicPlaying) {
                // Nothing else keeps the compact island open: let it time out.
                manualRequested = true
                hideTimer.restart()
            }
            return
        }
        if (noticeTitle !== "") {
            dismissNotice()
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
        noticeTimer.stop()
        noticeTitle = ""
        // In bar mode the island is the workspace indicator: hiding folds it
        // back to that pill. Otherwise an explicit hide also dismisses the
        // idle clock until the next event.
        if (barMode) {
            releaseIsland()
            return
        }
        idleSuppressed = idleClockEnabled || timerActive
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
            themeSurface = "#141416"
            themeSurfaceLow = tidePanel
            themeOnSurface = "#f5f5f7"
            themeOnSurfaceVariant = "#8e8e93"
            themePrimary = tideViolet
            themeSecondary = "#c58cff"
            themeTertiary = "#d9a8ff"
            themeError = "#ff453a"
            themeOutline = Qt.rgba(1, 1, 1, 0.15)
            if (coverAccent && hasTrackPalette)
                return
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
                ? interpolateColor(Qt.color("#ff453a"), Qt.color("#ffcc00"), t / 0.4)
                : interpolateColor(Qt.color("#ffcc00"), Qt.color("#34c759"), Math.min(1, (t - 0.4) / 0.3))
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
        // Without `coverAccent` the Tide theme keeps its fixed violet accents;
        // the palette run still paces the swipe hand-off, so the transition
        // itself is kept.
        const primary = coverAccent ? role("primary", themePrimary) : trackPrimary
        const secondary = coverAccent ? role("secondary", themeSecondary) : trackSecondary
        const tertiary = coverAccent ? role("tertiary", themeTertiary) : trackTertiary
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
        hasTrackPalette = coverAccent
        trackGradientProgress = 0
        if (waitingForTrackMetadata
                && trackTransitionGeneration === trackPaletteGeneration
                && trackTransitionSwipeGeneration === swipeRequestGeneration
                && trackPaletteSettled())
            beginTrackEntry()
    }

    function formatTime(seconds) {
        const safeSeconds = Math.max(0, Math.floor(Number(seconds) || 0))
        const minutes = Math.floor(safeSeconds / 60)
        const remainder = safeSeconds % 60
        return minutes + ":" + (remainder < 10 ? "0" : "") + remainder
    }

    function requestTrackPalette() {
        const cached = cachedPalette(albumArtUrl)
        if (cached !== "") {
            trackPaletteGeneration += 1
            coverColorUrl = albumArtUrl
            applyTrackPalette(cached)
            return
        }
        if (trackPaletteProcess.running)
            return
        trackPaletteGeneration += 1
        coverColorUrl = albumArtUrl
        paletteProcessUrl = albumArtUrl
        trackPaletteProcess.running = true
    }

    // The palette for the cover on screen is applied or known: no Matugen
    // run for this cover is pending (a run for an older cover may be).
    function trackPaletteSettled() {
        return coverColorUrl === albumArtUrl
            && !(trackPaletteProcess.running && paletteProcessUrl === albumArtUrl)
    }

    function cachedPalette(url) {
        return url !== "" && Object.prototype.hasOwnProperty.call(paletteCache, url) ? paletteCache[url] : ""
    }

    // Keeps only the three roles applyTrackPalette reads, for 24 covers.
    function rememberPalette(url, jsonText) {
        if (url === "")
            return
        let colors
        try {
            colors = JSON.parse(jsonText).colors || {}
        } catch (error) {
            return
        }
        const kept = {}
        for (const name of ["primary", "secondary", "tertiary"]) {
            const color = colors[name]?.default?.color
            if (!color)
                return
            kept[name] = { default: { color: color } }
        }
        if (!Object.prototype.hasOwnProperty.call(paletteCache, url)) {
            paletteCacheOrder.push(url)
            if (paletteCacheOrder.length > 24)
                delete paletteCache[paletteCacheOrder.shift()]
        }
        paletteCache[url] = JSON.stringify({ colors: kept })
    }

    // spotifast saves its queue in its session file: the first row is the
    // track a "next" swipe will bring, so its cover and palette are prepared
    // ahead of time. Other players simply skip this.
    function readSpotifastSession(text) {
        if (!trackUrl.startsWith("spotify:track:"))
            return
        let session = null
        try {
            session = JSON.parse(text)
        } catch (error) {
        }
        if (!session || session.last_track !== trackUrl) {
            // The session is saved shortly after a track change.
            if (spotifastSessionTries < 5) {
                spotifastSessionTries += 1
                spotifastSessionTimer.restart()
            }
            return
        }
        const rows = Array.isArray(session.last_queue_rows) ? session.last_queue_rows : []
        const next = rows.find(row => row && row.uri !== trackUrl)
        let best = null
        for (const image of next?.album?.images || []) {
            if (image && typeof image.url === "string" && (!best || (image.width || 0) > (best.width || 0)))
                best = image
        }
        nextArtUrl = best && /^https:\/\/i\.scdn\.co\/image\/[A-Za-z0-9]+$/.test(best.url) ? best.url : ""
    }

    function preloadNextPalette() {
        if (nextArtUrl === "" || nextPaletteProcess.running || cachedPalette(nextArtUrl) !== "")
            return
        nextPaletteProcess.url = nextArtUrl
        nextPaletteProcess.running = true
    }

    onNextArtUrlChanged: preloadNextPalette()

    onAlbumArtUrlChanged: {
        if (albumArtUrl !== "") {
            if (lastArtUrl !== "" && lastArtUrl !== albumArtUrl)
                previousArtUrl = lastArtUrl
            lastArtUrl = albumArtUrl
        }
        requestTrackPalette()
    }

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

    // Super + three-finger swipe changes track, and only where the track is
    // on screen: the collapsed music view or the expanded player.
    readonly property bool trackSwipeAllowed: musicPlaying && shown && !disconnecting
        && (mode === "music" || mode === "player")

    function startSwipe() {
        if (!trackSwipeAllowed) {
            swipeGestureActive = false
            return
        }
        if (trackUrl.startsWith("spotify:track:") && !spotifastSessionTimer.running)
            spotifastSession.reload()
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
        if (!trackSwipeAllowed) {
            swipeOffset = 0
            return
        }
        swipeReturnAnimation.stop()
        swipeOffset = Math.max(-card.width, Math.min(card.width, offset))
    }

    function finishSwipe(offset) {
        if (!trackSwipeAllowed) {
            swipeGestureActive = false
            if (swipeOffset !== 0)
                swipeReturnAnimation.restart()
            return
        }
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

    onOsdShownKindChanged: {
        if (shown && mode === "osd" && !entranceAnimation.running && !exitAnimation.running && !disconnecting)
            applyCardGeometry()
    }

    onTimerActiveChanged: {
        if (shown && mode === "music" && !entranceAnimation.running && !exitAnimation.running && !disconnecting)
            applyCardGeometry()
    }

    onBacklightDeviceChanged: if (shown && mode === "control") applyCardGeometry()

    onSystemPanelChanged: if (systemPanel) refreshQuickToggles()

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
    onTrackUrlChanged: {
        lyricsDebounce.restart()
        nextArtUrl = ""
        spotifastSessionTries = 0
        if (trackUrl.startsWith("spotify:track:"))
            spotifastSessionTimer.restart()
    }

    Component.onCompleted: {
        setClickOutsideBind(false)
        applySystemPalette(systemCss)
        specialProbe.running = true
        if (barMode)
            barProbe.running = true
        if (idleClockEnabled || barMode)
            shown = true
    }
    onBarModeChanged: {
        if (barMode) {
            barProbe.running = true
            if (!shown)
                shown = true
            else
                applyCardGeometry()
        } else if (!musicPlaying && !manualRequested && !connectionNotice && !pinnedOpen && !expanded) {
            releaseIsland()
        } else {
            applyCardGeometry()
        }
    }
    onRestYChanged: {
        if (shown && !entranceAnimation.running && !exitAnimation.running && !disconnecting)
            card.y = restY
    }

    // Finds Waybar's bar so the island is centred on it.
    function readBarGeometry(text) {
        let monitors
        try {
            monitors = JSON.parse(text)
        } catch (error) {
            return
        }
        const own = island.screen ? island.screen.name : ""
        const names = Object.keys(monitors).sort((a, b) => (b === own) - (a === own))
        for (const name of names) {
            const levels = monitors[name].levels || {}
            for (const level in levels) {
                for (const layer of levels[level]) {
                    if (layer.namespace === "waybar" && layer.y < 200 && layer.h > 0 && layer.h < 200) {
                        barCenterY = layer.y + layer.h / 2
                        return
                    }
                }
            }
        }
    }

    onExpandedChanged: {
        pointerVisited = expanded && hovered
        if (!expanded)
            panel = ""
        if (!expanded && noticeTitle !== "")
            noticeTimer.restart()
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
            if (cavaWanted && !cavaProcess.running)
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
        function controlCenter() { root.togglePanel("control") }
        function calendar() { root.togglePanel("calendar") }
        function overview() { root.togglePanel("overview") }
        function lyrics() { root.togglePanel("lyrics") }
        function startTimer(minutes: real) { root.startTimer(minutes * 60) }
        function toggleTimer() { root.toggleTimer() }
        function cancelTimer() { root.cancelTimer() }
        function toggleCaffeine() { root.caffeine = !root.caffeine }
        function notice(title: string, detail: string) {
            root.showNotice("bell", title, detail, root.toneFor("#0a84ff"))
        }
        function toggleIdleClock() {
            const next = Object.assign({}, root.config)
            next.idleClock = !root.idleClockEnabled
            root.config = next
        }
        function focusWorkspace(id: int) { root.focusWorkspace(id) }
        function toggleSpecial(name: string) { root.toggleSpecial(name) }
        // Collapsed view: music, timer, clock, device, workspaces, or "" (automatic).
        // An unknown name changes nothing: `view ?` just reports the current view.
        function view(name: string): string {
            if (name === "" || ["music", "timer", "clock", "device", "workspaces"].includes(name))
                root.viewChoice = name
            return root.mode
        }
        function stepView(step: int): string { root.stepView(step); return root.mode }
        // Sent by the temporary click bind (see setClickOutsideBind).
        function clickOutside() { root.clickOutside() }
        function toggleBarMode() {
            const next = Object.assign({}, root.config)
            next.barMode = !root.barMode
            root.config = next
        }
        function swipeStart() { root.startSwipe() }
        function swipeTo(offset: int) { root.moveSwipeTo(offset) }
        function swipeFinish(offset: int) { root.finishSwipe(offset) }
        function swipeCancel() { root.cancelSwipe() }
        // Plain three-finger swipe: change the collapsed view (see swipeView).
        function viewSwipe(offset: int) { root.swipeView(offset) }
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
            if (root.fastPolls > 0)
                root.fastPolls -= 1
            const initialScan = root.firstPoll
            const lines = output.text.trim().split("\n").filter(line => line.length > 0)
            if (lines.length > 0 && !initialScan && !lines.every(line => line === "SCAN_ERROR")) {
                // Audio is rerouted right after a Bluetooth change: no OSD for it.
                root.osdArmed = false
                osdArmTimer.restart()
            }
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

    // Playback state comes from MPRIS signals (same rule as `playerctl -a
    // status`: any player playing / any player playing or paused) instead of
    // spawning playerctl every 1.5 s. It is not applied during the katana cut.
    readonly property bool mprisPlaying: Mpris.players.values.some(player => player.isPlaying)
    readonly property bool mprisAvailable: Mpris.players.values.some(player =>
        player.playbackState === MprisPlaybackState.Playing || player.playbackState === MprisPlaybackState.Paused)
    // Player playerctld would target: the one playing, else a paused one.
    // With several players playing, prefer the one whose track is on screen,
    // so position (and the lyrics synced to it) match the shown metadata.
    readonly property var activeMprisPlayer: Mpris.players.values.find(player => player.isPlaying && player.trackTitle === trackTitle)
        || Mpris.players.values.find(player => player.isPlaying)
        || Mpris.players.values.find(player => player.playbackState === MprisPlaybackState.Playing
            || player.playbackState === MprisPlaybackState.Paused)
        || null
    onMprisPlayingChanged: if (!playbackTimer.running) syncPlayback()
    onMprisAvailableChanged: if (!playbackTimer.running) syncPlayback()
    // A track change announced over MPRIS refreshes the metadata at once;
    // the periodic playerctl refresh is only a fallback.
    readonly property string mprisTrack: Mpris.players.values
        .map(player => player.trackTitle + "\u001f" + player.trackArtist + "\u001f" + player.trackArtUrl).join("\u001e")
    onMprisTrackChanged: if (mediaAvailable) trackChangeRefreshTimer.restart()
    function syncPlayback() {
        if (disconnecting)
            return
        musicPlaying = mprisPlaying
        mediaAvailable = mprisAvailable
        if (predictedPlaying === musicPlaying)
            predictedPlaying = undefined
    }

    Process {
        id: metadataWatcher
        command: ["playerctl", "metadata", "--format", "{{title}}\u001f{{artist}}\u001f{{mpris:artUrl}}\u001f{{mpris:length}}\u001f{{xesam:url}}"]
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
            root.trackUrl = fields[4] || ""
            if (root.waitingForTrackMetadata) {
                // A cached palette makes this immediate: the content enters
                // while the new gradient fades in.
                if (root.trackPaletteSettled())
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
        command: [Quickshell.shellDir + "/matugen-palette.sh", root.paletteProcessUrl]
        stdout: StdioCollector { id: trackPaletteOutput }
        onExited: exitCode => {
            const url = root.paletteProcessUrl
            const text = trackPaletteOutput.text.trim()
            if (exitCode === 0)   // 3: theme colour stand-in, not cached
                root.rememberPalette(url, text)
            if (url !== root.albumArtUrl) {
                if (root.coverColorUrl !== root.albumArtUrl)
                    root.requestTrackPalette()
                return
            }
            if (!root.applyTrackPalette(text) && root.waitingForTrackMetadata)
                trackMetadataTimeout.restart()
        }
    }

    Process {
        id: nextPaletteProcess
        property string url: ""
        command: [Quickshell.shellDir + "/matugen-palette.sh", url]
        stdout: StdioCollector { id: nextPaletteOutput }
        onExited: exitCode => {
            if (exitCode === 0)
                root.rememberPalette(url, nextPaletteOutput.text.trim())
            if (root.nextArtUrl !== url)
                root.preloadNextPalette()
        }
    }

    FileView {
        id: spotifastSession
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/spotifast/session.json"
        printErrors: false
        onLoaded: root.readSpotifastSession(text())
    }

    Timer {
        id: spotifastSessionTimer
        interval: 1200
        onTriggered: spotifastSession.reload()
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
    // ── Special workspace (Super+A, "special:magic") ───────────────────────
    // Name of the special workspace open on this island's monitor, "" when
    // none. The pill does not show it: it keeps pointing at the workspace
    // underneath (the one Super+A returns to), and clicking that closes it.
    property string specialWorkspace: ""
    readonly property bool specialOpen: specialWorkspace !== ""
    // While it is open the workspace underneath is drawn in Matugen's
    // tertiary tone (pink by default) instead of lavender, and the island's
    // rim takes the same tone, so it never looks like the plain workspace.
    readonly property color specialAccent: colorFromCss(systemCss, "tertiary", "#efb8c8")
    readonly property color specialAccentText: colorFromCss(systemCss, "on_tertiary_fixed", "#31101d")
    function specialName(name) {
        return String(name || "").replace(/^special:/, "")
    }
    // activespecial>>special:magic,eDP-1 when it opens, >>,eDP-1 when it closes.
    function applySpecialEvent(data) {
        const comma = data.lastIndexOf(",")
        const monitor = comma >= 0 ? data.slice(comma + 1) : ""
        if (island.screen && monitor !== "" && monitor !== island.screen.name)
            return
        const name = specialName(comma >= 0 ? data.slice(0, comma) : data)
        if (name === specialWorkspace)
            return
        specialWorkspace = name
    }
    function readSpecialWorkspace(text) {
        let monitors
        try {
            monitors = JSON.parse(text)
        } catch (error) {
            return
        }
        if (!Array.isArray(monitors))
            return
        const own = island.screen ? island.screen.name : ""
        const monitor = monitors.find(entry => entry.name === own) || monitors.find(entry => entry.focused) || monitors[0]
        specialWorkspace = monitor && monitor.specialWorkspace ? specialName(monitor.specialWorkspace.name) : ""
    }
    function toggleSpecial(name) {
        const target = specialName(name || specialWorkspace)
        // Only plain names reach the dispatcher.
        if (!/^[A-Za-z0-9_-]+$/.test(target))
            return
        Hyprland.dispatch(Hyprland.usingLua
            ? "hl.dsp.workspace.toggle_special(\"" + target + "\")"
            : "togglespecialworkspace " + target)
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial")
                root.applySpecialEvent(event.data)
        }
    }
    Process {
        id: specialProbe
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector { id: specialProbeOutput }
        onExited: root.readSpecialWorkspace(specialProbeOutput.text)
    }

    // Waybar (re)opening can change its height: measure it again.
    Connections {
        target: Hyprland
        enabled: root.barMode
        function onRawEvent(event) {
            if ((event.name === "openlayer" || event.name === "closelayer") && event.data === "waybar")
                barProbeDelay.restart()
        }
    }
    Timer {
        id: barProbeDelay
        interval: 400
        onTriggered: barProbe.running = true
    }
    Process {
        id: barProbe
        command: ["hyprctl", "layers", "-j"]
        stdout: StdioCollector { id: barProbeOutput }
        onExited: root.readBarGeometry(barProbeOutput.text)
    }

    // ── Workspace overview: the apps open on each workspace ────────────────
    // Read from `hyprctl clients -j` when the overview opens and, while it is
    // open, whenever a window opens, closes or moves.
    property var workspaceApps: ({})
    property bool workspaceAppsReady: false
    readonly property bool overviewOpen: mode === "overview"
    onOverviewOpenChanged: if (overviewOpen) clientsProbe.running = true
    function appName(windowClass) {
        const last = String(windowClass || "").split(".").pop()
        const word = last.split(/[-_ ]/)[0]
        return word.length > 0 ? word.charAt(0).toUpperCase() + word.slice(1) : ""
    }
    function readWorkspaceApps(text) {
        let clients
        try {
            clients = JSON.parse(text)
        } catch (error) {
            return
        }
        if (!Array.isArray(clients))
            return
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
        workspaceApps = apps
        workspaceAppsReady = true
    }
    // A tile goes to its workspace; the one under an open special workspace
    // closes the special one, like the compact pill.
    function overviewPick(id) {
        if (specialOpen && id === workspaceId)
            toggleSpecial("")
        else
            focusWorkspace(id)
        closePanel()
    }
    Connections {
        target: Hyprland
        enabled: root.overviewOpen
        function onRawEvent(event) {
            if (["openwindow", "closewindow", "movewindow", "movewindowv2"].includes(event.name))
                clientsProbeDelay.restart()
        }
    }
    Timer {
        id: clientsProbeDelay
        interval: 150
        onTriggered: clientsProbe.running = true
    }
    Process {
        id: clientsProbe
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector { id: clientsProbeOutput }
        onExited: root.readWorkspaceApps(clientsProbeOutput.text)
    }
    Process {
        id: togglePlaybackProcess
        command: ["playerctl", "play-pause"]
        onExited: root.syncPlayback()
    }
    Process {
        id: playerModeWatcher
        command: ["sh", "-c", "printf '%s|%s' \"$(playerctl shuffle 2>/dev/null)\" \"$(playerctl loop 2>/dev/null)\""]
        stdout: StdioCollector { id: playerModeOutput }
        onExited: {
            const fields = playerModeOutput.text.split("|")
            root.shuffleMode = (fields[0] || "").trim()
            root.loopMode = (fields[1] || "").trim()
        }
    }
    Process {
        id: playerModeProcess
        onExited: if (!playerModeWatcher.running) playerModeWatcher.running = true
    }

    Process {
        id: toggleProcess
        stdout: StdioCollector { id: toggleOutput }
        onExited: {
            if (root.pendingToggles.length > 0) {
                command = root.pendingToggles[0]
                root.pendingToggles = root.pendingToggles.slice(1)
                root.toggleStarting = true
                Qt.callLater(() => {
                    root.toggleStarting = false
                    toggleProcess.running = true
                })
                return
            }
            const dnd = toggleOutput.text.match(/^dnd=(\w+)$/m)
            const night = toggleOutput.text.match(/^night=(\w+)$/m)
            root.dndState = dnd ? dnd[1] : "na"
            root.nightState = night ? night[1] : "na"
        }
    }
    Process { id: brightnessProcess; onExited: Qt.callLater(root.flushBrightness) }
    Process {
        id: timerSoundProcess
        command: ["pw-play", "/usr/share/sounds/freedesktop/stereo/complete.oga"]
    }
    // Caffeine: hypridle and logind honour systemd idle inhibitors. `cat` ends
    // when this pipe closes, so no lock or process outlives the shell.
    Process {
        running: root.caffeine
        stdinEnabled: true
        // If the inhibitor dies on its own, the toggle must not stay lit.
        onExited: if (root.caffeine) root.caffeine = false
        command: ["systemd-inhibit", "--what=idle", "--who=island-shell", "--why=Cafeína", "cat"]
    }

    Timer {
        interval: 250
        repeat: true
        running: root.timerActive && !root.timerPaused
        onTriggered: root.updateTimer()
    }
    Timer {
        id: noticeTimer
        interval: 6000
        onTriggered: root.dismissNotice()
    }

    Process {
        id: cavaProcess
        command: ["cava", "-p", Quickshell.shellDir + "/cava.conf"]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root.updateSpectrum(data)
        }
    }

    // Safety net: if the cut is interrupted (an entrance, morph or effect
    // stopped midway), finish the disconnect anyway so Bluetooth polling,
    // which is paused during the cut, always resumes.
    Timer {
        id: disconnectWatchdog
        interval: 3000
        onTriggered: {
            if (!root.disconnecting)
                return
            console.warn("island: disconnect animation did not finish; recovering")
            island.disconnectEffect.reset()
            root.finishDisconnect()
        }
    }

    // BlueZ signals connection changes through Quickshell.Bluetooth: the
    // watcher script runs right away and a few more times while profiles
    // settle, then only every 15 s as a safety net. Without the service
    // (no adapter) it keeps polling every 2.5 s.
    readonly property string bluetoothConnected: Bluetooth.devices.values
        .filter(device => device.connected).map(device => device.address).sort().join(",")
    property int fastPolls: 0
    onBluetoothConnectedChanged: {
        fastPolls = 4
        if (disconnecting || watcher.running || firstPoll)
            return
        pollTimer.stop()
        bluetoothEventScan.restart()
    }
    Timer {
        id: bluetoothEventScan
        interval: 300
        onTriggered: if (!root.disconnecting && !watcher.running) watcher.running = true
    }
    Timer {
        id: pollTimer
        interval: root.firstPoll || root.fastPolls > 0 || !Bluetooth.defaultAdapter ? 2500 : 15000
        running: true
        repeat: false
        onTriggered: watcher.running = true
    }
    Timer {
        id: hideTimer
        interval: 4500
        onTriggered: {
            if (root.hovered && !root.connectionNotice) {
                restart()
                return
            }
            root.manualRequested = false
            root.connectionNotice = false
            if (!root.musicPlaying && !root.pinnedOpen && !root.hovered)
                root.releaseIsland()
        }
    }
    Timer {
        id: playbackTimer   // first sync after start-up, and after the cut
        interval: 1500
        running: true
        repeat: false
        onTriggered: root.syncPlayback()
    }
    Timer {
        id: metadataTimer
        interval: 10000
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
        onTriggered: metadataWatcher.running ? restart() : root.refreshMetadata()
    }
    Timer {
        id: positionTimer
        // Reading MPRIS is cheap, so sample every second. Quickshell does not
        // push Position continuously: emitting positionChanged() makes it
        // re-extrapolate before we read. playerctl is only the fallback for
        // players without Position / Shuffle / LoopStatus support.
        interval: 1000
        running: root.musicPlaying
        repeat: true
        onTriggered: {
            const player = root.activeMprisPlayer
            if (player && player.positionSupported) {
                player.positionChanged()
                const position = Number(player.position)
                if (Number.isFinite(position)) {
                    root.trackPosition = position
                    root.positionSampledAt = Date.now()
                    root.updateLyricIndex()
                }
            } else if (!positionWatcher.running) {
                positionWatcher.running = true
            }
            if (root.mode === "player") {
                if (player && player.shuffleSupported && player.loopSupported) {
                    root.shuffleMode = player.shuffle ? "On" : "Off"
                    root.loopMode = player.loopState === MprisLoopState.Track ? "Track"
                        : player.loopState === MprisLoopState.Playlist ? "Playlist" : "None"
                } else if (!playerModeWatcher.running) {
                    playerModeWatcher.running = true
                }
            }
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
        // Bezier fitted to a slightly under-damped spring: quick start, a small
        // overshoot and a long settle.
        // Targets are set by startMorph() right before each run.
        NumberAnimation { id: morphWidth; target: card; property: "width"; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.24, 1.14, 0.36, 1, 1, 1] }
        NumberAnimation { id: morphHeight; target: card; property: "height"; duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.26, 1.1, 0.38, 1, 1, 1] }
        NumberAnimation { id: morphRadius; target: card; property: "radius"; duration: 380; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
        id: entranceAnimation
        NumberAnimation { target: card; property: "y"; from: -88; to: root.restY; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
        NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 180 }
        // Size targets are set by playEntrance() right before each run.
        NumberAnimation { id: entranceWidth; target: card; property: "width"; from: 46; duration: 480; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        NumberAnimation { id: entranceHeight; target: card; property: "height"; from: 46; duration: 360; easing.type: Easing.OutCubic }
        NumberAnimation { id: entranceRadius; target: card; property: "radius"; from: 23; duration: 360; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: 100 }
            NumberAnimation { target: root; property: "detailsBaseOpacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
        }
        onFinished: {
            if (root.disconnecting)
                island.disconnectEffect.play()
            else if (root.shown) {
                card.y = root.restY   // restY may have changed during the entrance
                root.applyCardGeometry()   // and so may the view: settle on its size
            }
        }
    }

    SequentialAnimation {
        id: exitAnimation
        ParallelAnimation {
            NumberAnimation { target: card; property: "width"; to: 46; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: card; property: "height"; to: 46; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: card; property: "radius"; to: 23; duration: 250; easing.type: Easing.InOutCubic }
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
            // Never swap the OSD (e.g. the clickable workspaces) away from
            // under the pointer; leaving the island restarts this timer.
            if (root.hovered) {
                restart()
                return
            }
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
        onTriggered: {
            root.recordVolumeBaseline()
            root.osdArmed = true
        }
    }

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() {
            root.osdArmed = false
            osdArmTimer.restart()
        }
    }

    // Only a change on the same output is a volume change. Switching outputs
    // (earbuds in or out) just records the new output's level silently.
    // Record the current output's level without showing anything, so the
    // first real change on a new (or the start-up) sink is compared against it.
    function recordVolumeBaseline() {
        const sink = Pipewire.defaultAudioSink
        if (!sink || !sink.audio)
            return
        osdSinkId = sink.id
        osdLastVolume = sink.audio.volume
        osdLastMuted = sink.audio.muted
    }

    function volumeMaybeChanged() {
        const sink = Pipewire.defaultAudioSink
        if (!sink || !sink.audio)
            return
        const volume = sink.audio.volume
        const muted = sink.audio.muted
        const sameSink = sink.id === osdSinkId
        const changed = Math.abs(volume - osdLastVolume) > 0.001 || muted !== osdLastMuted
        osdSinkId = sink.id
        osdLastVolume = volume
        osdLastMuted = muted
        if (sameSink && changed)
            showOsd("volume", volume, muted)
    }

    Connections {
        target: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
        function onVolumeChanged() { root.volumeMaybeChanged() }
        function onMutedChanged() { root.volumeMaybeChanged() }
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
        onLoaded: brightnessFile.reload()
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
            root.checkLaptopBattery()
        }
    }

    Connections {
        target: UPower.displayDevice
        function onPercentageChanged() { root.checkLaptopBattery() }
    }

    // ── Workspaces ─────────────────────────────────────────────────────────
    // Regular workspaces only; special ones have negative ids.
    readonly property int workspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
    readonly property var workspaceIds: {
        // 1-5 are always shown, like Waybar's persistent-workspaces.
        const ids = [1, 2, 3, 4, 5]
        for (const workspace of Hyprland.workspaces.values)
            if (workspace.id > 0 && !ids.includes(workspace.id))
                ids.push(workspace.id)
        // At most 12, and the focused one is never the one cut off.
        const others = ids.filter(id => id !== workspaceId).sort((a, b) => a - b)
            .slice(0, workspaceId > 0 ? 11 : 12)
        if (workspaceId > 0)
            others.push(workspaceId)
        return others.sort((a, b) => a - b)
    }
    // While the island already rests as the workspace pill (bar mode) the
    // pill itself animates; otherwise the change shows as an OSD.
    onWorkspaceIdChanged: if (workspaceId > 0 && mode !== "workspaces") showOsd("workspace", 0, false)
    readonly property color waybarPrimary: colorFromCss(systemCss, "primary", "#cfbdfe")
    // Hyprland 0.57+ with hyprland.lua takes Lua dispatchers, classic
    // configs the old syntax; Quickshell tells which one is in use.
    // Hyprland can toggle back and forth when asked for the current
    // workspace, so that request is skipped. Right after a switch the focused
    // workspace may not be updated yet: compare with the last request then.
    property int requestedWorkspace: -1
    Timer { id: workspaceRequestTimer; interval: 700 }
    function focusWorkspace(id) {
        // The id ends up inside Lua code for Hyprland: only plain integers.
        id = Number(id)
        if (!Number.isInteger(id) || id <= 0)
            return
        const current = workspaceRequestTimer.running ? requestedWorkspace : workspaceId
        if (id === current)
            return
        requestedWorkspace = id
        workspaceRequestTimer.restart()
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({ workspace = " + id + " })" : "workspace " + id)
    }
    readonly property var kanjiNumbers: ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
    function workspaceLabel(id) { return id >= 1 && id <= 10 ? kanjiNumbers[id - 1] : String(id) }
    // Waybar's colours (matugen colors.css, already loaded as systemCss).
    readonly property color waybarOutline: colorFromCss(systemCss, "outline", "#948f99")
    readonly property color waybarActive: {
        const c = Qt.color(colorFromCss(systemCss, "primary_fixed", "#e8ddff"))
        return Qt.rgba(c.r, c.g, c.b, 0.75)
    }
    readonly property color waybarActiveText: colorFromCss(systemCss, "background", "#141218")
    // The pill width only depends on how many workspaces there are.
    readonly property int workspaceSlots: workspaceIds.length
    onWorkspaceSlotsChanged: {
        if (shown && (mode === "workspaces" || mode === "overview"
                || (mode === "osd" && osdShownKind === "workspace")))
            applyCardGeometry()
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
        implicitHeight: 440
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
        // Normal: below Waybar's reserved space. Bar mode: on top of the bar.
        exclusionMode: root.barMode ? ExclusionMode.Ignore : ExclusionMode.Normal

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
            y: Math.ceil(card.y + 1)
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
        WlrLayershell.keyboardFocus: root.systemPanel && root.shown
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        // Clicking anywhere else (or Escape) closes the system panels. Their
        // focus grab also takes the keyboard, so the player, lyrics and
        // earbud panels do without it: they never take focus and fold once
        // the pointer has been away for a moment (autoFoldTimer).
        HyprlandFocusGrab {
            windows: [island]
            active: root.systemPanel && root.shown
            onCleared: if (root.systemPanel) root.closePanel()
        }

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
            transformOrigin: Item.Top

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
            width: 46
            height: 46
            radius: 23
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
            transformOrigin: Item.Top
            focus: true
            Keys.onEscapePressed: root.closePanel()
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
                    else if ((root.osdSummoned || root.osdKind !== "") && !osdTimer.running)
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
                    else
                        root.primaryAction()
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
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                    GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.015) }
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

            // Ambient light from the cover's accent, pooled around the artwork.
            RadialGradient {
                id: ambientGlow
                anchors.fill: parent
                readonly property bool lit: root.tideTheme && root.musicPlaying
                    && (root.mode === "player" || root.mode === "lyrics" || root.mode === "music")
                opacity: lit ? (root.mode === "music" ? 0.7 : 1) : 0
                visible: opacity > 0
                horizontalOffset: -width * 0.36
                horizontalRadius: width * 0.62
                verticalRadius: Math.max(height * 0.95, 60)
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.26) }
                    GradientStop { position: 0.55; color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.08) }
                    GradientStop { position: 1; color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0) }
                }
                layer.enabled: visible
                layer.effect: OpacityMask { maskSource: roundedViewportMask }
                Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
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

                        // ── Compact: workspaces (bar mode resting pill) ────────
                        Item {
                            anchors.fill: parent
                            readonly property bool activeContent: root.mode === "workspaces"
                            visible: activeContent || opacity > 0
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            WorkspaceRow {
                                shell: root
                                anchors.centerIn: parent
                            }
                        }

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

                        // ── Compact: OSD (icon and percentage, ring on the right) ─
                        Item {
                            id: osdView
                            anchors.fill: parent
                            anchors.leftMargin: 17
                            anchors.rightMargin: 9
                            readonly property bool activeContent: root.mode === "osd"
                            readonly property bool isPower: root.osdShownKind === "power"
                            readonly property bool isWorkspace: root.osdShownKind === "workspace"
                            readonly property real shownValue: root.osdMuted ? 0 : Math.min(1, root.osdValue)
                            readonly property color accent: isPower
                                ? root.batteryColorFor(root.osdValue * 100)
                                : root.tideTheme ? "white" : root.themePrimary
                            visible: activeContent || opacity > 0
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                            IslandIcon {
                                id: osdIcon
                                visible: !osdView.isWorkspace
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                size: 20
                                color: osdView.isPower ? osdView.accent : root.themeOnSurface
                                name: root.osdShownKind === "brightness" ? "brightness"
                                    : osdView.isPower ? "bolt"
                                    : root.osdMuted || root.osdValue <= 0.001 ? "volumeMute"
                                    : root.osdValue < 0.5 ? "volumeLow" : "volumeHigh"
                                onNameChanged: osdIconPop.restart()
                                NumberAnimation {
                                    id: osdIconPop
                                    target: osdIcon; property: "scale"
                                    from: 0.75; to: 1; duration: 260
                                    easing.type: Easing.OutBack; easing.overshoot: 2.2
                                }
                            }

                            Text {
                                textFormat: Text.PlainText
                                anchors.left: osdIcon.right
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !osdView.isWorkspace
                                text: osdView.isPower ? (UPower.onBattery ? "Con batería" : "Cargando")
                                    : root.osdMuted ? "Silencio" : Math.round(root.osdValue * 100) + "%"
                                color: root.themeOnSurface
                                font.family: root.uiFont
                                font.pixelSize: osdView.isPower ? 13 : 15
                                font.weight: Font.DemiBold
                                font.features: { "tnum": 1 }
                            }

                            LevelRing {
                                visible: !osdView.isWorkspace
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28
                                height: 28
                                value: osdView.shownValue
                                color: osdView.accent
                                trackColor: Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.16)
                                Text {
                                    textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    visible: osdView.isPower
                                    text: Math.round(root.osdValue * 100)
                                    color: root.themeOnSurface
                                    font.family: root.uiFont
                                    font.pixelSize: root.osdValue >= 0.995 ? 8 : 10
                                    font.weight: Font.Bold
                                }
                            }

                            WorkspaceRow {
                                shell: root
                                visible: osdView.isWorkspace
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: -4
                            }
                        }

                        // ── Compact: running timer ─────────────────────────────
                        Row {
                            anchors.centerIn: parent
                            spacing: 10
                            readonly property bool activeContent: root.mode === "timer"
                            visible: activeContent || opacity > 0
                            opacity: activeContent ? (root.timerPaused ? 0.55 : 1) : 0
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            LevelRing {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22; height: 22
                                thickness: 3
                                value: root.timerFraction
                                color: root.toneFor("#ff9f0a")
                            }
                            Text {
                                textFormat: Text.PlainText
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.formatTime(root.timerSeconds)
                                color: root.toneFor("#ff9f0a")
                                font.family: root.uiFont
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                                font.features: { "tnum": 1 }
                            }
                        }

                        // ── Compact: notice ────────────────────────────────────
                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: 11
                            anchors.rightMargin: 24
                            readonly property bool activeContent: root.mode === "notice"
                            visible: activeContent || opacity > 0
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                            Rectangle {
                                id: noticeChip
                                anchors.verticalCenter: parent.verticalCenter
                                width: 38; height: 38; radius: 19
                                antialiasing: true
                                color: Qt.rgba(root.noticeColor.r, root.noticeColor.g, root.noticeColor.b, 0.18)
                                IslandIcon {
                                    id: noticeGlyph
                                    anchors.centerIn: parent
                                    name: root.noticeIcon
                                    size: 20
                                    color: root.noticeColor
                                }
                                SequentialAnimation {
                                    running: root.mode === "notice"
                                    loops: 3
                                    NumberAnimation { target: noticeGlyph; property: "rotation"; to: 14; duration: 90 }
                                    NumberAnimation { target: noticeGlyph; property: "rotation"; to: -14; duration: 160 }
                                    NumberAnimation { target: noticeGlyph; property: "rotation"; to: 0; duration: 110 }
                                    PauseAnimation { duration: 500 }
                                }
                            }
                            Column {
                                anchors.left: noticeChip.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    width: parent.width
                                    text: root.noticeText
                                    textFormat: Text.PlainText
                                    color: root.themeOnSurface
                                    font.family: root.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    visible: text !== ""
                                    text: root.noticeDetail
                                    textFormat: Text.PlainText
                                    color: root.themeOnSurfaceVariant
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        // ── Large panels ───────────────────────────────────────
                        PanelView {
                            width: 420
                            height: root.backlightDevice !== "" ? 384 : 334
                            active: root.mode === "control"
                            content: Component { ControlCenter { shell: root } }
                        }
                        PanelView {
                            width: 380
                            height: 340
                            active: root.mode === "calendar"
                            content: Component { CalendarView { shell: root } }
                        }
                        PanelView {
                            width: 460
                            height: 340
                            active: root.mode === "lyrics"
                            content: Component { LyricsView { shell: root } }
                        }
                        PanelView {
                            width: root.overviewWidth()
                            height: root.overviewHeight()
                            active: root.mode === "overview"
                            content: Component { WorkspaceOverview { shell: root } }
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
                                    textFormat: Text.PlainText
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
                                        textFormat: Text.PlainText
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
                                    textFormat: Text.PlainText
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
                        // Minimal: the current lyric line alone; without one
                        // (no synced lyrics, or an instrumental gap) the cover
                        // and the title. The card is sized to fit (musicPillWidth).
                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: root.showingLyricLine ? 18 : 8
                            anchors.rightMargin: 18
                            readonly property bool activeContent: root.mode === "music"
                            visible: activeContent || opacity > 0
                            enabled: activeContent
                            opacity: activeContent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            Item {
                                id: pillCover
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.showingLyricLine ? 0 : root.musicCoverSize
                                height: root.musicCoverSize
                                opacity: root.showingLyricLine ? 0 : 1
                                visible: opacity > 0
                                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: height / 2
                                    antialiasing: true
                                    color: Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.12)
                                    IslandIcon {
                                        anchors.centerIn: parent
                                        name: "music"
                                        size: 16
                                        color: root.themeOnSurface
                                        opacity: 0.7
                                    }
                                }
                                Rectangle { id: pillCoverMask; anchors.fill: parent; radius: height / 2; visible: false }
                                OpacityMask {
                                    anchors.fill: parent
                                    source: coverThumbnail
                                    maskSource: pillCoverMask
                                    visible: coverThumbnail.status === Image.Ready
                                }
                            }

                            FadingText {
                                anchors.left: pillCover.right
                                anchors.leftMargin: root.showingLyricLine ? 0 : 10
                                anchors.right: pillTimer.visible ? pillTimer.left : parent.right
                                anchors.rightMargin: pillTimer.visible ? 12 : 0
                                anchors.verticalCenter: parent.verticalCenter
                                height: 18
                                text: root.musicPillText
                                color: root.themeOnSurface
                                fontFamily: root.uiFont
                                pixelSize: 13
                                weight: Font.DemiBold
                            }

                            LevelRing {
                                id: pillTimer
                                visible: root.timerActive
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20; height: 20
                                thickness: 3
                                value: root.timerFraction
                                color: root.toneFor("#ff9f0a")
                            }
                        }

                        // ── Expanded: media player ─────────────────────────────
                        Item {
                            id: mediaExpanded
                            anchors.fill: parent
                            anchors.margins: 18
                            readonly property bool activeContent: root.mode === "player"
                            readonly property real progress: seekMouse.pressed ? seekMouse.fraction : root.trackLength > 0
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

                                // Same URL and sourceSize as coverThumbnail, so
                                // Qt's image cache hands it over at once.
                                Repeater {
                                    id: coverPreloads
                                    model: 2
                                    Image {
                                        required property int index
                                        source: index === 0 ? root.previousArtUrl : root.nextArtUrl
                                        sourceSize: Qt.size(256, 256)
                                        asynchronous: true
                                        visible: false
                                        width: 1; height: 1
                                    }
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
                                    textFormat: Text.PlainText
                                    width: parent.width
                                    text: root.trackTitle || "Reproduciendo"
                                    color: root.themeOnSurface
                                    font.family: root.uiFont
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    textFormat: Text.PlainText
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
                                        preventStealing: true
                                        property real fraction: 0
                                        function track(x) { fraction = Math.max(0, Math.min(1, x / seekBar.width)) }
                                        onPressed: (mouse) => track(mouse.x)
                                        onPositionChanged: (mouse) => { if (pressed) track(mouse.x) }
                                        onReleased: root.seekToFraction(fraction)
                                    }
                                }

                                Item {
                                    width: parent.width
                                    height: 16
                                    Text {
                                        textFormat: Text.PlainText
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        text: root.formatTime(mediaExpanded.progress * root.trackLength)
                                        color: root.themeOnSurfaceVariant
                                        font.family: root.uiFont
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        font.features: { "tnum": 1 }
                                        opacity: 0.8
                                    }
                                    Text {
                                        textFormat: Text.PlainText
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        text: root.trackLength > 0 ? "\u2212" + root.formatTime(root.trackLength * (1 - mediaExpanded.progress)) : "—"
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
                                            onClicked: root.changeVolume(-0.05)
                                        }
                                        IslandButton {
                                            width: 28; height: 28
                                            icon: "volumeHigh"
                                            iconSize: 16
                                            label: "Subir volumen"
                                            foreground: root.themeOnSurfaceVariant
                                            onClicked: root.changeVolume(0.05)
                                        }
                                    }
                                }
                            }

                            SpectrumBars {
                                id: mediaSpectrum
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.topMargin: 10
                                width: root.playerCavaWidth()
                                height: 70
                                levels: root.cavaLevels
                                barCount: 12
                                gap: Math.max(2, width / 30)
                                maxHeight: height
                                minimumHeight: 4
                                amplitudeScale: height / 100
                                primary: root.tideTheme && !root.musicPlaying ? root.tideVioletPaused : root.accentPrimary
                                secondary: root.tideTheme && !root.musicPlaying ? root.tideVioletPaused : root.accentSecondary
                                tertiary: root.tideTheme && !root.musicPlaying ? root.tideVioletPaused : root.accentTertiary
                            }

                            // Playback modes and other panels, under the spectrum.
                            Row {
                                anchors.horizontalCenter: mediaSpectrum.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 10
                                spacing: 0
                                IslandButton {
                                    visible: root.shuffleMode !== ""
                                    width: 27; height: 28
                                    icon: "shuffle"; iconSize: 16
                                    label: "Reproducción aleatoria"
                                    active: root.shuffleMode === "On"
                                    foreground: root.themeOnSurfaceVariant
                                    accent: root.accentPrimary
                                    onClicked: root.toggleShuffle()
                                }
                                IslandButton {
                                    visible: root.loopMode !== ""
                                    width: 27; height: 28
                                    icon: root.loopMode === "Track" ? "repeatOne" : "repeat"; iconSize: 16
                                    label: "Repetir"
                                    active: root.loopMode === "Track" || root.loopMode === "Playlist"
                                    foreground: root.themeOnSurfaceVariant
                                    accent: root.accentPrimary
                                    onClicked: root.cycleLoop()
                                }
                                IslandButton {
                                    visible: root.lyricsSynced
                                    width: 27; height: 28
                                    icon: "lyrics"; iconSize: 16
                                    label: "Ver letra completa"
                                    foreground: root.themeOnSurfaceVariant
                                    onClicked: root.openPanel("lyrics")
                                }
                                IslandButton {
                                    width: 27; height: 28
                                    icon: "sliders"; iconSize: 16
                                    label: "Centro de control"
                                    foreground: root.themeOnSurfaceVariant
                                    onClicked: root.openPanel("control")
                                }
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
                                        textFormat: Text.PlainText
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
                                            textFormat: Text.PlainText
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
                                    textFormat: Text.PlainText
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
                                        textFormat: Text.PlainText
                                        anchors.left: parent.left
                                        text: "Batería"
                                        color: root.themeOnSurfaceVariant
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                    Text {
                                        textFormat: Text.PlainText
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
                border.width: root.specialOpen && !root.expanded ? 1.5 : 1
                border.color: root.specialOpen && !root.expanded ? root.specialAccent
                    : root.tideTheme ? Qt.rgba(1, 1, 1, 0.15)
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
