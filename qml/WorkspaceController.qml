pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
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


    // Name of the island's monitor ("" while the window has no screen).
    required property string screenName
    // Bar mode: Waybar's bar is measured so the island is centred on it.
    required property bool barMode
    // The workspace overview is open: its app list follows window events.
    required property bool overviewOpen

    // ── Workspaces ─────────────────────────────────────────────────────────
    // Regular workspaces only; special ones have negative ids.
    readonly property int workspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
    readonly property var workspaceIds: Logic.workspaceIdsFor(
        Hyprland.workspaces.values.map(workspace => workspace.id), workspaceId)
    readonly property var kanjiNumbers: ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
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
        const monitor = Hyprland.monitors.values.find(entry => entry.name === screenName) ?? Hyprland.focusedMonitor
        const special = specialOpen
            ? Hyprland.workspaces.values.find(entry => entry.name === "special:" + specialWorkspace) : null
        return [monitor?.activeWorkspace, special].some(workspace =>
            workspace?.toplevels.values.some(window => window.wayland?.fullscreen === true) ?? false)
    }

    // ── Bar mode ────────────────────────────────────────────────────────────
    // Vertical centre of Waybar's bar in screen pixels (read from Hyprland's
    // layer list; Waybar's margin-top 3 + height 45 until then).
    property real barCenterY: 25.5

    // ── Workspace overview: the apps open on each workspace ────────────────
    // Read from `hyprctl clients -j` when the overview opens and, while it is
    // open, whenever a window opens, closes or moves.
    property var workspaceApps: ({})
    property bool workspaceAppsReady: false

    onBarModeChanged: if (barMode) barProbe.running = true
    onOverviewOpenChanged: if (overviewOpen) clientsProbe.running = true
    Component.onCompleted: {
        specialProbe.running = true
        if (barMode)
            barProbe.running = true
    }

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

    function workspaceLabel(id) { return id >= 1 && id <= 10 ? kanjiNumbers[id - 1] : String(id) }

    function toggleSpecial(name) {
        const target = Logic.specialName(name || specialWorkspace)
        // Only plain names reach the dispatcher.
        if (!/^[A-Za-z0-9_-]+$/.test(target))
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

    // Finds Waybar's bar so the island is centred on it.
    function readBarGeometry(text) {
        const center = Logic.barCenterFromLayers(text, screenName)
        if (center !== null)
            barCenterY = center
    }

    function readWorkspaceApps(text) {
        const apps = Logic.groupWorkspaceApps(text)
        if (apps === null)
            return
        workspaceApps = apps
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

    // Waybar (re)opening can change its height: measure it again.
    Connections {
        target: Hyprland
        enabled: controller.barMode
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
