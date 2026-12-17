pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "logic.js" as Logic

// Owns what the island knows about Hyprland's workspaces: the focused one
// and the list the pill shows, the special workspace open on this monitor,
// the apps on each workspace (for the overview), where Waybar's bar sits
// (bar mode), whether a window fills this monitor, and the dispatchers that
// focus a workspace or toggle a special one. It shows nothing itself: EarbudIsland decides when the pill, the OSD
// or the overview appear.
Scope {
    id: controller

    // Under another compositor there is no one to ask: no workspaces, and
    // nothing here runs.
    readonly property bool available: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? "") !== ""

    // "numbers", "kanji", "dots" or the labels themselves (config.json).
    property var labels: "numbers"

    // Name of the island's monitor ("" while the window has no screen).
    required property string screenName
    // Bar mode: Waybar's bar is measured so the island is centred on it.
    required property bool barMode
    // The workspace overview is open: its app list follows window events.
    required property bool overviewOpen

    // ── Workspaces ─────────────────────────────────────────────────────────
    // Regular workspaces only; special ones have negative ids. So do those with a
    // name and no number, of which only the one in use is shown.
    readonly property int workspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
    readonly property var workspaceIds: Logic.workspaceIdsFor(
        Hyprland.workspaces.values.map(workspace => workspace.id), workspaceId,
        Logic.isNamedWorkspace(Hyprland.focusedWorkspace))
    // Hyprland 0.57+ with hyprland.lua takes Lua dispatchers, classic
    // configs the old syntax; Quickshell tells which one is in use.
    // Hyprland can toggle back and forth when asked for the current
    // workspace, so that request is skipped. Right after a switch the focused
    // workspace may not be updated yet: compare with the last request then.
    property int requestedWorkspace: -1

    // ── Special workspace (Super+A, "special:magic") ───────────────────────
    // Name of the special workspace open on this island's monitor, "" when
    // none. The pill does not show it: it keeps pointing at the workspace
    // underneath (the one Super+A returns to), and clicking that closes it.
    property string specialWorkspace: ""
    readonly property bool specialOpen: specialWorkspace !== ""

    // ── Full screen ─────────────────────────────────────────────────────────
    // A window (a video, a game) fills this monitor, in its workspace or in
    // the special one open over it. A maximised window does not count: it
    // leaves the bar in sight, and so Hyprland's own `hasfullscreen`, true for
    // both, is no use here.
    readonly property bool fullscreen: {
        if (!available)
            return ToplevelManager.activeToplevel?.fullscreen === true
        const monitor = Hyprland.monitors.values.find(entry => entry.name === screenName) ?? Hyprland.focusedMonitor
        const special = specialOpen
            ? Hyprland.workspaces.values.find(entry => entry.name === "special:" + specialWorkspace) : null
        return [monitor?.activeWorkspace, special].some(workspace =>
            workspace?.toplevels.values.some(window => window.wayland?.fullscreen === true) ?? false)
    }

    // Width over height of this screen as it is seen, for the overview.
    readonly property real screenRatio: {
        const monitor = Hyprland.monitors.values.find(entry => entry.name === screenName)
        if (!monitor || !(monitor.width > 0 && monitor.height > 0))
            return 16 / 9
        const ratio = monitor.width / monitor.height
        return (monitor.lastIpcObject?.transform ?? 0) % 2 === 1 ? 1 / ratio : ratio
    }

    // ── Bar mode ────────────────────────────────────────────────────────────
    // Vertical centre of the top bar (Waybar or another) in the compositor's
    // pixels, read from Hyprland's layer list; a usual bar's until then.
    property real barCenterY: 25.5
    // Looked for and not there: the island is the bar, and keeps its place.
    property bool barMissing: false

    // ── Workspace overview: the apps open on each workspace ────────────────
    // Read from `hyprctl clients -j` when the overview opens and, while it is
    // open, whenever a window opens, closes or moves.
    property var workspaceApps: ({})
    property bool workspaceAppsReady: false
    // Where each window is (Logic.workspaceWindows).
    property var workspaceWindows: ({})

    // ── The wallpaper, for the overview ────────────────────────────────────
    // "auto", "none" or a path (config.wallpaper).
    property string wallpaperChoice: "none"
    property url wallpaper: ""
    // With the hour of its last change: the same path may be another picture.
    function readWallpaper(text) {
        const [, stamp, path] = text.match(/^(\d+) (\/.+)/) ?? []
        wallpaper = path ? Logic.fileUrl(path) + "?" + stamp : ""
    }
    function findWallpaper() {
        if (wallpaperChoice === "none")
            wallpaper = ""
        else
            wallpaperProbe.running = true
    }
    onWallpaperChoiceChanged: findWallpaper()
    onScreenNameChanged: {
        findWallpaper()
        // Another monitor has a bar of its own, or none.
        barMisses = 0
        if (barMode && available)
            barProbeDelay.restart()
    }
    Process {
        id: wallpaperProbe
        command: [Quickshell.shellDir + "/scripts/wallpaper.sh", controller.screenName, controller.wallpaperChoice]
        stdout: StdioCollector { id: wallpaperOutput }
        onExited: controller.readWallpaper(wallpaperOutput.text)
    }

    onBarModeChanged: if (barMode && available) barProbe.running = true
    onOverviewOpenChanged: {
        if (!overviewOpen)
            return
        findWallpaper()
        if (available)
            clientsProbe.running = true
    }
    Component.onCompleted: {
        if (!available)
            return
        specialProbe.running = true
        if (barMode)
            barProbe.running = true
    }

    function focusWorkspace(id) {
        // The id ends up inside Lua code for Hyprland: only plain integers.
        id = Number(id)
        if (!available || !Number.isInteger(id) || id <= 0)
            return
        const current = workspaceRequestTimer.running ? requestedWorkspace : workspaceId
        if (id === current)
            return
        requestedWorkspace = id
        workspaceRequestTimer.restart()
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({ workspace = " + id + " })" : "workspace " + id)
    }

    function workspaceLabel(id) {
        return Logic.workspaceLabel(id, labels, id < 0 ? Hyprland.workspaces.values.find(workspace => workspace.id === id)?.name : "")
    }

    function toggleSpecial(name) {
        const target = Logic.specialName(name || specialWorkspace)
        // Only plain names reach the dispatcher.
        if (!available || !/^[A-Za-z0-9_-]+$/.test(target))
            return
        Hyprland.dispatch(Hyprland.usingLua
            ? "hl.dsp.workspace.toggle_special(\"" + target + "\")"
            : "togglespecialworkspace " + target)
    }

    function applySpecialEvent(eventData) {
        const name = Logic.parseSpecialEvent(eventData, screenName)
        if (name !== null)
            specialWorkspace = name
    }

    function readSpecialWorkspace(text) {
        const name = Logic.specialFromMonitors(text, screenName)
        if (name !== null)
            specialWorkspace = name
    }

    // Finds the top bar so the island is centred on it. A bar may take a
    // moment to appear when the session starts: it is only missing for good
    // after a second look.
    property int barMisses: 0
    function readBarGeometry(text) {
        const center = Logic.barCenterFromLayers(text, screenName)
        if (center !== null) {
            barMisses = 0
            barMissing = false
            barCenterY = center
        } else if (text.trim() !== "") {
            barMisses += 1
            barMissing = barMisses > 1
            if (!barMissing)
                barRetry.restart()
        }
    }
    Timer { id: barRetry; interval: 4000; onTriggered: if (controller.barMode) barProbe.running = true }

    function readWorkspaceApps(text) {
        const apps = Logic.groupWorkspaceApps(text)
        if (apps === null)
            return
        const windows = Logic.workspaceWindows(text, Hyprland.monitors.values.map(screen => ({ id: screen.id, x: screen.x, y: screen.y,
            width: screen.width, height: screen.height, scale: screen.scale || 1, transform: screen.lastIpcObject?.transform ?? 0 })))
        // The overview opens on what it knew and this comes a moment later:
        // new objects that say the same would capture every window again.
        const same = (a, b) => JSON.stringify(a) === JSON.stringify(b)
        if (!same(apps, workspaceApps))
            workspaceApps = apps
        if (!same(windows, workspaceWindows))
            workspaceWindows = windows
        workspaceAppsReady = true
    }

    Timer { id: workspaceRequestTimer; interval: 700 }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial")
                controller.applySpecialEvent(event.data)
        }
    }
    Process {
        id: specialProbe
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector { id: specialProbeOutput }
        onExited: controller.readSpecialWorkspace(specialProbeOutput.text)
    }

    // A bar (re)opening can change its height: measure it again.
    Connections {
        target: Hyprland
        enabled: controller.barMode
        function onRawEvent(event) {
            if ((event.name === "openlayer" || event.name === "closelayer") && event.data !== "earbud-island")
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
        // With the monitors: where a layer is counts from the whole desktop.
        command: ["sh", "-c", "monitors=$(hyprctl monitors -j) && layers=$(hyprctl layers -j) && printf '[%s,%s]' \"$monitors\" \"$layers\""]
        stdout: StdioCollector { id: barProbeOutput }
        onExited: controller.readBarGeometry(barProbeOutput.text)
    }

    Connections {
        target: Hyprland
        enabled: controller.overviewOpen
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
        onExited: controller.readWorkspaceApps(clientsProbeOutput.text)
    }
}
