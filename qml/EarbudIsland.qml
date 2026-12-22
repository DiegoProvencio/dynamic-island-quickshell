pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Io
import QtQuick
import Qt5Compat.GraphicalEffects
import "logic.js" as Logic
import "i18n.js" as I18n
import "tokens.js" as Tokens

Scope {
    id: root

    property string deviceName: ""
    property string battery: ""
    property string deviceAddress: ""
    property string trackTitle: ""
    property string trackArtist: ""
    // The address of the cover, which tells it from others. What is shown is
    // `albumArt` (CoverController).
    property string albumArtUrl: ""
    property bool albumArtFromBrowser: false
    property string coverColorUrl: ""
    // Matugen palettes already computed, by cover URL (recent tracks and the
    // predicted next one), so a swipe to them needs no palette run.
    property var paletteCache: ({})
    property var paletteCacheOrder: []
    property string paletteProcessUrl: ""
    property bool paletteProcessFromBrowser: false
    // Covers of the previous track and of the one spotifast will play next,
    // kept decoded for an instant swipe.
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
    property int trackPaletteGeneration: 0
    property int trackTransitionGeneration: 0
    property int swipeRequestGeneration: 0
    property int trackTransitionSwipeGeneration: 0
    property double metadataWaitStartedAt: 0
    property bool shown: false
    property bool firstPoll: true
    property bool connectionNotice: false
    // The earbuds connected while a panel was open: their card waits for it.
    property bool connectionPending: false
    property bool manualRequested: false
    property bool pinnedOpen: false
    property bool expanded: false
    property bool waitingForTrackMetadata: false
    property bool disconnecting: false
    readonly property string uiFont: Logic.pickFont([config.font, "Inter", "Inter Variable", "Adwaita Sans",
        "Cantarell", "Noto Sans", "Roboto", "Open Sans"], Qt.fontFamilies())
    // The workspaces' labels: kanji need a font that draws them all alike.
    readonly property string labelFont: config.workspaceLabels === "kanji" ? "Noto Sans CJK JP" : uiFont

    // ── User configuration (config.json, hot-reloaded) ─────────────────────
    Config { id: settings }
    readonly property var config: settings.values
    readonly property bool idleClockEnabled: config.idleClock === true

    // ── Language ────────────────────────────────────────────────────────────
    // Every text of the interface goes through `tr` (see i18n.js). Reading
    // `language` in here makes the bindings that use it follow the setting.
    readonly property string language: I18n.resolve(config.language, Qt.locale().name)
    function tr(text, ...args) { return I18n.translate(language, text, args) }
    // The day weeks begin on, as Date.getDay() counts them (0 is Sunday).
    readonly property int weekStart: config.firstDayOfWeek === "sunday" ? 0
        : config.firstDayOfWeek === "monday" ? 1 : Qt.locale().firstDayOfWeek % 7

    // ── Controllers ─────────────────────────────────────────────────────────
    // The non-visual logic lives in nine controllers, each owning one area
    // (the header of each file says what): colours, workspaces, what the OSD
    // reacts to, the countdown, the media player, the system's switches, the
    // earbuds' own report, the covers and Google Calendar.
    // This file keeps the state machine (which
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
    function interpolateColor(start, end, amount) { return theme.interpolateColor(start, end, amount) }
    function blendTint(base, accent, amount) { return theme.blendTint(base, accent, amount) }
    function calendarTint(color) { return theme.calendarTint(color) }
    function batteryColorFor(level) { return theme.batteryColorFor(level) }
    function chargeColorFor(level, charging) { return theme.chargeColorFor(level, charging) }

    WorkspaceController {
        id: workspaces
        screenName: island.screen ? island.screen.name : ""
        labels: root.config.workspaceLabels
        barMode: root.barMode
        overviewOpen: root.mode === "overview"
        wallpaperChoice: root.overviewPreviews ? root.config.wallpaper : "none"
    }
    // The wallpaper once it can be drawn, or "" (a video, for one, cannot be).
    readonly property string wallpaper: paper.status === Image.Ready ? workspaces.wallpaper : ""
    readonly property int workspaceId: workspaces.workspaceId
    readonly property var workspaceIds: workspaces.workspaceIds
    readonly property bool specialOpen: workspaces.specialOpen
    readonly property bool fullscreenApp: workspaces.fullscreen
    readonly property var workspaceApps: workspaces.workspaceApps
    readonly property var workspaceWindows: workspaces.workspaceWindows
    readonly property bool workspaceAppsReady: workspaces.workspaceAppsReady
    readonly property real barCenterY: workspaces.barCenterY
    readonly property bool hasWorkspaces: workspaces.available
    function focusWorkspace(id) { workspaces.focusWorkspace(id) }
    function toggleSpecial(name) { workspaces.toggleSpecial(name) }
    function workspaceLabel(id) { return workspaces.workspaceLabel(id) }

    OsdController {
        id: osd
        config: root.config
        disconnecting: root.disconnecting
        onRequested: (kind, value, muted) => root.showOsd(kind, value, muted)
        onBatteryLow: (level, critical) => {
            root.showNotice("bolt", critical ? root.tr("Battery almost empty") : root.tr("Low battery"),
                root.tr("%1% left", level), theme.batteryColorFor(level))
        }
    }
    readonly property string backlightDevice: osd.backlightDevice
    readonly property real lastBrightness: osd.lastBrightness
    function setBrightness(level) { osd.setBrightness(level) }

    TimerController {
        id: countdown
        tr: root.tr
        disconnecting: root.disconnecting
        onFinished: detail => {
            root.showNotice("timer", root.tr("Time's up"), detail, theme.toneFor("#ff9f0a"), "snooze")
            if (root.config.timerSound !== false)
                timerSoundProcess.running = true
        }
        onRestored: {
            if (root.timerActive && !root.shown && !root.fullscreenApp)
                root.shown = true
        }
    }
    readonly property int timerSeconds: countdown.timerSeconds
    readonly property bool timerActive: countdown.timerActive
    readonly property bool timerPaused: countdown.timerPaused
    readonly property real timerFraction: countdown.timerFraction
    readonly property string timerEnd: formatClock(countdown.ends)
    // Width of the card that was cut, while the new one grows (see playRevival).
    property real revivalWidth: 0

    MediaController {
        id: media
        suspended: root.disconnecting
        // Not `lyricsOnScreen`: each change forgets the correction, and a volume
        // OSD would put the lyrics of a player that publishes late behind.
        exact: root.lyricsSynced && root.shown
        onTrackUpdated: root.adoptTrack()
        onPositionSampled: root.adoptPosition()
        // The time it was paused does not count as played.
        onRawChanged: root.positionSampledAt = Date.now()
    }
    // `musicPlaying` is what to show, not the player's instant state: a seek or
    // the gap between two tracks does not interrupt it (see MediaController).
    readonly property bool musicPlaying: media.playing
    readonly property bool musicEngaged: media.engaged
    readonly property bool mediaAvailable: media.available
    readonly property bool canSeek: media.canSeek
    readonly property string playerName: media.playerName
    readonly property string shuffleMode: media.shuffleMode
    readonly property string loopMode: media.loopMode
    function toggleShuffle() { media.toggleShuffle() }
    function cycleLoop() { media.cycleLoop() }

    CoverController {
        id: covers
        url: root.albumArtUrl
        fromBrowser: root.albumArtFromBrowser
        previousUrl: root.previousArtUrl
        nextUrl: root.nextArtUrl
    }
    readonly property string albumArt: covers.art

    // Wi-Fi, Bluetooth, sound, battery and quick toggles. The control centre
    // and the player read it directly, as `shell.system`.
    readonly property SystemController system: systemState
    SystemController {
        id: systemState
        tr: root.tr
        config: root.config
        powerPageOpen: root.mode === "control" && root.controlPage === "power"
        previewing: root.mode === "overview" && root.overviewPreviews
        onScreenSharedChanged: root.hushEvents()
    }

    // What the earbuds say of themselves. Their views read it as `shell.buds`.
    readonly property EarbudsController buds: earbuds
    EarbudsController {
        id: earbuds
        address: root.deviceAddress
        name: root.deviceName
        level: root.batteryLevel
        linkAllowed: root.config.earbudDetails !== false
        warnings: root.config.batteryWarnings !== false
        watched: root.shown && !root.disconnecting && (root.mode === "device" || root.mode === "details"
            || (root.mode === "control" && root.controlPage === "bluetooth"))
        onBatteryLow: (level, critical) => {
            // Their own views already say it.
            if (root.mode !== "device" && root.mode !== "details")
                root.showNotice(earbuds.kind, critical ? root.tr("Battery almost empty") : root.tr("Low battery"),
                    root.deviceLabel + " · " + root.tr("%1%", level), theme.chargeColorFor(level, false))
        }
    }

    // Google Calendar, for whoever set it up. The calendar reads it as
    // `shell.agenda`.
    readonly property CalendarController agenda: googleCalendar
    readonly property MarksController marks: calendarMarks
    readonly property NoticesController notices: noticeState
    NoticesController { id: noticeState }
    MarksController {
        id: calendarMarks
        colors: Logic.markColors(googleCalendar.calendars, [Tokens.tone.blue, Tokens.tone.green, Tokens.tone.orange, Tokens.tone.indigo])
    }
    CalendarController {
        id: googleCalendar
        tr: root.tr
        now: root.now
        open: root.mode === "calendar"
        noticeMinutes: root.config.eventNotice
        noticeMode: root.config.eventNotices
        highlight: calendarMarks.calendars
        onEventNear: (event, minutes) => {
            const calendar = calendars.find(entry => entry.id === event.calendar)
            const said = root.eventNotice(event)
            root.showNotice("calendar", said.title, said.detail,
                calendar ? root.calendarTint(calendar.color) : root.themePrimary,
                Logic.calendarLink(event.meet) !== "" ? "join" : "", event)
        }
    }
    function eventNotice(event) {
        return Logic.eventNotice(event, Logic.calendarNoticeTime(event, now.getTime(), tr, formatClock,
            date => formatDate(date, "d MMM")), systemState.screenShared, tr)
    }
    // Those already up, or waiting for a place, as the sharing starts.
    function hushEvents() {
        if (systemState.screenShared && noticeState.list.some(notice => notice.event))
            noticeState.list = noticeState.list.map(notice => notice.event ? Object.assign({}, notice, eventNotice(notice.event)) : notice)
    }

    // ── Theme ───────────────────────────────────────────────────────────────
    // The colours are the ThemeController's; the glass is the card's.
    readonly property bool glassBlur: tideTheme && config.blur !== false
    readonly property real glassOpacity: glassBlur ? config.glassOpacity : 0.94

    // ── Shape ───────────────────────────────────────────────────────────────
    // A pill of glass that floats in the bar, or a notch (config `shape`): a
    // solid surface that hangs from the edge of the screen (see NotchSurface).
    // A panel comes off that edge and turns into the same card of glass.
    readonly property bool notch: config.shape === "notch"
    // 0 while it is part of the edge, 1 as a card of its own: moved by the
    // card's spring, all that tells one from the other follows it.
    property real detach: 1
    readonly property real detachTarget: !notch || expanded && mode === panel ? 1 : 0
    readonly property real attached: 1 - Math.max(0, Math.min(1, detach))
    // The wallpaper theme's own layers cover the body but not the curves that
    // join it to the edge: they are gone before those show.
    readonly property real panelTint: Math.max(0, Math.min(1, (detach - 0.65) / 0.35))
    readonly property color notchColor: tideTheme ? "black" : themeSurfaceLow
    // Of the curves that join it to the edge, for a card of this radius.
    function earFor(radius) { return notch ? radius * 0.7 : 0 }
    readonly property real compactRadius: notch ? compactHeight * 0.4 : compactHeight / 2
    readonly property real compactEar: earFor(compactRadius)
    // How the light on the card keeps away from its edge (see Glint).
    function fadeFor(height) { return Math.min(28, height * 0.35) * attached }
    // What the island comes in as from beyond the edge, and leaves as.
    readonly property real seedWidth: notch ? 90 : 46
    readonly property real seedHeight: notch ? compactHeight : 46
    readonly property real seedRadius: notch ? compactRadius : 23
    // The countdown that floats at the left (see TimerWindow): as tall as the
    // island; beside the notch, clear of the edge and level with its bottom. The
    // gap counts from the curves of the notch, half gone by there.
    readonly property real timerApart: notch ? Math.round(Tokens.timer.apart * qtScale) / qtScale : 0
    readonly property real timerHeight: compactHeight - timerApart
    readonly property real timerY: pillY + timerApart
    readonly property real timerGap: Tokens.timer.beside + card.ear * 0.4

    // The collapsed island: 34 px tall times `barScale` (config), and `wb` the
    // unit of its workspaces. The same for everyone, whatever the scale: the
    // texts in it do not change either. Only the rounding looks at it, so the
    // edges fall on whole screen pixels.
    readonly property real barScale: config.barScale
    readonly property real qtScale: Number(Quickshell.env("QT_SCALE_FACTOR")) || 1
    readonly property real wb: barScale / 1.2
    readonly property real compactHeight: Math.round((notch ? 36 : 41) * wb * qtScale) / qtScale
    // The card is centred: an even number of screen pixels keeps its content,
    // drawn through a layer, on whole pixels (sharp text).
    function snap(size) {
        return Math.round(size * qtScale / 2) * 2 / qtScale
    }

    // ── Bar mode ────────────────────────────────────────────────────────────
    // The island becomes the centre of the top bar: it sits on Waybar's (or
    // any other), rests as a workspace pill and morphs into music, OSD and
    // panels from there. Without a bar it keeps a strip for itself, so no
    // window ends up under it.
    readonly property bool barMode: config.barMode === true
    readonly property real ownStrip: barMode && workspaces.barMissing ? Math.ceil(compactHeight + 2 * pillY) : 0
    // Never closer than 4 screen pixels to the top edge, even when the pill
    // is taller than Waybar's bar (barCenterY: see WorkspaceController).
    // The notch hangs from that edge.
    readonly property real pillY: notch ? 0 : barMode
        ? Math.round(Math.max(4, barCenterY - compactHeight * qtScale / 2)) / qtScale : 8
    // Where the card rests now: a panel does not hang.
    readonly property real restY: notch && detachTarget === 1 ? Tokens.afloat : pillY
    property bool idleSuppressed: false

    // ── Which content the island shows. One place decides it. ──────────────
    readonly property bool hasDevice: deviceAddress.length > 0
    readonly property string mode: {
        // Connection and disconnection always show the earbuds, so the
        // battery and the katana cut are never replaced by the OSD,
        // the clock or the music pill.
        if (disconnecting || connectionNotice)
            return "device"
        // An open panel is never replaced.
        if (expanded)
            return panel
        if (osdKind !== "")
            return "osd"
        return baseView
    }
    // The collapsed view under any OSD: one picked with a
    // three-finger swipe while it is available, else the automatic one.
    readonly property string baseView: Logic.collapsedView(compactViews, viewChoice, config.defaultView, autoView)
    // Music waits until it is known which view to come back to, so it is never
    // shown on the way to another one.
    readonly property bool musicHeld: !viewLoaded || (viewChoice === "default" && !settings.fileRead)
        || (viewWait.running && Logic.awaitingView(compactViews, viewChoice))
    readonly property string autoView: Logic.automaticView(compactViews, config.defaultView,
        musicHeld, manualRequested || pinnedOpen)

    // ── Collapsed views ─────────────────────────────────────────────────────
    // A three-finger horizontal swipe steps through the views available right
    // now (music, clock, earbuds, workspaces), so the clock or the
    // earbuds' battery can stay on screen while music plays. "" follows the
    // automatic choice above; a picked view lasts until it is unavailable.
    // Changing track takes Super + three fingers, on the music view only.
    // "default" until one is picked: it follows `defaultView` (config.json).
    property alias viewChoice: viewMemory.choice
    property bool viewLoaded: false
    // A reload brings back the view that was on screen, or the automatic choice.
    PersistentProperties {
        id: viewMemory
        reloadableId: "islandView"
        property string choice: "default"
        onLoaded: {
            viewWait.start()
            root.viewLoaded = true
        }
    }
    // After a reload the player, the earbuds and the workspaces take a moment:
    // the view waits for them this long before it is forgotten.
    Timer {
        id: viewWait
        interval: 5000
        onTriggered: root.dropMissingView()
    }
    readonly property var compactViews: {
        const views = []
        if (musicEngaged)
            views.push("music")
        views.push("clock")
        if (hasDevice)
            views.push("device")
        if (barMode && hasWorkspaces)
            views.push("workspaces")
        return views
    }
    onCompactViewsChanged: if (!viewWait.running) dropMissingView()
    function dropMissingView() {
        if (Logic.awaitingView(compactViews, viewChoice))
            viewChoice = "default"
    }
    function stepView(step) {
        const next = Logic.neighbourView(compactViews, baseView, step)
        if (next === "")
            return
        viewTravel = step > 0 ? 1 : -1
        viewTravelTimer.restart()
        viewChoice = Logic.viewPicked(next, config.defaultView, autoView)
    }
    // Side the next view comes from after a swipe (1: right), 0 otherwise.
    property int viewTravel: 0
    Timer { id: viewTravelTimer; interval: 400; onTriggered: root.viewTravel = 0 }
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
    onHoveredChanged: {
        if (hovered && expanded)
            pointerVisited = true
        updateHoverPills()
    }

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
        // An order for the shell, inside a string of Lua.
        const command = Logic.luaString("qs -n -p " + Logic.shellQuote(Quickshell.shellDir) + " ipc call island clickOutside")
        Hyprland.dispatch("function() " + remove
            + " island_fold_bind = hl.bind(\"mouse:272\", function() hl.exec_cmd(" + command + ") end,"
            + " { non_consuming = true }) end")
    }
    function clickOutside() {
        if (expanded && !hovered && !systemPanel && !notices.held)
            closePanel()
    }

    Timer {
        id: autoFoldTimer
        interval: root.pointerVisited ? root.config.foldDelayMs : root.config.foldUntouchedMs
        running: root.config.autoFold !== false && root.expanded && root.shown
            && !root.hovered && !root.notices.held && !root.disconnecting && !root.panelBusy
        onTriggered: root.closePanel()
    }
    // A panel is waiting for text (a Wi-Fi password): it must not fold.
    property bool panelBusy: false
    // Give the keyboard (Escape) back to the card once the field is gone.
    onPanelBusyChanged: if (!panelBusy) card.forceActiveFocus()
    // Which panel the expanded island shows: "player", "lyrics", "details",
    // "control", "calendar" or "overview"; "" while it is collapsed.
    property string panel: ""
    // Page of the control centre: "" (main), "wifi", "bluetooth", "audio" or
    // "power". Set when it opens, so a page does not slide back as it closes.
    property string controlPage: ""
    // As tall as its main page, and as what the page on screen holds.
    readonly property real controlHeight: backlightDevice !== "" ? 400 : 346
    // 0 until the page open says its own: the panel waits as it is instead of
    // starting towards the height of the last one.
    property real controlPageHeight: 0
    onControlPageChanged: if (controlPage === "") controlPageHeight = 0
    // Weeks of the month the calendar shows (4 to 6).
    property int calendarRows: 5
    property string calendarPage: ""
    // The event it opens on, from its notice.
    property var calendarEvent: null
    // One of its pages is turning: seen closer, it is wider than the card.
    property bool pageTurning: false
    // Switching panel (a shortcut, or a button inside one) is a new request:
    // its fold delay starts again instead of inheriting the previous panel's.
    onPanelChanged: if (autoFoldTimer.running) autoFoldTimer.restart()
    readonly property bool systemPanel: mode === "control" || mode === "calendar"
    readonly property var uiLocale: Qt.locale(I18n.localeName(language, Qt.locale().name))
    // From the day weeks begin on; the table's begin on Monday.
    readonly property var weekdayInitials: I18n.weekdays[language].map((name, index, names) =>
        names[(index + weekStart + 6) % 7])

    // ── Timer ───────────────────────────────────────────────────────────────
    // The countdown is the TimerController's (see Controllers above).
    // The island rests as a pill instead of hiding while this is true.
    readonly property bool restingVisible: (idleClockEnabled || timerActive || barMode) && !idleSuppressed && !fullscreenApp

    // ── Full screen ─────────────────────────────────────────────────────────
    // Like any system bar, the island leaves while a window fills the screen:
    // neither the resting pill nor the music keeps it there. What has something
    // to say (the OSD, the earbuds connecting) or was asked for (a
    // shortcut, a gesture) still comes out, and leaves when it is done.
    readonly property bool musicStays: musicEngaged && !fullscreenApp
    // Later: `restingVisible` may not have followed yet inside the handler.
    onFullscreenAppChanged: Qt.callLater(followFullscreen)
    function followFullscreen() {
        if (!fullscreenApp) {
            if (!shown && !disconnecting && (restingVisible || musicEngaged))
                shown = true
            return
        }
        // Arriving at the window's workspace needs no announcement.
        if (osdKind === "workspace") {
            osdTimer.stop()
            osdKind = ""
            osdSummoned = false
        }
        if (disconnecting)
            return
        if (expanded)
            closePanel()
        else if (manualRequested || connectionNotice)
            hideTimer.restart()   // the music may have stopped it
        else if (osdKind === "")
            releaseIsland()
    }

    property bool hovered: false
    property bool pressed: false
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
    // The user's choice, a swipe up on the compact music pill in the notch
    // (where nothing else hides it): the lyric line, or the cover, title and
    // artist as without lyrics. It lasts across tracks, reloads (here) and
    // restarts (lyric-line.json); the pill shape always shows the line.
    property alias lyricLineEnabled: lyricLineMemory.enabled
    property bool lyricLineFolderReady: false
    property bool lyricLineUnsaved: false
    function saveLyricLine() {
        lyricLineUnsaved = !lyricLineFolderReady
        if (lyricLineFolderReady)
            lyricLineFile.setText(JSON.stringify({ enabled: lyricLineEnabled }) + "\n")
    }
    PersistentProperties {
        id: lyricLineMemory
        reloadableId: "islandLyricLine"
        property bool enabled: true
    }
    property string lyricsKey: ""
    // xesam:url of the track (spotify:track:… for Spotify clients), so the
    // lyrics come from Spotify itself when spotifast has them cached.
    property string trackUrl: ""
    property string lyricsRequestKey: ""
    property double positionSampledAt: 0
    // Compact music pill, fitted to what it shows: the lyric line alone, or
    // the cover plus the title when there is no line to show. Paused, the line
    // makes room for the cover, which carries the pause sign.
    readonly property bool showingLyricLine: showLyrics && (!notch || lyricLineEnabled) && currentLyric !== ""
    readonly property string musicPillText: showingLyricLine ? currentLyric : (trackTitle || tr("Now playing"))
    readonly property bool musicPillCover: !showingLyricLine || !displayPlaying
    readonly property real musicCoverSize: Math.round(Tokens.pill.cover * qtScale) / qtScale
    // Where the text starts beside the cover. Not `musicTextX`, which beside
    // no cover depends on the pill's width: that would go round in circles.
    readonly property real musicCoverEnd: Tokens.pill.art + musicCoverSize + Tokens.pill.gap
    // The artist, after the title if there is room to read it.
    readonly property string musicPillArtist: musicPillCover && !showingLyricLine && musicArtistRoom >= 48 ? trackArtist : ""
    TextMetrics {
        id: musicTextMetrics
        font.family: root.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.DemiBold
        text: root.musicPillText
    }
    TextMetrics {
        id: musicArtistMetrics
        font.family: root.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.Medium
        text: root.trackArtist
    }
    // Room left for it at the widest: a line of lyrics may take more.
    readonly property real musicArtistRoom: 360 - musicCoverEnd - Tokens.pill.text - Tokens.pill.gap
        - Math.ceil(musicTextMetrics.advanceWidth)
    // Lyrics are rounded to 8 px so near-equal lines do not make the island
    // twitch; a title stays, and gets the same margin on both sides.
    readonly property real musicPillWidth: {
        const text = Math.ceil(musicTextMetrics.advanceWidth) + 2
        const artist = musicPillArtist !== "" ? Math.min(musicArtistRoom, Math.ceil(musicArtistMetrics.advanceWidth) + 2) + Tokens.pill.gap : 0
        const start = musicPillCover ? musicCoverEnd : Tokens.pill.text
        const width = start + text + artist + Tokens.pill.text
        return dotRoom + (musicPillCover ? Math.max(96, Math.min(360, width))
            : Math.ceil(Math.max(120, Math.min(420, width)) / 8) * 8)
    }

    // Room that the privacy dots take at the end of a pill.
    readonly property real dotRoom: systemState.micHeard || systemState.screenShared ? Tokens.pill.dots : 0

    // ── Clock pill ──────────────────────────────────────────────────────────
    // Follows the pointer only while the clock shows, so leaving the view does
    // not move the time it is leaving with.
    property bool clockPillOpen: false
    // The earbuds' says what they are doing as they connect, and only then.
    property bool devicePillOpen: false
    function updateHoverPills() {
        const open = hovered && config.hoverEffects !== false
        if (mode === "clock")
            clockPillOpen = open
        if (mode === "device")
            devicePillOpen = connectionNotice
    }
    readonly property string clockPillDate: formatDate(now, "ddd d MMM").replace(/\./g, "")
    TextMetrics {
        id: clockTimeMetrics
        font.family: root.uiFont
        font.pixelSize: Tokens.text.title
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
        text: root.formatClock(root.now)
    }
    TextMetrics {
        id: clockDateMetrics
        font.family: root.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.Medium
        text: root.clockPillDate
    }
    readonly property real clockPillWidth: Math.max(116, clockTimeMetrics.advanceWidth
        + (clockPillOpen ? clockDateMetrics.advanceWidth + 8 : 0) + 44)
    readonly property real clockPillX: (viewSizes.clock.width - clockTimeMetrics.advanceWidth
        - (clockPillOpen ? clockDateMetrics.advanceWidth + 8 : 0)) / 2
    readonly property string currentLyric: lyricIndex >= 0 && lyricIndex < lyricLines.length
        ? lyricLines[lyricIndex].text : ""
    readonly property bool showLyrics: config.lyrics !== false && lyricsSynced && mediaAvailable
    // The lyrics of the current track are still being looked up.
    property bool lyricsPending: false
    // Room for them: kept while those of the next track are looked up, or the
    // panel would fold and open again at every song.
    property bool lyricsRoom: false
    function roomForLyrics() { if (!lyricsPending) lyricsRoom = lyricsSynced }
    onLyricsSyncedChanged: roomForLyrics()
    onLyricsPendingChanged: roomForLyrics()

    // Vertical centre of the current line in the lyrics panel, -1 if it takes
    // more than one row or is out of sight (see LyricsView).
    property real lyricSpot: -1

    // Optimistic play/pause: the button flips immediately and holds until
    // the player confirms or the prediction times out.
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

    // Called for while it was still leaving: it turns round where it is.
    function turnBack() {
        turnBackFade.restart()
        // The notch must not come off the edge, not even for an instant.
        morph.go([[card, "y", restY]], notch ? Tokens.spring.close : Tokens.spring.open)
        startMorph(notch ? Tokens.spring.close : Tokens.spring.open)
    }

    function playEntrance() {
        island.disconnectEffect.reset()
        exitAnimation.stop()
        entranceAnimation.stop()
        stopMorph()
        trackSwipeAnimation.stop()
        trackEnterAnimation.stop()
        swipeReturnAnimation.stop()
        swipeGestureActive = false
        swipeRequestGeneration += 1
        swipeOffset = 0
        card.y = -88
        detach = detachTarget
        card.width = seedWidth
        card.height = seedHeight
        card.radius = seedRadius
        card.opacity = 0
        detailsBaseOpacity = 0
        const size = cardSize()
        entranceWidth.to = size.width
        entranceHeight.to = size.height
        entranceRadius.to = size.radius
        entranceAnimation.restart()
    }

    // What the device is called, or at least what it is.
    readonly property string deviceLabel: deviceName || (earbuds.kind === "speaker" ? tr("Speaker")
        : earbuds.kind === "earbuds" ? tr("Earbuds") : tr("Headphones"))
    // An output's icon; the device the island follows shows what it really is.
    function sinkIcon(node) {
        const own = deviceAddress !== "" && String(node?.name ?? "").includes(deviceAddress.replace(/:/g, "_"))
        return own ? earbuds.kind : systemState.sinkIcon(node)
    }
    // How much the ring leans so that the blade falls between its halves.
    readonly property real bladeTilt: 90 - island.disconnectEffect.lean * 180 / Math.PI
    // The ring takes a moment to get there; the blade waits for it.
    property double partedAt: 0
    function strike() {
        island.disconnectEffect.play(Math.max(0, Tokens.time.base + 40 - (Date.now() - partedAt)))
    }

    function playDisconnect() {
        if (disconnecting)
            return
        disconnecting = true
        partedAt = Date.now()
        disconnectWatchdog.restart()
        pinnedOpen = false
        expanded = false
        osdKind = ""
        hideTimer.stop()
        pollTimer.stop()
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
        if (battery === "")
            battery = "76"
        expanded = false
        announceConnection()
    }

    // The earbuds' card, from whatever the island was showing. Over an open
    // panel it waits until the panel folds (see onExpandedChanged).
    function announceConnection() {
        connectionPending = expanded
        if (expanded)
            return
        connectionNotice = true
        pinnedOpen = false
        if (!shown)
            shown = true
        hideTimer.restart()
    }

    // From their panel; the disconnection itself then plays the cut.
    function disconnectDevice() {
        const device = systemState.bluetoothDevice(deviceAddress)
        if (device)
            device.disconnect()
    }

    function previewDisconnection() {
        if (disconnecting)
            return
        previewingDisconnect = true
        pinnedOpen = false
        expanded = false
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
            // Another one may still be connected: the next look takes it up as
            // at start-up, without announcing it.
            firstPoll = true
        }
        previewingDisconnect = false
        connectionNotice = false
        pollTimer.restart()
        osd.checkLaptopBattery()
        if (restingVisible) {
            reviving = true
            Qt.callLater(() => {
                if (!root.shown)
                    root.shown = true
                root.reviving = false
            })
        }
    }

    // After the cut the island grows back out of the gap, behind the halves
    // that are still falling, instead of coming in from the edge.
    property bool reviving: false
    // Light it is born with, 1 to 0.
    property real revivalLight: 0
    function playRevival() {
        entranceAnimation.stop()
        exitAnimation.stop()
        stopMorph()
        revivalWidth = card.width   // the timer's pill stays where it was
        const start = compactHeight * 0.5
        card.width = start
        card.height = start
        card.radius = notch ? start * 0.4 : start / 2
        // Out of the crack, or out of the edge it was broken off from.
        detach = detachTarget
        card.y = notch ? restY : restY + (viewSizes.device.height - start) / 2
        morph.go([[card, "y", restY]], Tokens.spring.revive)
        startMorph(Tokens.spring.revive)
        revival.restart()
    }

    // `pinnedOpen` goes before `expanded` wherever both end: with it still on,
    // the view under the panel would be the earbuds' for an instant.

    // Size changes run from property-change handlers (mode, expanded, …).
    // Inside such a handler other bindings may not have caught up yet, so a
    // morph started there could aim at the old size: opening a panel from the
    // workspace pill sometimes left the island pill-sized with the panel
    // clipped inside. The morph is therefore started once everything has
    // settled, with its targets read at that moment.
    function applyCardGeometry() {
        if (shown && !disconnecting)
            Qt.callLater(applyCardGeometryNow)
    }
    function applyCardGeometryNow() {
        if (!entranceAnimation.running && !exitAnimation.running && !cutQueued)
            startMorph()
    }
    // The card and what travels with it (see Traveller) move with one spring.
    function startMorph(special) {
        const size = cardSize()
        const spring = special ? special
            : size.height > card.height + 8 ? Tokens.spring.open
            : size.height < card.height - 8 ? Tokens.spring.close : Tokens.spring.adjust
        const moves = [[card, "width", size.width], [card, "height", size.height], [card, "radius", size.radius],
            [card, "y", restY], [root, "detach", detachTarget]]
        if (revivalWidth > 0)
            moves.push([root, "revivalWidth", size.width])
        for (const traveller of travellers()) {
            // The lyric line only travels back to the pill: on the way in it
            // would cross the cover and the controls.
            if (traveller === travelLyric && mode === "player" && !traveller.flying)
                continue
            moves.push(...traveller.depart(restingMode, mode))
        }
        restingMode = mode
        // The blade does not wait for the last pixel.
        morph.slack = cutQueued ? 5 : 1
        morph.go(moves, spring)
    }
    // View the last morph was sent to: where the travelling elements are.
    property string restingMode: ""
    readonly property bool coverFlying: travelCover.flying
    readonly property bool clockFlying: travelClock.flying
    readonly property bool titleFlying: travelTitle.flying
    readonly property bool lyricFlying: travelLyric.flying
    readonly property bool nameFlying: travelName.flying
    readonly property bool budsFlying: travelLeft.flying || travelRight.flying
    readonly property bool workspacesFlying: travelTiles.count > 0 && (travelTiles.itemAt(0) as Traveller)?.flying === true
    function travellers() {
        const all = [travelCover, travelClock, travelTitle, travelLyric, travelName, travelLeft, travelRight]
        for (let index = 0; index < travelTiles.count; index++)
            all.push(travelTiles.itemAt(index) as Traveller)
        return all
    }
    // How far the rows of the panel that is opening have come (see Rise).
    property real unfold: 1
    function stopMorph() {
        morph.halt()
        revivalWidth = 0
        landTravellers()
        restingMode = mode
    }
    function landTravellers() {
        for (const traveller of travellers())
            traveller.flying = false
    }

    function osdWidth() {
        if (osdShownKind === "workspace")
            return workspacePillWidth()
        return (osdShownKind === "power" ? 216 : 248) + dotRoom
    }

    // Workspace overview: each tile is its screen in small with its name and
    // apps below, three to a row. Past nine, or without previews, square tiles
    // up to six per row.
    readonly property bool overviewPreviews: config.overviewPreviews !== false && workspaceIds.length <= 9
    readonly property var overviewTile: overviewPreviews ? Tokens.overview.preview : Tokens.overview.plain
    readonly property real screenRatio: workspaces.screenRatio
    // What the overview's tiles show, for the travellers that bring them.
    property var workspaceFaces: ({})
    function placeFace(index, item) {
        workspaceFaces = Object.assign({}, workspaceFaces, { [index]: item })
    }
    readonly property int overviewColumns: Math.max(1, Math.min(overviewTile.columns, workspaceIds.length))
    readonly property int overviewRows: Math.ceil(workspaceIds.length / overviewColumns)

    // Waybar's pill: 15.5 px padding each side around the workspace row.
    function workspacePillWidth() {
        return (31 + 33 + 27 * Math.max(0, workspaceSlots - 1)) * wb + 2 * dotRoom
    }

    // Size of every view: the card morphs to the current one's and each view
    // is laid out at its own, whatever the card measures meanwhile.
    readonly property var viewSizes: {
        const pill = (width, height) => ({ width: snap(width), height: height, radius: notch ? Math.min(height * 0.4, 22) : height / 2 })
        const panel = (width, height) => ({ width: snap(width), height: snap(height), radius: Tokens.radius.panel })
        // The notch's curves and its shadow need their place too.
        const sides = notch ? 60 : 24
        const available = island.width > sides ? island.width - sides : 10000
        const sizes = {
            workspaces: pill(workspacePillWidth(), compactHeight),
            clock: pill(clockPillWidth, compactHeight),
            music: pill(musicPillWidth, compactHeight),
            osd: pill(osdWidth(), compactHeight),
            device: pill(deviceView.contentWidth, compactHeight),
            control: panel(420, controlPage === "" || controlPageHeight === 0 ? controlHeight : Math.min(controlHeight, controlPageHeight)),
            calendar: panel(agenda.configured ? 560 : 380, agenda.configured ? 312 : 96 + 36 * calendarRows),
            overview: panel(overviewColumns * (overviewTile.width + Tokens.overview.gap) - Tokens.overview.gap + 2 * Tokens.overview.margin,
                overviewRows * (overviewTile.height + Tokens.overview.gap) - Tokens.overview.gap + 2 * Tokens.overview.margin),
            player: panel(480, 190),
            // Just the header and a note when there are no lyrics to read.
            lyrics: panel(460, lyricsRoom ? 340 : 120),
            details: panel(420, earbuds.noiseSupported ? 308 : 250)
        }
        for (const name in sizes)
            sizes[name].width = Math.min(sizes[name].width, available)
        return sizes
    }
    onViewSizesChanged: applyCardGeometry()

    function cardSize() {
        return viewSizes[mode] || viewSizes.workspaces
    }

    // Where the elements shared by two views rest in each (see Traveller):
    // `x` from the centre line to their left edge, `y` their vertical centre.
    // In the player the cover steps back while the music is paused.
    readonly property real playerCoverScale: displayPlaying ? 1 : 0.88
    function slotFor(kind, view) {
        const width = viewSizes[view]?.width ?? 0
        const slots = {
            cover: {
                music: musicPillCover ? { x: Tokens.pill.art, y: compactHeight / 2, size: musicCoverSize, corner: Tokens.radius.cover } : null,
                player: { x: Tokens.space.panel + 56 * (1 - playerCoverScale), y: Tokens.space.panel + 56,
                    size: 112 * playerCoverScale, corner: 18 * playerCoverScale },
                lyrics: { x: Tokens.space.panel, y: Tokens.space.panel + 20, size: 40, corner: 12 },
                // Over the second column of the control centre.
                control: controlPage === "" && mediaAvailable ? {
                    x: systemState.hasBattery ? width / 2 + 5 + Tokens.header.cover.x : width - Tokens.space.panel - Tokens.header.cover.size,
                    y: Tokens.space.panel + Tokens.header.height / 2, size: Tokens.header.cover.size, corner: Tokens.header.cover.corner } : null
            },
            clock: {
                clock: { x: clockPillX, y: compactHeight / 2, size: Tokens.text.title },
                control: controlPage === "" ? { x: Tokens.space.panel + Tokens.header.inset, y: Tokens.space.panel + Tokens.header.title, size: Tokens.text.display } : null
            },
            title: {
                music: showingLyricLine ? null : { x: musicTextX, y: compactHeight / 2, size: Tokens.text.body, width: musicTextRoom },
                player: { x: 150, y: 30, size: Tokens.text.title, width: width - 150 - 110 },
                lyrics: { x: Tokens.space.panel + 52, y: Tokens.space.panel + 20 - Tokens.text.caption * 0.6, size: Tokens.text.body, width: width - Tokens.space.panel - 146 }
            },
            lyric: {
                music: showingLyricLine ? { x: musicTextX, y: compactHeight / 2, size: Tokens.text.body, width: musicTextRoom } : null,
                // PlayerView's strip text: 40 (margins) + 144 (volume) +
                // 35 (icon) + 14 (right margin) = 233.
                player: { x: 55, y: 159, size: Tokens.text.label, width: width - 233 },
                // Where LyricsView has the line, if it takes one row.
                lyrics: lyricSpot > 0 ? { x: 24, y: lyricSpot, size: Tokens.text.heading, width: width - 48 } : null
            },
            name: {
                device: { x: deviceView.textX, y: compactHeight / 2, size: Tokens.text.body, width: deviceView.labelWidth + 2 },
                details: { x: Tokens.space.panel + Tokens.header.inset, y: 30, size: Tokens.text.title, width: width - 2 * Tokens.space.panel - 160 }
            },
            budLeft: budSlots("left"),
            budRight: budSlots("right")
        }
        const slot = kind.startsWith("workspace") ? workspaceSlot(Number(kind.slice(9)), view) : slots[kind][view]
        if (!slot)
            return null
        return Object.assign({}, slot, { x: slot.x - width / 2 })
    }
    // An earbud: half of the ring in the pill and whole in its panel, unless it
    // is put away. The ring goes to the middle for the katana, so not then.
    function budSlots(part) {
        const entry = earbuds[part]
        if (!earbuds.detailed || entry.place === "case" || disconnecting)
            return {}
        const docked = other => other.place === "case" ? 1 : 0
        const home = Logic.earbudStage(docked(earbuds.left), docked(earbuds.right))[part]
        return {
            device: { x: Tokens.pill.art + musicCoverSize / 2, y: compactHeight / 2, size: musicCoverSize },
            details: { x: viewSizes.details.width / 2 + home.x, y: Tokens.earbuds.floor - 4 - home.size / 2, size: home.size }
        }
    }
    // Where the pill's text starts, and the room it has.
    readonly property real musicTextX: musicPillCover ? musicCoverEnd
        : Tokens.pill.text + Math.max(0, (viewSizes.music.width - 2 * Tokens.pill.text - musicTextMetrics.advanceWidth) / 2)
    readonly property real musicTextRoom: musicPillArtist !== "" ? Math.ceil(musicTextMetrics.advanceWidth) + 2
        : viewSizes.music.width - musicTextX - Tokens.pill.text + 2 - (musicPillCover ? dotRoom : 0)

    // A workspace in the pill (its kanji) and in the overview (its tile).
    function workspaceSlot(index, view) {
        if (index >= workspaceIds.length)
            return null
        if (view === "overview") {
            const column = index % overviewColumns
            const row = Math.floor(index / overviewColumns)
            const tile = overviewTile
            return { x: Tokens.overview.margin + column * (tile.width + Tokens.overview.gap),
                y: Tokens.overview.margin + row * (tile.height + Tokens.overview.gap) + tile.height / 2,
                size: tile.label, corner: Tokens.radius.tile, width: tile.width, height: tile.height, inkX: tile.x, inkY: tile.y }
        }
        if (view !== "workspaces" && !(view === "osd" && osdShownKind === "workspace"))
            return null
        const current = workspaceIds.indexOf(workspaceId)
        const total = 27 * workspaceIds.length + (current >= 0 ? 6 : 0)
        const width = (index === current ? 33 : 27) * wb
        return { x: viewSizes[view].width / 2 + (index * 27 + (current >= 0 && index > current ? 6 : 0) - total / 2) * wb,
            y: compactHeight / 2, size: Math.round(13 * wb), corner: 9 * wb,
            width: width, height: 25 * wb, inkX: width / 2, inkY: 12.5 * wb }
    }
    function workspaceEmpty(id) { return workspaceAppsReady && (workspaceApps[id] || []).length === 0 }
    // How strong an idle tile and its kanji are: the empty ones recede. On the
    // notch's black they need more to be seen.
    function workspaceTileAlpha(id) { return (workspaceEmpty(id) ? 0.035 : 0.08) + (notch ? 0.035 : 0) }
    function workspaceInkAlpha(id) { return workspaceEmpty(id) ? 0.45 : 1 }

    function formatDate(date, format) {
        return date.toLocaleDateString(uiLocale, format)
    }

    // ── Panels ─────────────────────────────────────────────────────────────
    // `name` "" opens the player, or what there is without one.
    function openPanel(name) {
        if (disconnecting)
            return
        const target = name !== "" ? name : mediaAvailable ? "player" : hasDevice ? "details" : "control"
        manualRequested = false
        connectionNotice = false   // otherwise mode stays "device" over the panel
        pinnedOpen = true
        if (target === "calendar")
            calendarPage = ""
        if (target !== "control" || panel !== "control")
            controlPage = ""
        panel = target
        expanded = true
        hideTimer.stop()
        if (!shown)
            shown = true
        media.samplePosition()
    }
    function openControlPage(page) {
        openPanel("control")
        controlPage = page
    }

    function togglePanel(name) {
        // Without media there are no lyrics: don't open another panel instead.
        if (name === "lyrics" && !mediaAvailable && panel !== "lyrics")
            return
        if (shown && expanded && panel === name)
            closePanel()
        else
            openPanel(name)
    }

    function closePanel() {
        if (!expanded)
            return
        pinnedOpen = false
        expanded = false
        if (!musicStays && !connectionNotice)
            releaseIsland()
    }
    // Escape: first out of a control centre page, then out of the panel.
    function goBack() {
        if (mode === "control" && controlPage !== "")
            controlPage = ""
        else if (mode === "calendar" && calendarPage !== "")
            calendarPage = ""
        else
            closePanel()
    }

    // ── Notices ────────────────────────────────────────────────────────────
    // Returns whether the notice was shown (not during the katana cut).
    function showNotice(icon, title, detail, tone, action, event) {
        if (disconnecting || title === "")
            return false
        notices.show(icon, title, detail, tone, action, event)
        return true
    }
    // A click on it, outside its button.
    function pressNotice(follow, notice) {
        if (strayClick())
            return
        strayClickAt = Date.now()
        if (notice.icon === "timer")
            hushTimer()
        if (follow && notice.event) {
            calendarEvent = notice.event
            openPanel("calendar")
        }
        notices.dismiss(notice.id)
    }

    // ── Timer ──────────────────────────────────────────────────────────────
    // What the user does about a timer that ended also ends its sound.
    function hushTimer() { timerSoundProcess.running = false }
    function startTimer(seconds) {
        hushTimer()
        if (!countdown.start(seconds))
            return
        idleSuppressed = false
        if (!shown && !fullscreenApp)
            shown = true
    }

    function toggleTimer() {
        countdown.toggle()
    }

    function extendTimer(seconds) {
        countdown.extend(seconds)
    }

    // From the notice that a countdown ended. The second click of a double one
    // finds another view under the pointer: it is not for it.
    property double strayClickAt: 0
    function strayClick() { return Date.now() - strayClickAt < 400 }
    function runNoticeAction(notice) {
        if (strayClick())
            return
        strayClickAt = Date.now()
        if (notice.action === "snooze")
            startTimer(300)
        else if (notice.action === "join")
            Qt.openUrlExternally(Logic.calendarLink(notice.event?.meet))
        notices.dismiss(notice.id)
    }

    function cancelTimer() {
        countdown.cancel()
        if (shown && !expanded && !musicStays && !manualRequested && !connectionNotice)
            releaseIsland()
    }

    // Left click on the compact island.
    function primaryAction() {
        if (strayClick())
            return
        if (!expanded)
            openPanel(Logic.expansionPanelFor(mode, false))
    }

    // Right click: the control centre from any pill, and out of a panel.
    function secondaryAction() {
        if (expanded)
            collapseIsland()
        else if (!strayClick())
            openPanel("control")
    }

    function releaseIsland() {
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
        if (kind === "workspace" && fullscreenApp)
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
        if (!media.canToggle)
            return
        predictedPlaying = !displayPlaying
        predictionTimeout.restart()
        media.toggle()
    }

    function changeVolume(delta) { systemState.changeVolume(delta) }

    // ── Track and position ─────────────────────────────────────────────────
    // Takes the followed player's track. The last one stays on screen while
    // the player is away or the music goes: see trackClearTimer.
    function adoptTrack() {
        const track = media.track()
        if (!track)
            return
        trackClearTimer.stop()
        // The old lyrics go with the old track, or its first line would show
        // until the new ones are found.
        if (track.title !== trackTitle || track.artist !== trackArtist) {
            lyricsPending = config.lyrics !== false && track.title !== ""
            clearLyrics()
            lyricsKey = ""
        }
        trackTitle = track.title
        trackArtist = track.artist
        trackLength = track.length
        trackUrl = track.url
        albumArtFromBrowser = track.fromBrowser   // before the address, which starts it all
        albumArtUrl = track.artUrl
        media.samplePosition()
        // The content enters now if the cover's palette is known, or with it.
        if (waitingForTrackMetadata && trackEntryReady())
            beginTrackEntry()
    }
    function clearTrack() {
        trackTitle = ""
        trackArtist = ""
        trackUrl = ""
        albumArtUrl = ""
        trackPosition = 0
        trackLength = 0
        positionSampledAt = 0
        cavaLevels = []
    }
    // Out of sight the line stays put, so the island is not redrawn for it.
    readonly property bool lyricsOnScreen: shown && (mode === "music" || mode === "player" || mode === "lyrics")
    // Back in sight: catch up before the first frame. lyricIndexFrom only holds
    // on to the old line if it is less than 1.2 s ahead.
    onLyricsOnScreenChanged: {
        if (!lyricsOnScreen)
            return
        media.samplePosition()
        updateLyricIndex()
    }

    function adoptPosition() {
        const position = media.position()
        if (position < 0)
            return
        trackPosition = position
        positionSampledAt = Date.now()
        if (lyricsOnScreen)
            updateLyricIndex()
    }

    function estimatedPosition() {
        if (media.raw !== "playing" || positionSampledAt <= 0)
            return trackPosition
        return trackPosition + (Date.now() - positionSampledAt) / 1000
    }

    function parseLyrics(text) {
        const result = Logic.parseLyricsText(text)
        lyricLines = result.lines
        lyricsSynced = result.synced
        lyricsPending = false
        lyricIndex = -1
        updateLyricIndex()
    }

    function clearLyrics() {
        lyricLines = []
        lyricsSynced = false
        lyricIndex = -1
    }

    // Each line shows slightly early so it lands with the vocal. Bluetooth
    // plays about a quarter of a second after the player's position.
    readonly property real lyricLead: String(systemState.sink?.name ?? "").startsWith("bluez_output") ? 0 : 0.25
    function updateLyricIndex() {
        if (!lyricsSynced)
            return
        const found = Logic.lyricIndexFrom(lyricLines, estimatedPosition() + lyricLead, lyricIndex)
        if (found !== lyricIndex)
            lyricIndex = found
    }

    function requestLyrics() {
        if (config.lyrics === false || trackTitle === "") {
            if (lyricsProcess.running)
                lyricsProcess.running = false
            lyricsRequestKey = ""
            clearLyrics()
            lyricsPending = false
            lyricsKey = ""
            return
        }
        const key = trackArtist + "\u001f" + trackTitle + "\u001f" + trackUrl
        if (key === lyricsKey)
            return
        lyricsKey = key
        lyricsPending = true
        clearLyrics()
        if (lyricsProcess.running) {
            // Stop the stale lookup; its onExited asks again for this track,
            // even when it was this same track (a lookup made to look again).
            lyricsRequestKey = ""
            lyricsProcess.running = false
            return
        }
        lyricsRequestKey = key
        lyricsProcess.command = ["python3", "-X", "utf8", "-I", Quickshell.shellDir + "/scripts/lyrics.py",
            trackArtist, trackTitle, "", String(Math.round(trackLength)), trackUrl]
        lyricsProcess.running = true
    }

    readonly property bool twelveHours: Logic.twelveHours(config.use24h, Qt.locale().timeFormat(Locale.ShortFormat))
    function formatClock(date) {
        return twelveHours
            ? Qt.formatTime(date, "h:mm ap")
            : Qt.formatTime(date, "HH:mm")
    }

    // Opens the panel that goes with what the island shows, under any OSD
    // (Logic.expansionPanelFor); the first gesture only brings it out.
    function expandIsland() {
        if (!shown) {
            manualRequested = true
            pinnedOpen = false
            expanded = false
            shown = true
            hideTimer.restart()
            return
        }
        expandFully()
    }

    function expandFully() {
        if (!expanded)
            openPanel(Logic.expansionPanelFor(mode === "device" ? "device" : baseView, true))
    }

    // The player panel is the only place with a spectrum: CAVA runs just
    // while it is open.
    readonly property bool cavaWanted: musicPlaying && mode === "player" && systemState.has("cava")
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
        if (expanded && restingVisible) {
            closePanel()
            return
        }
        if (expanded) {
            pinnedOpen = false
            expanded = false
            if (!musicStays) {
                // Nothing else keeps the compact island open: let it time out.
                manualRequested = true
                hideTimer.restart()
            }
            return
        }
        if (notices.shown.length > 0) {
            hushTimer()
            notices.dismiss(notices.shown[0].id)
            return
        }
        if (toggleLyricLine())
            return
        pinnedOpen = false
        manualRequested = false
        connectionNotice = false
        hideTimer.stop()
        releaseIsland()
    }

    function canToggleLyricLine() {
        // Avoid toggling between lines, where the choice would be invisible.
        return notch && shown && !expanded && mode === "music" && showLyrics && (currentLyric !== "" || !lyricLineEnabled)
    }

    function toggleLyricLine() {
        if (!canToggleLyricLine())
            return false
        lyricLineEnabled = !lyricLineEnabled
        saveLyricLine()
        return true
    }

    function hideIsland() {
        // A long swipe up: in bar mode, out of a full-screen app, it would
        // only fold back to this same pill, so in the notch it toggles too.
        if (barMode && !fullscreenApp && notices.shown.length === 0 && toggleLyricLine())
            return
        pinnedOpen = false
        expanded = false
        manualRequested = false
        connectionNotice = false
        hideTimer.stop()
        hushTimer()
        notices.clear()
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

    // One line of CAVA, 60 times a second: a level per bar, each with its ";".
    property string spectrumFrame: ""
    function updateSpectrum(frame) {
        // In silence they are all the same.
        if (frame === spectrumFrame && cavaLevels.length > 0)
            return
        spectrumFrame = frame
        const levels = frame.split(";")
        if (levels[levels.length - 1].trim() === "")
            levels.pop()
        cavaLevels = levels
    }

    // Charge of the earbuds, -1 when unknown.
    readonly property int batteryLevel: battery === "" || !Number.isFinite(Number(battery)) ? -1 : Math.round(Number(battery))

    function queueTrackChange(direction) {
        media.step(direction)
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
        paletteProcessFromBrowser = albumArtFromBrowser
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
            noCoverTimer.stop()
            requestTrackPalette()
        } else if (mediaAvailable) {
            noCoverTimer.restart()
        }
    }
    // Browsers announce the title first and the cover a moment later: only a
    // track that stays without one goes back to the theme's colours.
    Timer {
        id: noCoverTimer
        interval: 800
        onTriggered: if (root.albumArtUrl === "" && root.mediaAvailable) root.requestTrackPalette()
    }
    // In the Tide theme the palette only tints accents, so a new track does
    // not wait for it.
    function trackEntryReady() {
        return tideTheme || trackPaletteSettled()
    }

    function seekToFraction(fraction) {
        if (trackLength <= 0 || !media.canSeek)
            return
        trackPosition = Math.max(0, Math.min(trackLength, fraction * trackLength))
        positionSampledAt = Date.now()
        updateLyricIndex()
        media.seek(trackPosition)
    }

    function beginTrackEntry() {
        waitingForTrackMetadata = false
        trackMetadataTimeout.stop()
        swipeOffset = -swipeDirection * card.width
        trackEnterAnimation.restart()
    }

    // Super + three-finger swipe changes track, and only where the track is
    // on screen: the collapsed music view or the expanded player.
    readonly property bool trackSwipeAllowed: mediaAvailable && shown && !disconnecting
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
        if (Math.abs(swipeOffset) < trackSwipeThreshold) {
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
        updateHoverPills()
        applyCardGeometry()
    }

    // Once the mode has followed: a pill that is leaving keeps its width.
    onConnectionNoticeChanged: Qt.callLater(updateHoverPills)

    onSystemPanelChanged: if (systemPanel) systemState.refreshToggles()

    onIdleClockEnabledChanged: {
        if (idleClockEnabled && !shown && !fullscreenApp)
            shown = true
        else if (!idleClockEnabled)
            Qt.callLater(leaveIdleClock)   // `restingVisible` may not have followed yet
    }
    function leaveIdleClock() {
        if (!idleClockEnabled && shown && mode === "clock" && !manualRequested && !musicStays)
            releaseIsland()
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
        if ((idleClockEnabled || barMode) && !fullscreenApp)
            shown = true
    }
    // Waybar's bar is measured again by the WorkspaceController.
    onBarModeChanged: {
        if (barMode) {
            if (shown)
                applyCardGeometry()
            else if (!fullscreenApp)
                shown = true
        } else if (!musicStays && !manualRequested && !connectionNotice && !pinnedOpen && !expanded) {
            Qt.callLater(releaseIsland)   // `restingVisible` may not have followed yet
        } else {
            applyCardGeometry()
        }
    }
    onRestYChanged: {
        // Coming off the edge, or back to it, takes the card's spring.
        if (!notch && shown && !entranceAnimation.running && !exitAnimation.running && !disconnecting)
            card.y = restY
        applyCardGeometry()   // the spring may be on its way to the old one
    }

    onExpandedChanged: {
        pointerVisited = expanded && hovered
        if (!expanded)
            panel = ""
        if (!expanded && connectionPending)
            Qt.callLater(() => {
                if (root.connectionPending && root.hasDevice && !root.disconnecting)
                    root.announceConnection()
                root.connectionPending = false
            })
        applyCardGeometry()
    }

    // The music takes the island, or lets it go (a seek does neither).
    onMusicEngagedChanged: {
        if (disconnecting)
            return
        if (musicStays) {
            hideTimer.stop()
            if (!shown)
                shown = true
        } else if (manualRequested || connectionNotice) {
            hideTimer.restart()
        } else if (!pinnedOpen) {
            releaseIsland()
        }
    }

    onMediaAvailableChanged: {
        if (mediaAvailable) {
            trackClearTimer.stop()
            return
        }
        // Its player closed: the panel folds rather than turning into another.
        if (expanded && (panel === "player" || panel === "lyrics"))
            closePanel()
        trackClearTimer.restart()
    }
    // Once the views that show the track have faded out.
    Timer {
        id: trackClearTimer
        interval: 500
        onTriggered: if (!root.mediaAvailable) root.clearTrack()
    }

    Connections {
        target: media
        function onRawChanged() {
            if (root.predictedPlaying === (media.raw === "playing"))
                root.predictedPlaying = undefined
            media.samplePosition()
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
        function privacy() { root.openControlPage("privacy") }
        function calendar() { root.togglePanel("calendar") }
        function overview() { root.togglePanel("overview") }
        function lyrics() { root.togglePanel("lyrics") }
        function startTimer(minutes: real) { root.startTimer(minutes * 60) }
        function toggleTimer() { root.toggleTimer() }
        function cancelTimer() { root.cancelTimer() }
        function toggleCaffeine() { systemState.caffeine = !systemState.caffeine }
        function notice(title: string, detail: string) {
            root.showNotice("bell", title, detail, root.toneFor("#0a84ff"))
        }
        function toggleIdleClock() {
            settings.setOverride("idleClock", !root.idleClockEnabled)
        }
        function focusWorkspace(id: int) { root.focusWorkspace(id) }
        function toggleSpecial(name: string) { root.toggleSpecial(name) }
        // Collapsed view: music, clock, device, workspaces, or "" (automatic).
        // An unknown name changes nothing: `view ?` just reports the current view.
        function view(name: string): string {
            if (name === "timer") return root.mode
            if (name === "" || ["music", "clock", "device", "workspaces"].includes(name))
                root.viewChoice = name
            return root.mode
        }
        function stepView(step: int): string { root.stepView(step); return root.mode }
        // Sent by the temporary click bind (see setClickOutsideBind).
        function clickOutside() { root.clickOutside() }
        function toggleBarMode() {
            settings.setOverride("barMode", !root.barMode)
        }
        function toggleShape() {
            settings.setOverride("shape", root.notch ? "pill" : "notch")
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
            const leaving = exitAnimation.running && card.opacity > 0
            exitAnimation.stop()
            if (reviving)
                playRevival()
            else if (leaving && !disconnecting)
                turnBack()
            else
                playEntrance()
        } else {
            if (disconnecting)
                return
            entranceAnimation.stop()
            turnBackFade.stop()
            stopMorph()
            exitAnimation.restart()
            trackSwipeAnimation.stop()
            trackEnterAnimation.stop()
            swipeReturnAnimation.stop()
            swipeGestureActive = false
            swipeRequestGeneration += 1
            waitingForTrackMetadata = false
            trackMetadataTimeout.stop()
            swipeOffset = 0
            pinnedOpen = false
            expanded = false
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
            root.failedPolls = scanFailed ? root.failedPolls + 1 : 0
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
                root.battery = root.pushedBattery >= 0 ? String(root.pushedBattery) : fields[1] || ""
                root.deviceAddress = fields[2] || ""
                if (!initialScan && root.deviceAddress.length > 0)
                    root.announceConnection()
            }
            if (!root.disconnecting)
                pollTimer.start()
        }
    }

    Process {
        id: trackPaletteProcess
        environment: theme.scriptEnvironment
        command: [Quickshell.shellDir + "/scripts/matugen-palette.sh",
            ...(root.paletteProcessFromBrowser ? ["--public"] : []), root.paletteProcessUrl]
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
        environment: theme.scriptEnvironment
        property string url: ""
        command: [Quickshell.shellDir + "/scripts/matugen-palette.sh", "--public", url]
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

    // spotifast only caches a track's lyrics while its lyrics view is open,
    // often long after the lookup gave up on them: while a Spotify track has
    // no synced lyrics, its cache file is watched and a change looks again.
    // Also during a lookup, which may have stopped waiting for the file.
    FileView {
        id: spotifastLyrics
        path: root.config.lyrics !== false && !root.lyricsSynced
            ? (Logic.spotifyTrackId(root.trackUrl) !== ""
                ? (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache")
                    + "/spotifast/lyrics/spotify-v2-" + Logic.spotifyTrackId(root.trackUrl) + ".json"
                : "") : ""
        watchChanges: true
        preload: false
        printErrors: false
        onFileChanged: {
            // A running lookup is let finish, then made to look again.
            if (lyricsProcess.running) {
                root.lyricsRequestKey = ""
                return
            }
            root.lyricsKey = ""
            root.requestLyrics()
        }
    }

    readonly property string lyricLineFolder: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/island-shell"
    FileView {
        id: lyricLineFile
        path: root.lyricLineFolder + "/lyric-line.json"
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text())
                if (typeof saved.enabled === "boolean")
                    lyricLineMemory.enabled = saved.enabled
            } catch (error) {
                lyricLineMemory.enabled = true
            }
        }
    }
    Process {
        running: true
        command: ["sh", "-c", "umask 077; mkdir -p -- \"$1\" && chmod 700 -- \"$1\"", "sh", root.lyricLineFolder]
        onExited: exitCode => {
            root.lyricLineFolderReady = exitCode === 0
            if (root.lyricLineUnsaved)
                root.saveLyricLine()
        }
    }

    Timer {
        id: spotifastSessionTimer
        interval: 1200
        onTriggered: spotifastSession.reload()
    }

    // BlueZ announces the level; bluetoothctl is asked only for a device that
    // does not report it through Quickshell.
    readonly property int pushedBattery: {
        const device = systemState.bluetoothDevice(deviceAddress)
        return device && device.batteryAvailable ? Math.round(device.battery * 100) : -1
    }
    onPushedBatteryChanged: if (pushedBattery >= 0) battery = String(pushedBattery)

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
        id: timerSoundProcess
        command: [Quickshell.shellDir + "/scripts/play-sound.sh"]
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
    // settle, then only once a minute as a safety net. Without the service
    // (no adapter) it keeps polling every 2.5 s.
    readonly property string bluetoothConnected: Bluetooth.devices.values
        .filter(device => device.connected).map(device => device.address).sort().join(",")
    property int fastPolls: 0
    // Scans in a row that Bluetooth did not answer.
    property int failedPolls: 0
    onBluetoothConnectedChanged: {
        fastPolls = 4
        if (failedPolls > 0) {
            // It answers again: no need to wait for the slow turn.
            failedPolls = 0
            if (firstPoll && !watcher.running)
                pollTimer.restart()
        }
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
        interval: Logic.scanDelay(!!Bluetooth.defaultAdapter && (root.firstPoll || root.fastPolls > 0), root.failedPolls)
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
            // Over a full-screen window a pointer left there does not hold it.
            if (!root.musicStays && !root.pinnedOpen && (!root.hovered || root.fullscreenApp))
                root.releaseIsland()
        }
    }
    Timer {
        interval: 1000
        // Nothing else shows the position: it is read again as one of them comes.
        running: media.raw === "playing" && root.lyricsOnScreen
        repeat: true
        onTriggered: media.samplePosition()
    }
    Timer {
        id: batteryTimer
        // Each one is a process, and the charge goes down slowly.
        interval: 60000
        running: root.deviceAddress.length > 0 && root.pushedBattery < 0
        repeat: true
        onTriggered: {
            if (!batteryWatcher.running)
                batteryWatcher.running = true
        }
    }
    Timer {
        id: trackMetadataTimeout
        interval: 700
        repeat: false
        onTriggered: {
            if (!root.waitingForTrackMetadata)
                return
            // A cover still being downloaded gets a little longer.
            if (!root.trackEntryReady() && trackPaletteProcess.running
                    && Date.now() - root.metadataWaitStartedAt < 1500) {
                restart()
                return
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

    SpringMorph {
        id: morph
        onSettled: {
            root.revivalWidth = 0
            root.landTravellers()
            if (root.cutQueued) {
                root.cutQueued = false
                root.strike()
            }
        }
    }

    ParallelAnimation {
        id: revival
        NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 110 }
        NumberAnimation { target: root; property: "revivalLight"; from: 1; to: 0; duration: 520; easing.type: Easing.InOutSine }
        SequentialAnimation {
            PauseAnimation { duration: 130 }
            NumberAnimation { target: root; property: "detailsBaseOpacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
        }
    }

    ParallelAnimation {
        id: entranceAnimation
        NumberAnimation { target: card; property: "y"; from: -88; to: root.restY; duration: 340; easing.type: root.notch ? Easing.OutCubic : Easing.OutBack; easing.overshoot: 1.1 }
        // The notch is solid from the moment it shows.
        NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 180; easing.type: root.notch ? Easing.OutExpo : Easing.Linear }
        // Size targets are set by playEntrance() right before each run.
        NumberAnimation { id: entranceWidth; target: card; property: "width"; from: root.seedWidth; duration: 480; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        NumberAnimation { id: entranceHeight; target: card; property: "height"; from: root.seedHeight; duration: 360; easing.type: Easing.OutCubic }
        NumberAnimation { id: entranceRadius; target: card; property: "radius"; from: root.seedRadius; duration: 360; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: 100 }
            NumberAnimation { target: root; property: "detailsBaseOpacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
        }
        onFinished: {
            if (root.disconnecting)
                root.strike()
            else if (root.shown) {
                card.y = root.restY   // restY may have changed during the entrance
                root.applyCardGeometry()   // and so may the view: settle on its size
            }
        }
    }

    ParallelAnimation {
        id: turnBackFade
        NumberAnimation { target: card; property: "opacity"; to: 1; duration: Tokens.time.base }
        NumberAnimation { target: root; property: "detailsBaseOpacity"; to: 1; duration: Tokens.time.base }
    }

    SequentialAnimation {
        id: exitAnimation
        ParallelAnimation {
            NumberAnimation { target: card; property: "width"; to: root.seedWidth; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: card; property: "height"; to: root.seedHeight; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: card; property: "radius"; to: root.seedRadius; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "detailsBaseOpacity"; to: 0; duration: 150 }
            // With a panel open it goes back to the edge first.
            NumberAnimation { target: root; property: "detach"; to: root.notch ? 0 : 1; duration: 250; easing.type: Easing.InOutCubic }
            NumberAnimation { target: card; property: "y"; to: root.pillY; duration: 250; easing.type: Easing.InOutCubic }
        }
        ParallelAnimation {
            NumberAnimation { target: card; property: "y"; to: -88; duration: 260; easing.type: Easing.InCubic }
            NumberAnimation { target: card; property: "opacity"; to: 0; duration: 220; easing.type: root.notch ? Easing.InExpo : Easing.Linear }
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
            // Over a full-screen window that pointer was just left there.
            if (root.hovered && !root.fullscreenApp) {
                restart()
                return
            }
            root.osdKind = ""
            if (root.osdSummoned || root.fullscreenApp) {
                root.osdSummoned = false
                if (!root.musicStays && !root.manualRequested && !root.connectionNotice
                        && !root.pinnedOpen)
                    root.releaseIsland()
            }
        }
    }

    // ── Workspaces ─────────────────────────────────────────────────────────
    // While the island already rests as the workspace pill (bar mode) the
    // pill itself animates; otherwise the change shows as an OSD.
    onWorkspaceIdChanged: {
        if (workspaceId > 0 && mode !== "workspaces")
            showOsd("workspace", 0, false)
        // Landing on the one just picked: its kanji is the wide one now.
        if (workspacesFlying)
            applyCardGeometry()
    }
    // The pill width only depends on how many workspaces there are.
    readonly property int workspaceSlots: workspaceIds.length
    // A tile goes to its workspace; the one under an open special workspace
    // closes the special one, like the compact pill.
    function overviewPick(id, toplevel) {
        if (specialOpen && id === workspaceId) {
            toggleSpecial("")
        } else {
            focusWorkspace(id)
            toplevel?.wayland?.activate()
        }
        closePanel()
    }

    Timer {
        id: predictionTimeout
        interval: 1500
        onTriggered: root.predictedPlaying = undefined
    }

    Timer {
        id: lyricsDebounce
        interval: 150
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
        running: root.lyricsSynced && media.raw === "playing" && root.lyricsOnScreen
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
            // The track left meanwhile.
            if (root.lyricsKey === "")
                return
            root.parseLyrics(lyricsOutput.text)
        }
    }

    // For what moves slowly in the control centre (the battery's water, the button
    // of the power mode): one clock, so that two of them do not draw the island
    // twice. They ask for it with SlowClock.
    signal slowFrame(real seconds)
    property int slowFollowers: 0
    Timer {
        interval: 28
        repeat: true
        running: root.slowFollowers > 0
        onTriggered: root.slowFrame(interval / 1000)
    }

    PanelWindow {
        id: island
        property alias disconnectEffect: katanaCut
        // Anchored to the top alone, the compositor centres it. Every frame
        // of any animation redraws this whole surface and what is under it,
        // so it is only as big as the largest panel and its shadow.
        anchors { top: true }
        implicitWidth: screen ? Math.min(640, screen.width) : 640   // qmllint disable missing-property
        implicitHeight: 440
        color: "transparent"
        // Keep the layer surface alive for the whole transition. In particular,
        // do not let a transient opacity value unmap the surface mid-exit.
        visible: root.shown || entranceAnimation.running || exitAnimation.running
            || island.disconnectEffect.active || card.opacity > 0
        mask: Region {
            item: card
            radius: card.radius
            topLeftRadius: card.topRadius
            topRightRadius: topLeftRadius
        }
        // Normal: below Waybar's reserved space. Bar mode: on top of the bar.
        // With no bar there is nothing to sit on: it reserves its own strip.
        // The notch is always at the edge.
        exclusionMode: (root.barMode || root.notch) && strip === 0 ? ExclusionMode.Ignore : ExclusionMode.Normal
        readonly property real strip: root.ownStrip
        onStripChanged: {
            // Setting the zone also sets the mode, so the binding goes again.
            exclusiveZone = strip
            exclusionMode = Qt.binding(() => (root.barMode || root.notch) && strip === 0 ? ExclusionMode.Ignore : ExclusionMode.Normal)
        }
        // `monitor` (config) by name; the compositor's choice without one, or
        // while that one is not plugged in.
        readonly property ShellScreen wantedScreen: root.config.monitor === "" ? null
            : Quickshell.screens.find(entry => entry.name === root.config.monitor) ?? null
        Binding {
            target: island
            property: "screen"
            value: island.wantedScreen
            when: island.wantedScreen !== null
            restoreMode: Binding.RestoreNone
        }

        // Compositor blur behind the glass, kept one pixel inside the outline
        // and following the hover scale. It is dropped while the card is off
        // screen or shattering, so no stray blurred rectangle is left behind.
        readonly property bool cardBlurActive: root.glassBlur && root.attached < 0.98 && card.opacity > 0.02
            && card.y + card.height > 4 && !island.disconnectEffect.holding
        BackgroundEffect.blurRegion: cardBlurActive ? glassBlurRegion : null

        property var blurTrail: []
        FrameAnimation {
            running: island.cardBlurActive && (morph.running || entranceAnimation.running)
            onTriggered: island.blurTrail = island.blurTrail.slice(-2).concat([{
                left: card.x, right: card.x + card.width, bottom: card.y + card.height
            }])
            onRunningChanged: if (!running) island.blurTrail = []
        }

        readonly property Region glassBlurRegions: Region {
            id: glassBlurRegion
            // The region reaches the screen a couple of frames before the card
            // drawn with it: while it grows or moves, the region is what the
            // card covers now and covered then, or a blurred rim would run
            // ahead of the edges.
            readonly property var past: island.blurTrail[0]
            readonly property real centre: card.x + card.width / 2
            readonly property real visualLeft: centre - (centre - Math.max(card.x, past?.left ?? card.x)) * card.scale
            readonly property real visualWidth: centre + (Math.min(card.x + card.width, past?.right ?? Infinity) - centre) * card.scale - visualLeft
            readonly property real visualHeight: (Math.min(card.y + card.height, past?.bottom ?? Infinity) - card.y) * card.scale
            x: Math.ceil(visualLeft + 1)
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
            windows: [island].concat(timerWindow.visible ? [timerWindow] : [], noticeWindow.visible ? [noticeWindow] : [])
            active: root.systemPanel && root.shown
            onCleared: if (root.systemPanel) root.closePanel()
        }

        Item {
            id: cardShadow
            x: card.x
            y: card.y
            width: card.width
            height: card.height
            // A shadow would show through translucent glass, so only the opaque
            // surfaces, Matugen's and the notch, cast one.
            // It goes as the island holds its breath before the cut.
            opacity: root.glassOpacity < 0.9 && root.attached === 0 ? 0
                : (root.glassOpacity < 0.9 ? root.attached : 1) * (island.disconnectEffect.holding ? Math.max(0, 1 - island.disconnectEffect.clock / island.disconnectEffect.beats.x)
                : card.opacity * card.opacity)
            visible: opacity > 0.01
            scale: card.scale
            transformOrigin: Item.Top

            SoftShadow { anchors.fill: parent; radius: card.radius }
        }
        SpecialLight {
            host: card
            notch: root.notch
            detach: root.detach
            tint: root.specialAccent
            lit: root.specialOpen && !root.expanded && !root.disconnecting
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
            readonly property real ear: root.earFor(radius) * root.attached
            readonly property real topRadius: radius * (1 - root.attached)
            readonly property color surface: root.tideTheme
                ? Qt.rgba(root.tidePanel.r, root.tidePanel.g, root.tidePanel.b,
                    root.disconnecting ? Math.max(0.92, root.glassOpacity) : root.glassOpacity)
                : root.themeSurfaceLow
            // Open, the notch keeps its colour at the top and clears into
            // glass further down: it does not turn into another thing.
            readonly property color smoke: root.tideTheme ? Qt.rgba(0, 0, 0, root.glassOpacity) : surface
            // The notch is drawn by its own surface.
            color: root.notch ? "transparent" : surface
            Behavior on color { ColorAnimation { duration: 160 } }
            opacity: 0
            clip: !root.notch
            antialiasing: true
            transformOrigin: Item.Top
            focus: true
            Keys.onEscapePressed: root.goBack()
            // Leans towards the pointer, and gives a little when pressed.
            scale: root.expanded || root.config.hoverEffects === false ? 1 : root.pressed ? 0.97 : root.hovered ? 1.03 : 1
            Behavior on scale { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }

            HoverHandler {
                onHoveredChanged: {
                    root.hovered = hovered
                    // Keep a summoned island open while the pointer rests on it.
                    if (hovered) {
                        if (!root.connectionNotice || !root.fullscreenApp)
                            hideTimer.stop()
                    }
                    else if (root.manualRequested || root.connectionNotice)
                        hideTimer.restart()
                    else if ((root.osdSummoned || root.osdKind !== "") && !osdTimer.running)
                        osdTimer.restart()
                }
            }

            // Click to expand, right-click for the control centre (or to
            // fold), middle-click to play/pause,
            // scroll to change the volume. Buttons inside the player sit above
            // this area and keep their own clicks. Every wheel that a panel
            // does not use ends here (its margins, a list at its end): only the
            // player, where the volume is in sight, lets it be the volume.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: root.expanded ? Qt.ArrowCursor : Qt.PointingHandCursor
                onPressedChanged: root.pressed = pressed
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton)
                        root.secondaryAction()
                    else if (mouse.button === Qt.MiddleButton)
                        root.togglePlayback()
                    else
                        root.primaryAction()
                }
                onWheel: (wheel) => {
                    if (wheel.angleDelta.y !== 0 && (!root.expanded || root.mode === "player"))
                        root.changeVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
                }
            }

            NotchSurface {
                visible: root.notch
                radius: card.radius
                ear: card.ear
                detach: root.detach
                drop: card.y
                fill: root.notchColor
                base: root.interpolateColor(card.smoke, root.notchColor, root.attached)
            }
            // Theme-tinted surface used while no media is available.
            TrackBackdrop {
                anchors.fill: parent
                radius: parent.radius
                // Fades on its own as the media comes and goes, never behind the fold.
                property real presence: root.mediaAvailable || root.tideTheme ? 0 : 0.55
                opacity: presence * root.panelTint
                visible: opacity > 0
                surface: root.themeSurface
                surfaceLow: root.themeSurfaceLow
                primary: root.themePrimary
                secondary: root.themeSecondary
                tertiary: root.themeTertiary
                Behavior on presence { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            }

            TrackBackdrop {
                id: coverBackdrop
                anchors.fill: parent
                radius: parent.radius
                visible: root.mediaAvailable && !root.tideTheme && root.panelTint > 0
                opacity: (1 - root.trackGradientProgress) * root.panelTint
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
                visible: root.mediaAvailable && !root.tideTheme && root.panelTint > 0
                opacity: root.trackGradientProgress * root.panelTint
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
                visible: root.tideTheme && !root.notch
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
                visible: !root.tideTheme && root.panelTint > 0
                opacity: root.panelTint
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.07) }
                    GradientStop { position: 0.42; color: "transparent" }
                }
            }

            // Ambient light from the cover's accent, pooled around the artwork.
            AmbientGlow {
                anchors.fill: parent
                radius: card.radius
                fade: root.fadeFor(card.height)
                tint: root.accentPrimary
                readonly property bool lit: root.tideTheme && root.musicPlaying
                    && (root.mode === "player" || root.mode === "lyrics" || root.mode === "music")
                opacity: lit ? (root.mode === "music" ? 0.7 : 1) : 0
                Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
            }

            Item {
                id: viewport
                anchors.fill: parent
                clip: true

                Item {
                    id: roundedContentLayer
                    anchors.fill: parent
                    // Views keep clear of the corners once they rest. Left on,
                    // it draws every change twice and doubles the player's cost.
                    layer.enabled: morph.running || entranceAnimation.running || exitAnimation.running
                        || root.swipeOffset !== 0 || root.pageTurning || katanaCut.holding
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

                        CompactWorkspacesView { shell: root }
                        CompactClockView { shell: root }
                        CompactOsdView { shell: root }
                        CompactDeviceView { id: deviceView; shell: root }
                        CompactMusicView { shell: root }

                        PanelView { shell: root; modeName: "player"; content: Component { PlayerView { shell: root } } }
                        PanelView { shell: root; modeName: "lyrics"; content: Component { LyricsView { shell: root } } }
                        PanelView { shell: root; modeName: "control"; content: Component { ControlCenter { shell: root } } }
                        PanelView { shell: root; modeName: "calendar"; content: Component { CalendarView { shell: root } } }
                        PanelView { shell: root; modeName: "overview"; held: root.workspacesFlying; content: Component { WorkspaceOverview { shell: root } } }
                        PanelView { shell: root; modeName: "details"; content: Component { DeviceDetailsView { shell: root } } }

                        // What two views share, on its way from one to the other.
                        Traveller {
                            id: travelCover
                            shell: root
                            kind: "cover"
                            width: size
                            height: size
                            CoverArt { anchors.fill: parent; shell: root; radius: travelCover.corner }
                        }
                        Traveller {
                            id: travelClock
                            shell: root
                            kind: "clock"
                            height: travelTime.height
                            Text {
                                id: travelTime
                                textFormat: Text.PlainText
                                text: root.formatClock(root.now)
                                color: root.themeOnSurface
                                transformOrigin: Item.Left
                                scale: travelClock.size / Tokens.text.display
                                font.family: root.uiFont
                                font.pixelSize: Tokens.text.display
                                font.weight: Font.DemiBold
                                font.features: { "tnum": 1 }
                            }
                        }
                        TravellingText { id: travelTitle; shell: root; kind: "title"; text: root.trackTitle || root.tr("Now playing") }
                        TravellingText { id: travelLyric; shell: root; kind: "lyric"; text: root.currentLyric }
                        TravellingBud { id: travelLeft; shell: root; kind: "budLeft"; part: "left" }
                        TravellingBud { id: travelRight; shell: root; kind: "budRight"; part: "right" }
                        TravellingText { id: travelName; shell: root; kind: "name"; text: root.deviceLabel }
                        Repeater {
                            id: travelTiles
                            model: root.workspaceSlots
                            delegate: TravellingTile { shell: root }
                        }
                        // The wallpaper, kept decoded for the overview (same
                        // sourceSize as WorkspaceScreen).
                        Image {
                            id: paper
                            source: workspaces.wallpaper
                            sourceSize.width: 512
                            asynchronous: true
                            visible: false
                        }
                        // Covers of the neighbouring tracks, kept decoded (same
                        // sourceSize as CoverArt) for an instant swipe.
                        Repeater {
                            model: 3
                            Image {
                                required property int index
                                source: [root.albumArt, covers.fileFor(root.previousArtUrl), covers.fileFor(root.nextArtUrl)][index]
                                sourceSize: Qt.size(256, 256)
                                asynchronous: true
                                visible: false
                            }
                        }
                    }
                }

                Rectangle {
                    id: roundedViewportMask
                    width: card.width
                    height: card.height
                    radius: card.radius
                    topLeftRadius: card.topRadius
                    topRightRadius: topLeftRadius
                    color: "white"
                    visible: false
                }
            }

            // The dots are small: what opens their page is the end of the pill.
            MouseArea {
                anchors.right: parent.right
                width: 24
                height: root.compactHeight
                visible: root.dotRoom > 0 && !root.expanded
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openControlPage("privacy")
            }
            PrivacyDots {
                shell: root
                anchors.right: parent.right
                anchors.rightMargin: 8
                // The pill's, not the card's: it would come down with a panel.
                y: (root.compactHeight - height) / 2
            }

            // The light it is born out of after the cut: it spreads from the
            // crack to the ends as it fades.
            Glint {
                anchors.fill: parent
                radius: card.radius
                fade: root.fadeFor(card.height)
                tint: root.themePrimary
                strength: 1.5 * root.revivalLight
                spread: 40 + 150 * (1 - root.revivalLight)
            }

            // The edge, drawn above everything so it stays crisp: lit glass, or
            // a plain line on the wallpaper's surface. The notch has
            // neither until it comes off: it is one with the edge of the screen.
            GlassRim {
                anchors.fill: parent
                radius: card.radius
                visible: root.tideTheme && root.attached < 1
                opacity: 1 - root.attached
            }
            Rectangle {
                id: cardOutline
                visible: root.panelTint > 0 && !root.tideTheme
                opacity: root.panelTint
                anchors.fill: parent
                radius: parent.radius
                color: "transparent"
                antialiasing: true
                border.width: 1
                border.color: root.mediaAvailable
                    ? Qt.rgba(root.trackPrimary.r, root.trackPrimary.g, root.trackPrimary.b, 0.22)
                    : Qt.rgba(root.themeOnSurface.r, root.themeOnSurface.g, root.themeOnSurface.b, 0.09)
                Behavior on border.color { ColorAnimation { duration: 320 } }
            }
        }

        DisconnectEffect {
            id: katanaCut
            target: card
            reach: root.notch ? Math.ceil(Math.max(root.compactEar, 12)) + 2 : 4
            accent: root.themePrimary
            onReleased: root.finishDisconnect()
        }
    }

    TimerWindow {
        id: timerWindow
        shell: root
        host: island
        islandCard: card
    }
    NoticeWindow {
        id: noticeWindow
        shell: root
        host: island
    }
}
