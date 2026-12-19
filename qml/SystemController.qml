pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import "logic.js" as Logic

// What the control centre shows and switches: Wi-Fi, Bluetooth, audio
// devices, battery, power profile and the quick toggles. It lives outside the
// panel so the panel opens with the real state instead of catching up.
Scope {
    id: controller

    // Translates a text of the interface (see i18n.js).
    property var tr: text => text

    required property var config
    // The battery's page is on screen.
    property bool powerPageOpen: false

    // ── Optional programs ───────────────────────────────────────────────────
    // What is not installed is not offered, nor tried again and again.
    property var absent: []
    function has(program) { return !absent.includes(program) }
    Process {
        running: true
        command: ["sh", "-c", "for name in \"$@\"; do command -v \"$name\" >/dev/null 2>&1 || echo \"$name\"; done",
            "sh", "cava", "brightnessctl", "busctl", "systemd-inhibit"]
        stdout: StdioCollector {
            onStreamFinished: controller.absent = text.trim().split("\n").filter(name => name !== "")
        }
    }

    // The names on the system bus, and those that start when they are called.
    property string busNames: ""
    Process {
        running: true
        command: ["sh", "-c", "for list in ListNames ListActivatableNames; do"
            + " busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus \"$list\""
            + " || dbus-send --system --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \"org.freedesktop.DBus.$list\""
            + "; done 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: controller.busNames = text }
    }

    // ── Wi-Fi ───────────────────────────────────────────────────────────────
    readonly property WifiDevice wifiDevice: Networking.devices.values.find(device =>
        device.type === DeviceType.Wifi) ?? null
    readonly property bool wifiBlocked: !Networking.wifiHardwareEnabled
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property string wifiState: Logic.wifiState(Logic.onBus(busNames, ["org.freedesktop.NetworkManager"]),
        wifiDevice !== null, wifiBlocked, wifiEnabled)
    // There is something to turn on and off.
    readonly property bool wifiSwitchable: wifiState === "on" || wifiState === "off"
    // Connected by cable.
    readonly property bool wired: Networking.devices.values.some(device =>
        device.type !== DeviceType.Wifi && device.connected)
    readonly property string wifiName: {
        if (!wifiDevice)
            return ""
        const network = wifiDevice.networks.values.find(candidate => candidate.connected)
        return network ? network.name : ""
    }
    function setWifiEnabled(on) { Networking.wifiEnabled = on }
    // Scan only while the list is open.
    property bool wifiScanning: false
    Binding {
        target: controller.wifiDevice
        property: "scannerEnabled"
        value: controller.wifiScanning
        when: controller.wifiDevice !== null
    }
    // 0 weak, 1 fair, 2 good: coarse, so the order does not change with every
    // reading.
    function wifiLevel(network) {
        return network.signalStrength > 0.6 ? 2 : network.signalStrength > 0.3 ? 1 : 0
    }
    readonly property var wifiNetworks: !wifiDevice ? [] : Logic.sortNetworks(wifiDevice.networks.values.map(network => ({
        name: network.name, connected: network.connected, known: network.known,
        signal: wifiLevel(network), source: network
    }))).map(entry => entry.source)

    // ── Bluetooth ───────────────────────────────────────────────────────────
    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool bluetoothEnabled: adapter !== null && adapter.enabled
    // Paired devices, the connected ones first.
    readonly property var bluetoothDevices: Bluetooth.devices.values
        .filter(device => device.paired || device.connected)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    readonly property string bluetoothName: {
        const connected = bluetoothDevices.filter(device => device.connected)
        return connected.length > 1 ? tr("%1 devices", connected.length) : connected.length === 1 ? connected[0].name : ""
    }
    function setBluetoothEnabled(on) {
        if (adapter)
            adapter.enabled = on
    }
    function bluetoothDevice(address) {
        return Bluetooth.devices.values.find(device => device.address === address) ?? null
    }

    // ── Audio ───────────────────────────────────────────────────────────────
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    // Real outputs, plus the one in use whatever it is: earbuds, speakers and
    // then screens, whose ports are listed even with nothing plugged in.
    readonly property var sinks: Pipewire.nodes.values
        .filter(node => node.isSink && !node.isStream && node.audio !== null
            && (node === sink || /^(alsa|bluez)_output/.test(node.name)))
        .sort((a, b) => outputRank(a) - outputRank(b) || sinkName(a).localeCompare(sinkName(b)))
    function outputRank(node) {
        return ["headphones", "speaker", "screen"].indexOf(sinkIcon(node))
    }
    readonly property bool micMuted: source !== null && source.audio !== null && source.audio.muted
    function toggleMic() {
        if (source && source.audio)
            source.audio.muted = !source.audio.muted
    }
    function chooseSink(node) { Pipewire.preferredDefaultAudioSink = node }
    function sinkName(node) { return node ? Logic.outputName(node.name, node.description || node.nickname, tr) : "" }
    function sinkIcon(node) {
        const name = node ? node.name : ""
        return name.startsWith("bluez") ? "headphones" : /hdmi|displayport/i.test(name) ? "screen" : "speaker"
    }

    readonly property PwNodeAudio sinkAudio: sink ? sink.audio : null
    // The one on its way, if any: what is shown does not wait for it.
    readonly property real volume: wantedVolume >= 0 ? wantedVolume : sinkAudio ? sinkAudio.volume : 0
    readonly property bool volumeMuted: sinkAudio !== null && sinkAudio.muted
    readonly property string volumeIcon: volumeMuted || volume <= 0.001 ? "volumeMute" : volume < 0.5 ? "volumeLow" : "volumeHigh"
    function toggleMute() {
        if (sinkAudio)
            sinkAudio.muted = !sinkAudio.muted
    }
    function setVolume(level) {
        // Above 100 % (set elsewhere), a full slider keeps the level.
        askVolume(level >= 1 && volume > 1 ? volume : Math.max(0, Math.min(1, level)))
    }
    function changeVolume(delta) {
        // Up steps stop at 100 % but never lower a level that is already above it.
        askVolume(delta > 0 ? Math.max(volume, Math.min(1, volume + delta)) : Math.max(0, volume + delta))
    }
    // Headphones keep the volume themselves and obey one order at a time: as
    // many as a drag makes would queue up, and go on after it. Only the last
    // one is sent, at the pace they can take.
    property real wantedVolume: -1
    onSinkAudioChanged: wantedVolume = -1
    function askVolume(level) {
        if (!sinkAudio)
            return
        if (sinkAudio.muted)
            sinkAudio.muted = false
        wantedVolume = level
        if (!volumePace.running)
            sendVolume()
    }
    function sendVolume() {
        if (wantedVolume < 0 || !sinkAudio)
            return
        sinkAudio.volume = wantedVolume
        wantedVolume = -1
        volumePace.restart()
    }
    Timer {
        id: volumePace
        interval: controller.sink?.name.startsWith("bluez") ? 80 : 16
        onTriggered: controller.sendVolume()
    }
    PwObjectTracker { objects: [controller.source, ...controller.sinks] }

    // ── Privacy ─────────────────────────────────────────────────────────────
    // The streams that record from a microphone. The monitor of an output,
    // all that cava reads, is not one. `audio` is asked of the stream, which
    // sets a camera apart: a virtual microphone (a noise filter) has none.
    readonly property var micStreams: !config.privacy ? [] : Pipewire.linkGroups.values
        .filter(group => group.source && group.target && group.target.isStream
            && group.target.audio !== null && !group.source.isSink && !group.source.isStream)
        .map(group => group.target)
    // The names come once the streams are tracked.
    readonly property var micApps: Logic.appNames(micStreams.map(stream =>
        stream.properties["application.name"] || stream.description || stream.name), tr)
    // Muted, they hear nothing.
    readonly property bool micHeard: micApps.length > 0 && !micMuted
    PwObjectTracker { objects: controller.micStreams }

    // Programs capturing the screen, as Hyprland tells when one starts or stops.
    property int screenCaptures: 0
    // The overview takes its pictures of the windows, which Hyprland may tell
    // of a moment later: they are not somebody looking (see Logic.sortCaptures).
    property bool previewing: false
    property int ownCaptures: 0
    onPreviewingChanged: if (!previewing) previewTail.restart()
    Timer { id: previewTail; interval: 1500 }
    // The monitor or window last captured, as Hyprland calls it.
    property string screenCaptureName: ""
    readonly property bool screenShared: config.privacy && screenCaptures > 0
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const previews = controller.previewing || previewTail.running
            if (event.name === "screencast") {
                const count = Logic.sortCaptures({ others: controller.screenCaptures, own: controller.ownCaptures }, event.data, previews)
                controller.ownCaptures = count.own
                controller.screenCaptures = count.others
            // The same event again, with a name: "1,0,eDP-1".
            } else if (event.name === "screencastv2" && event.data.startsWith("1,") && !(previews && event.data.startsWith("1,1,"))) {
                controller.screenCaptureName = event.data.split(",").slice(2).join(",").trim()
            }
        }
    }

    // ── Battery and power profile ───────────────────────────────────────────
    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool hasBattery: battery !== null && battery.ready && battery.isLaptopBattery
    readonly property real batteryLevel: hasBattery ? battery.percentage * 100 : -1
    // Plugged in; and taking charge, what a limit or a full battery stop.
    readonly property bool charging: hasBattery && !UPower.onBattery
    readonly property bool filling: charging && battery.state === UPowerDeviceState.Charging
    // "Fully charged", "3 h 10 min left", "Full in 40 min", or just the state.
    readonly property string batteryDetail: {
        if (!hasBattery)
            return ""
        if (battery.state === UPowerDeviceState.FullyCharged)
            return tr("Fully charged")
        if (batteryTime === "")
            return charging ? tr("Plugged in") : tr("On battery")
        return charging ? tr("Full in %1", batteryTime) : tr("%1 left", batteryTime)
    }
    // Until it is full or empty; "" when unknown.
    readonly property string batteryTime: !hasBattery || battery.state === UPowerDeviceState.FullyCharged ? ""
        : Logic.formatDuration(charging ? battery.timeToFull : battery.timeToEmpty)

    // What it takes or gives, and how much of its first capacity is left: the
    // whole of them (displayDevice) does not know the latter.
    readonly property UPowerDevice cell: hasBattery
        ? UPower.devices.values.find(device => device.isLaptopBattery && device.healthSupported) ?? null : null
    readonly property string batteryNote: !hasBattery ? ""
        : [Math.abs(battery.changeRate) >= 0.5 ? tr("%1 W", Math.round(Math.abs(battery.changeRate))) : "",
            cell ? tr("Health %1%", Math.round(cell.healthPercentage)) : ""].filter(part => part !== "").join(" · ")

    // Without power-profiles-daemon, or tuned in its place, there are no modes.
    readonly property bool hasPowerModes: Logic.onBus(busNames, ["net.hadess.PowerProfiles", "org.freedesktop.UPower.PowerProfiles"])
    readonly property int powerProfile: PowerProfiles.profile
    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile
    readonly property bool powerSaver: powerProfile === PowerProfile.PowerSaver
    readonly property bool performance: powerProfile === PowerProfile.Performance
    readonly property string powerMode: powerSaver ? "saver" : performance ? "performance" : "balanced"
    function setPowerProfile(profile) {
        if (hasPowerModes)
            PowerProfiles.profile = profile
    }
    function cyclePowerProfile() {
        const order = PowerProfiles.hasPerformanceProfile
            ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
            : [PowerProfile.PowerSaver, PowerProfile.Balanced]
        setPowerProfile(order[(order.indexOf(PowerProfiles.profile) + 1) % order.length])
    }

    // ── Charge limit ────────────────────────────────────────────────────────
    // What UPower can do with this battery, read when the power page opens:
    // { supported, enabled, end }. UPower lets whoever sits here change it.
    property string batteryPath: ""
    property var chargeLimit: Logic.parseChargeLimit("")
    readonly property bool chargeLimitBusy: limitWriter.running || limitReader.running
    onPowerPageOpenChanged: {
        if (!powerPageOpen || !hasBattery || !has("busctl"))
            return
        if (batteryPath === "")
            batteryFinder.running = true
        else
            limitReader.running = true
    }
    function setChargeLimit(on) {
        if (chargeLimitBusy || !chargeLimit.supported)
            return
        limitWriter.command = ["busctl", "call", "org.freedesktop.UPower", batteryPath,
            "org.freedesktop.UPower.Device", "EnableChargeThreshold", "b", on ? "true" : "false"]
        limitWriter.running = true
    }
    Process {
        id: batteryFinder
        command: ["busctl", "call", "org.freedesktop.UPower", "/org/freedesktop/UPower", "org.freedesktop.UPower", "EnumerateDevices"]
        stdout: StdioCollector { id: batteryFound }
        onExited: {
            controller.batteryPath = Logic.upowerBattery(batteryFound.text)
            if (controller.batteryPath !== "")
                limitReader.running = true
        }
    }
    Process {
        id: limitReader
        command: ["busctl", "get-property", "org.freedesktop.UPower", controller.batteryPath, "org.freedesktop.UPower.Device",
            "ChargeThresholdSupported", "ChargeThresholdEnabled", "ChargeEndThreshold"]
        stdout: StdioCollector { id: limitRead }
        onExited: controller.chargeLimit = Logic.parseChargeLimit(limitRead.text)
    }
    // Whatever came of it, what counts is what UPower says next.
    Process { id: limitWriter; onExited: limitReader.running = true }

    // ── Do not disturb and night light (quick-toggles.sh) ───────────────────
    // "on", "off" or "na" (the program is not there).
    property string dndState: "na"
    property string nightState: "na"
    property var pendingToggles: []
    // True between a queued toggle's assignment and its deferred start.
    property bool toggleStarting: false

    function refreshToggles() {
        if (toggleProcess.running || toggleStarting)
            return
        toggleProcess.command = [Quickshell.shellDir + "/scripts/quick-toggles.sh", "status"]
        toggleProcess.running = true
    }

    function setToggle(name, enabled) {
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

    Component.onCompleted: refreshToggles()

    Process {
        id: toggleProcess
        stdout: StdioCollector { id: toggleOutput }
        onExited: {
            if (controller.pendingToggles.length > 0) {
                command = controller.pendingToggles[0]
                controller.pendingToggles = controller.pendingToggles.slice(1)
                controller.toggleStarting = true
                Qt.callLater(() => {
                    controller.toggleStarting = false
                    toggleProcess.running = true
                })
                return
            }
            const dnd = toggleOutput.text.match(/^dnd=(\w+)$/m)
            const night = toggleOutput.text.match(/^night=(\w+)$/m)
            controller.dndState = dnd ? dnd[1] : "na"
            controller.nightState = night ? night[1] : "na"
        }
    }

    // ── Caffeine ────────────────────────────────────────────────────────────
    // hypridle and logind honour systemd idle inhibitors. `cat` ends when this
    // pipe closes, so no lock or process outlives the shell.
    property bool caffeine: false
    Process {
        running: controller.caffeine
        stdinEnabled: true
        // If the inhibitor dies on its own, or is not installed, the toggle
        // must not stay lit.
        onRunningChanged: if (!running && controller.caffeine) controller.caffeine = false
        command: ["systemd-inhibit", "--what=idle", "--who=island-shell", "--why=" + controller.tr("Caffeine"), "cat"]
    }
}
