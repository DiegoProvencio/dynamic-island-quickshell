pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import "logic.js" as Logic

// Owns what the OSD and the battery warnings react to: volume changes on the
// default output, the screen backlight (and setting its level), the power
// source and the laptop battery, and the arming that keeps start-up values
// and output switches from flashing an OSD. It only reports: `requested`
// asks for an OSD and `batteryLow` for a notice. Showing them (osdKind,
// osdTimer, the notices) stays in EarbudIsland, because it decides `mode`.
Scope {
    id: controller


    // The EarbudIsland configuration (config.json plus overrides).
    required property var config
    // True during the katana cut, when no notice can show: a low-battery
    // warning waits and EarbudIsland calls checkLaptopBattery() after it.
    required property bool disconnecting

    // An OSD of `kind` ("volume", "brightness", "power") for `value` (0–1.5).
    signal requested(string kind, real value, bool muted)
    // The laptop battery crossed 20 % (or 10 %, `critical`) while discharging.
    signal batteryLow(int level, bool critical)

    // False after start-up and output switches until armTimer fires; the
    // island shows no OSD meanwhile (see EarbudIsland.showOsd).
    property bool armed: false
    // Last level seen on the default output, to tell a change from a switch.
    property int sinkId: -1
    property real lastVolume: -1
    property bool lastMuted: false
    // Backlight device under /sys/class/backlight, "" without one.
    property string backlightDevice: ""
    property real lastBrightness: -1
    // Level from before the screen dimmed by itself, -1 when it has not.
    property real undimmedBrightness: -1
    // Level waiting for the last change to end, -1 when none.
    property real pendingBrightness: -1
    // Lowest threshold already warned about (100: none) while discharging.
    property int batteryWarned: 100

    // A device change reroutes the audio: no OSD for that.
    function disarm() {
        armed = false
        armTimer.restart()
    }

    // ── Volume ──────────────────────────────────────────────────────────────
    // Only a change on the same output is a volume change. Switching outputs
    // (earbuds in or out) just records the new output's level silently.
    // Record the current output's level without showing anything, so the
    // first real change on a new (or the start-up) sink is compared against it.
    function recordVolumeBaseline() {
        const sink = Pipewire.defaultAudioSink
        if (!sink || !sink.audio)
            return
        sinkId = sink.id
        lastVolume = sink.audio.volume
        lastMuted = sink.audio.muted
    }

    function volumeMaybeChanged() {
        const sink = Pipewire.defaultAudioSink
        if (!sink || !sink.audio)
            return
        const volume = sink.audio.volume
        const muted = sink.audio.muted
        const sameSink = sink.id === sinkId
        const changed = Math.abs(volume - lastVolume) > 0.001 || muted !== lastMuted
        sinkId = sink.id
        lastVolume = volume
        lastMuted = muted
        if (sameSink && changed)
            requested("volume", volume, muted)
    }

    // ── Brightness ──────────────────────────────────────────────────────────
    function setBrightness(level) {
        // Never fully dark: one percent is the floor.
        pendingBrightness = Math.max(0.01, Math.min(1, level))
        if (!brightnessProcess.running)
            flushBrightness()
    }

    function flushBrightness() {
        if (pendingBrightness < 0)
            return
        brightnessProcess.command = [Quickshell.shellDir + "/scripts/set-brightness.sh", backlightDevice,
            String(Math.round(pendingBrightness * 100))]
        pendingBrightness = -1
        brightnessProcess.running = true
    }

    // ── Power ───────────────────────────────────────────────────────────────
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
        // Retried after the cut (EarbudIsland.finishDisconnect).
        if (disconnecting)
            return
        batteryWarned = threshold
        batteryLow(level, threshold === 10)
    }

    // Ignore the initial values and device switches so they do not flash an OSD.
    Timer {
        id: armTimer
        interval: 2500
        running: true
        onTriggered: {
            controller.recordVolumeBaseline()
            controller.armed = true
        }
    }

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() { controller.disarm() }
    }

    Connections {
        target: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
        function onVolumeChanged() { controller.volumeMaybeChanged() }
        function onMutedChanged() { controller.volumeMaybeChanged() }
    }

    Process {
        id: backlightFinder
        running: true
        // With two graphics cards, the one that drives the laptop's panel.
        command: ["sh", "-c", "cd /sys/class/backlight 2>/dev/null && ls | grep -m1 -E '^(intel|amdgpu|apple)' || ls /sys/class/backlight 2>/dev/null | head -n 1"]
        stdout: StdioCollector {
            onStreamFinished: controller.backlightDevice = text.trim()
        }
    }

    FileView {
        id: maxBrightnessFile
        path: controller.backlightDevice ? "/sys/class/backlight/" + controller.backlightDevice + "/max_brightness" : ""
        printErrors: false
        onLoaded: brightnessFile.reload()
    }

    FileView {
        id: brightnessFile
        path: controller.backlightDevice ? "/sys/class/backlight/" + controller.backlightDevice + "/brightness" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const maximum = Number(maxBrightnessFile.text()) || 0
            const value = Number(text())
            if (maximum <= 0 || !Number.isFinite(value))
                return
            const level = value / maximum
            const change = Logic.brightnessChange(level, controller.lastBrightness, controller.undimmedBrightness, idleMonitor.isIdle)
            controller.undimmedBrightness = change.undimmed
            controller.lastBrightness = level
            if (controller.keysOnly ? Date.now() - controller.brightnessKeyAt < 1500 : change.announce)
                controller.requested("brightness", level, false)
        }
    }

    // With `osd.brightness` set to "keys", only the laptop's brightness keys are
    // announced: not a script, nor the screen that dims. Hyprland tells of each
    // press with a bind that leaves yours alone; it is added while the island
    // runs, never to a file, and again when the configuration is read anew.
    // Without Hyprland's Lua configuration it counts as `true`.
    readonly property bool keysOnly: Hyprland.usingLua && config.osd?.brightness === "keys"
    property double brightnessKeyAt: 0
    onKeysOnlyChanged: bindBrightnessKeys()
    Component.onCompleted: if (keysOnly) bindBrightnessKeys()
    function bindBrightnessKeys() {
        if (!Hyprland.usingLua)
            return
        const bind = key => "hl.bind(\"" + key + "\", hl.dsp.event(\"island-brightness\"), { non_consuming = true, locked = true, repeating = true })"
        Hyprland.dispatch("function() for _, b in ipairs(island_brightness_binds or {}) do b:remove() end island_brightness_binds = "
            + (keysOnly ? "{ " + bind("XF86MonBrightnessUp") + ", " + bind("XF86MonBrightnessDown") + " }" : "nil") + " end")
    }
    Connections {
        target: Hyprland
        enabled: controller.keysOnly
        function onRawEvent(event) {
            if (event.name === "custom" && event.data === "island-brightness")
                controller.brightnessKeyAt = Date.now()
            else if (event.name === "configreloaded")
                controller.bindBrightnessKeys()
        }
    }

    // Nobody at the keyboard or the pointer: whatever changes the brightness
    // now is the system saving power, even with a video holding the screen on.
    IdleMonitor {
        id: idleMonitor
        timeout: 5
        respectInhibitors: false
    }

    Process { id: brightnessProcess; onExited: Qt.callLater(controller.flushBrightness) }

    Connections {
        target: UPower
        function onOnBatteryChanged() {
            const device = UPower.displayDevice
            controller.requested("power", device && device.ready ? device.percentage : 0, false)
            controller.checkLaptopBattery()
        }
    }

    Connections {
        target: UPower.displayDevice
        function onPercentageChanged() { controller.checkLaptopBattery() }
    }
}
