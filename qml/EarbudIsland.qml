pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import QtQuick
import Qt5Compat.GraphicalEffects
import "logic.js" as Logic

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
    // kept decoded (see coverPreloads in PlayerView) for an instant swipe.
    property string lastArtUrl: ""
    property string previousArtUrl: ""
    property string nextArtUrl: ""
    property int spotifastSessionTries: 0
    property real detailsBaseOpacity: 0
    property real trackPosition: 0
    property real trackLength: 0
    property var cavaLevels: []
    property real swipeOffset: 0
    property real swipeDirection: 0
    property bool swipeGestureActive: false
    // Shortest horizontal gesture that changes track / collapsed view.
    readonly property int trackSwipeThreshold: 56
    readonly property int viewSwipeThreshold: 60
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
    Config { id: settings }
    readonly property var config: settings.values
    readonly property bool idleClockEnabled: config.idleClock === true

    // ── Controllers ─────────────────────────────────────────────────────────
    // The non-visual logic lives in four controllers, each owning one area
    // (the header of each file says what): colours, workspaces, what the OSD
    // reacts to, and the countdown. This file keeps the state machine (which
    // view shows), the card's geometry and animations, the IPC and the window.
    // After each controller, its state and actions are forwarded under their
    // usual names, for the views (`shell.…`) and for this file.

    ThemeController {
        id: theme
        config: root.config
        onCoverAccentApplied: {
            if (theme.coverAccent && root.albumArtUrl !== "")
                root.requestTrackPalette()
        }
        // A cover palette has faded in. If a track swipe was waiting for it
        // (and it belongs to that swipe), the new track's content enters.
        onTrackPaletteFinished: {
            if (root.waitingForTrackMetadata
                    && root.trackTransitionGeneration === root.trackPaletteGeneration
                    && root.trackTransitionSwipeGeneration === root.swipeRequestGeneration
                    && root.trackPaletteSettled())
                root.beginTrackEntry()
        }
    }
    readonly property bool tideTheme: theme.tideTheme
    readonly property color tidePanel: theme.tidePanel
    readonly property color tideVioletPaused: theme.tideVioletPaused
    readonly property color themeSurface: theme.themeSurface
    readonly property color themeSurfaceLow: theme.themeSurfaceLow
    readonly property color themeOnSurface: theme.themeOnSurface
    readonly property color themeOnSurfaceVariant: theme.themeOnSurfaceVariant
    readonly property color themePrimary: theme.themePrimary
    readonly property color themeSecondary: theme.themeSecondary
    readonly property color themeTertiary: theme.themeTertiary
    readonly property color trackPrimary: theme.trackPrimary
    readonly property color trackSecondary: theme.trackSecondary
    readonly property color trackTertiary: theme.trackTertiary
    readonly property color nextTrackPrimary: theme.nextTrackPrimary
    readonly property color nextTrackSecondary: theme.nextTrackSecondary
    readonly property color nextTrackTertiary: theme.nextTrackTertiary
    readonly property real trackGradientProgress: theme.trackGradientProgress
    readonly property color accentPrimary: theme.accentPrimary
    readonly property color accentSecondary: theme.accentSecondary
    readonly property color accentTertiary: theme.accentTertiary
    readonly property color waybarPrimary: theme.waybarPrimary
    readonly property color waybarOutline: theme.waybarOutline
    readonly property color waybarActive: theme.waybarActive
    readonly property color waybarActiveText: theme.waybarActiveText
    readonly property color specialAccent: theme.specialAccent
    readonly property color specialAccentText: theme.specialAccentText
    function toneFor(tone) { return theme.toneFor(tone) }
    function blendTint(base, accent, amount) { return theme.blendTint(base, accent, amount) }
    function batteryColorFor(level) { return theme.batteryColorFor(level) }

    WorkspaceController {
        id: workspaces
        screenName: island.screen ? island.screen.name : ""
        barMode: root.barMode
        overviewOpen: root.mode === "overview"
    }
    readonly property int workspaceId: workspaces.workspaceId
    readonly property var workspaceIds: workspaces.workspaceIds
    readonly property bool specialOpen: workspaces.specialOpen
    readonly property var workspaceApps: workspaces.workspaceApps
    readonly property bool workspaceAppsReady: workspaces.workspaceAppsReady
    readonly property real barCenterY: workspaces.barCenterY
    function focusWorkspace(id) { workspaces.focusWorkspace(id) }
    function toggleSpecial(name) { workspaces.toggleSpecial(name) }
    function workspaceLabel(id) { return workspaces.workspaceLabel(id) }

    OsdController {
        id: osd
        config: root.config
        disconnecting: root.disconnecting
        onRequested: (kind, value, muted) => root.showOsd(kind, value, muted)
        onBatteryLow: (level, critical) => {
            root.showNotice("bolt", critical ? "Batería muy baja" : "Batería baja",
                "Queda un " + level + " %", theme.batteryColorFor(level))
        }
    }
    readonly property string backlightDevice: osd.backlightDevice
    readonly property real lastBrightness: osd.lastBrightness
    function setBrightness(level) { osd.setBrightness(level) }

    TimerController {
        id: countdown
        disconnecting: root.disconnecting
        onFinished: detail => {
            root.showNotice("timer", "Tiempo cumplido", detail, theme.toneFor("#ff9f0a"))
            if (root.config.timerSound !== false)
                timerSoundProcess.running = true
        }
        onRestored: {
            if (root.timerActive && !root.shown)
                root.shown = true
        }
    }
    readonly property int timerSeconds: countdown.timerSeconds
    readonly property bool timerActive: countdown.timerActive
    readonly property bool timerPaused: countdown.timerPaused
    readonly property real timerFraction: countdown.timerFraction

    // ── Theme ───────────────────────────────────────────────────────────────
    // The colours are the ThemeController's; the glass is the card's.
    readonly property bool glassBlur: tideTheme && config.blur !== false
    readonly property real glassOpacity: glassBlur ? config.glassOpacity : 0.94
    // Waybar's sizes are physical pixels; Qt scales this shell by
    // QT_SCALE_FACTOR (1.2 here), so convert them to logical pixels.
    // `barScale` (config) enlarges the collapsed bar relative to Waybar.
    readonly property real barScale: config.barScale
    readonly property real qtScale: Number(Quickshell.env("QT_SCALE_FACTOR")) || 1
    readonly property real wb: barScale / qtScale
    // Collapsed height = Waybar's workspace pill (41 px on screen).
    readonly property real compactHeight: 41 * wb

    // ── Bar mode ────────────────────────────────────────────────────────────
    // The island becomes the centre of the top bar: it sits on Waybar's bar,
    // rests as Waybar's workspace pill and morphs into music, OSD, notices and
    // panels from there. Waybar's own workspaces module is then left out.
    readonly property bool barMode: config.barMode === true
    // Never closer than 4 screen pixels to the top edge, even when the pill
    // is taller than Waybar's bar (barCenterY: see WorkspaceController).
    readonly property real restY: barMode ? Math.max(4 / qtScale, barCenterY / qtScale - compactHeight / 2) : 8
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
    function stepView(step) {
        const next = Logic.neighbourView(compactViews, baseView, step)
        if (next !== "")
            viewChoice = next === autoView ? "" : next
    }
    // Plain three-finger swipe, sent once when the gesture ends: left shows
    // the next view, right the previous one. Ignored while a panel is open.
    function swipeView(offset) {
        if (!shown || expanded || disconnecting || Math.abs(offset) < viewSwipeThreshold)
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
        interval: root.pointerVisited ? root.config.foldDelayMs : root.config.foldUntouchedMs
        running: root.config.autoFold !== false && root.expanded && root.shown
            && !root.hovered && !root.disconnecting
        onTriggered: root.closePanel()
    }
    // Which panel the expanded island shows: "", "control", "calendar" or
    // "lyrics". Empty means the player (or the device details).
    property string panel: ""
    // Switching panel (a shortcut, or a button inside one) is a new request:
    // its fold delay starts again instead of inheriting the previous panel's.
    onPanelChanged: if (autoFoldTimer.running) autoFoldTimer.restart()
    readonly property bool systemPanel: mode === "control" || mode === "calendar"
    readonly property var uiLocale: Qt.locale("es_ES")

    // ── Notices (timer finished, low battery, IPC messages) ────────────────
    property string noticeTitle: ""
    property string noticeIcon: "bell"
    property string noticeText: ""
    property string noticeDetail: ""
    property color noticeColor: "#ffffff"

    // ── Timer ───────────────────────────────────────────────────────────────
    // The countdown is the TimerController's (see Controllers above).
    // The island rests as a pill instead of hiding while this is true.
    readonly property bool restingVisible: (idleClockEnabled || timerActive || barMode) && !idleSuppressed

    // ── Quick toggles ───────────────────────────────────────────────────────
    property string dndState: "na"
    property string nightState: "na"
    property bool caffeine: false
    property var pendingToggles: []
    // True between a queued toggle's assignment and its deferred start.
    property bool toggleStarting: false
    property bool hovered: false
    property bool previewingDisconnect: false
    property bool cutQueued: false

    // ── Clock ───────────────────────────────────────────────────────────────
    property date now: new Date()

    // ── OSD (volume, brightness, power, workspace) ──────────────────────────
    // What triggers one is the OsdController's; what shows is decided here.
    property string osdKind: ""
    // Keeps the last kind so the OSD does not change while it fades out.
    property string osdShownKind: "volume"
    property real osdValue: 0
    property bool osdMuted: false
    property bool osdSummoned: false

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
        osd.checkLaptopBattery()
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

    // Size of the expanded panels: the card morphs to it and each PanelView
    // lays out its content at it.
    readonly property var panelSizes: ({
        control: { width: 420, height: backlightDevice !== "" ? 384 : 334, radius: 32 },
        calendar: { width: 380, height: 340, radius: 32 },
        lyrics: { width: 460, height: 340, radius: 32 },
        overview: { width: overviewWidth(), height: overviewHeight(), radius: 32 },
        player: { width: 488, height: showLyrics ? 200 : 168, radius: 36 },
        details: { width: 390, height: 164, radius: 36 }
    })

    function targetCardWidth() {
        const widths = {
            osd: osdWidth(), music: musicPillWidth,
            device: 296, notice: 316, timer: 148, clock: 132, workspaces: workspacePillWidth()
        }
        const preferred = panelSizes[mode]?.width || widths[mode] || 296
        const available = island.width > 24 ? island.width - 24 : preferred
        return Math.min(preferred, available)
    }

    function targetCardHeight() {
        const heights = {
            osd: compactHeight, music: compactHeight, device: 66, notice: 60, timer: compactHeight, clock: compactHeight,
            workspaces: compactHeight
        }
        return panelSizes[mode]?.height || heights[mode] || 66
    }

    function targetCardRadius() {
        return panelSizes[mode]?.radius || targetCardHeight() / 2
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
        if (!countdown.start(seconds))
            return
        idleSuppressed = false
        if (!shown)
            shown = true
    }

    function toggleTimer() {
        countdown.toggle()
    }

    function cancelTimer() {
        countdown.cancel()
        if (shown && !expanded && !musicPlaying && !manualRequested && !connectionNotice && noticeTitle === "")
            releaseIsland()
    }

    // ── System toggles and levels ──────────────────────────────────────────
    function refreshQuickToggles() {
        if (toggleProcess.running || toggleStarting)
            return
        toggleProcess.command = [Quickshell.shellDir + "/scripts/quick-toggles.sh", "status"]
        toggleProcess.running = true
    }

    function setQuickToggle(name, enabled) {
        if ((name === "dnd" ? dndState : nightState) === "na")
            return
        if (name === "dnd")
            dndState = enabled ? "on" : "off"
        else
            nightState = enabled ? "on" : "off"
        const command = [Quickshell.shellDir + "/scripts/quick-toggles.sh", name, enabled ? "on" : "off",
            String(config.nightTemperature)]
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
        playerModeProcess.command = ["playerctl", "loop", Logic.nextLoopMode(loopMode)]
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
        if (!osd.armed || disconnecting || expanded)
            return
        if (!config.osd || config.osd[kind] === false)
            return
        osdKind = kind
        osdShownKind = kind
        osdValue = Math.max(0, Math.min(1.5, value))
        osdMuted = muted === true
        osdTimer.interval = config.osdTimeoutMs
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
        const result = Logic.parseLyricsText(text)
        lyricLines = result.lines
        lyricsSynced = result.synced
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
        const found = Logic.lyricIndexAt(lyricLines, estimatedPosition() + 0.25)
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
        lyricsProcess.command = ["python3", "-I", Quickshell.shellDir + "/scripts/lyrics.py",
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

    function batteryColor() {
        if (battery === "")
            return themeOnSurfaceVariant
        return batteryColorFor(Number(battery))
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

    // Starts the fade to a cover palette (ThemeController) and records which
    // palette run and swipe it belongs to, for the hand-off in
    // theme.onTrackPaletteFinished. False if `jsonText` is no palette.
    function applyTrackPalette(jsonText) {
        if (!theme.fadeToTrackPalette(jsonText))
            return false
        trackTransitionGeneration = trackPaletteGeneration
        trackTransitionSwipeGeneration = swipeRequestGeneration
        return true
    }

    function formatTime(seconds) {
        return Logic.formatTime(seconds)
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
        if (!musicPlaying || Math.abs(swipeOffset) < trackSwipeThreshold) {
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
        if (idleClockEnabled || barMode)
            shown = true
    }
    // Waybar's bar is measured again by the WorkspaceController.
    onBarModeChanged: {
        if (barMode) {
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
            settings.setOverride("idleClock", !root.idleClockEnabled)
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
            settings.setOverride("barMode", !root.barMode)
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
            ? [Quickshell.shellDir + "/scripts/earbud-island-watch.sh", "--prime"]
            : [Quickshell.shellDir + "/scripts/earbud-island-watch.sh"]
        stdout: StdioCollector { id: output }
        onExited: {
            if (root.fastPolls > 0)
                root.fastPolls -= 1
            const initialScan = root.firstPoll
            const lines = output.text.trim().split("\n").filter(line => line.length > 0)
            if (lines.length > 0 && !initialScan && !lines.every(line => line === "SCAN_ERROR")) {
                // Audio is rerouted right after a Bluetooth change: no OSD for it.
                osd.disarm()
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

    Process {
        id: trackPaletteProcess
        command: [Quickshell.shellDir + "/scripts/matugen-palette.sh", root.paletteProcessUrl]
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
        command: [Quickshell.shellDir + "/scripts/matugen-palette.sh", url]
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
        id: noticeTimer
        interval: 6000
        onTriggered: root.dismissNotice()
    }

    Process {
        id: cavaProcess
        command: ["cava", "-p", Quickshell.shellDir + "/assets/cava.conf"]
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

    // ── Workspaces ─────────────────────────────────────────────────────────
    // While the island already rests as the workspace pill (bar mode) the
    // pill itself animates; otherwise the change shows as an OSD.
    onWorkspaceIdChanged: if (workspaceId > 0 && mode !== "workspaces") showOsd("workspace", 0, false)
    // The pill width only depends on how many workspaces there are.
    readonly property int workspaceSlots: workspaceIds.length
    onWorkspaceSlotsChanged: {
        if (shown && (mode === "workspaces" || mode === "overview"
                || (mode === "osd" && osdShownKind === "workspace")))
            applyCardGeometry()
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
        property alias disconnectEffect: katanaCut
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
            && card.y + card.height > 4 && !island.disconnectEffect.active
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
                        CompactWorkspacesView { shell: root }

                        // ── Compact: clock (idle / manual without device) ──────
                        CompactClockView { shell: root }

                        // ── Compact: OSD (icon and percentage, ring on the right) ─
                        CompactOsdView { shell: root }

                        // ── Compact: running timer ─────────────────────────────
                        CompactTimerView { shell: root }

                        // ── Compact: notice ────────────────────────────────────
                        CompactNoticeView { shell: root }

                        // ── Large panels ───────────────────────────────────────
                        PanelView {
                            width: root.panelSizes.control.width
                            height: root.panelSizes.control.height
                            active: root.mode === "control"
                            content: Component { ControlCenter { shell: root } }
                        }
                        PanelView {
                            width: root.panelSizes.calendar.width
                            height: root.panelSizes.calendar.height
                            active: root.mode === "calendar"
                            content: Component { CalendarView { shell: root } }
                        }
                        PanelView {
                            width: root.panelSizes.lyrics.width
                            height: root.panelSizes.lyrics.height
                            active: root.mode === "lyrics"
                            content: Component { LyricsView { shell: root } }
                        }
                        PanelView {
                            width: root.panelSizes.overview.width
                            height: root.panelSizes.overview.height
                            active: root.mode === "overview"
                            content: Component { WorkspaceOverview { shell: root } }
                        }

                        // ── Compact: device connected ──────────────────────────
                        CompactDeviceView { shell: root }

                        // ── Compact: now playing ───────────────────────────────
                        CompactMusicView { shell: root }

                        // ── Expanded: media player ─────────────────────────────
                        PlayerView {
                            shell: root
                            cardWidth: card.width
                            cardHeight: card.height
                        }

                        // ── Expanded: device details (no media) ────────────────
                        DeviceDetailsView { shell: root }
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
            id: katanaCut
            target: card
            accent: root.themePrimary
            highlight: root.themeOnSurface
            onFinished: root.finishDisconnect()
        }
    }
}
