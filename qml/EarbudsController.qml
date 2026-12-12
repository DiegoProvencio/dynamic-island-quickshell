import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import QtQuick
import "logic.js" as Logic

// The earbuds beyond what BlueZ tells: the charge of each one and of their
// case, where they are and the noise mode, from scripts/earbuds.py. Only some
// brands speak its protocol; with any other both buds carry BlueZ's single
// level. The link is open only while the earbuds are on screen (`watched`).
Scope {
    id: controller

    required property string address
    required property string name
    // BlueZ's single level, -1 when unknown.
    required property int level
    required property bool watched
    required property bool warnings
    property bool linkAllowed: true

    // The lower bud crossed 20 % (or 10 %, `critical`).
    signal batteryLow(int level, bool critical)

    readonly property bool vendor: /^(realme|oppo|oneplus)\b/i.test(name)
    // Each piece reports for itself. Assumed from the name until the link
    // fails, so the panel opens at its final size.
    readonly property bool detailed: linkAllowed && vendor && !unanswered
    readonly property bool noiseSupported: detailed && /^realme\b/i.test(name)
    property bool unanswered: false
    // What it is, to draw it: "earbuds", "headphones" or "speaker".
    readonly property string kind: detailed ? "earbuds" : Logic.audioKind(
        Bluetooth.devices.values.find(device => device.address === address)?.icon ?? "", name)

    property var report: null
    // `report` comes from the link open now. Until its first one arrives the
    // last known is shown, and what changed meanwhile was not seen happening.
    property bool live: false
    readonly property var unknownPart: ({ level: -1, charging: false, place: "", at: 0 })
    readonly property var plainPart: ({ level: level, charging: false, place: "", at: 0 })
    readonly property var left: report?.left ?? plainPart
    readonly property var right: report?.right ?? plainPart
    readonly property var box: report?.["case"] ?? unknownPart
    // Only as told by the link open now: an old report says nothing of the lid.
    readonly property bool lidOpen: live && box.open
    readonly property int lowest: {
        const levels = [left.level, right.level].filter(value => value >= 0)
        // With the link closed the report ages and only BlueZ's level moves.
        if (!link.running && level >= 0)
            levels.push(level)
        return levels.length > 0 ? Math.min(...levels) : -1
    }

    // The noise mode just asked for, until the earbuds confirm theirs.
    property string noiseAsked: ""
    readonly property string noise: noiseAsked !== "" ? noiseAsked : report?.noise ?? ""
    function setNoise(mode) {
        if (!link.running || !noiseSupported || mode === noise)
            return
        noiseAsked = mode
        noiseTimeout.restart()
        link.write("noise " + mode + "\n")
    }
    Timer { id: noiseTimeout; interval: 2500; onTriggered: controller.noiseAsked = "" }

    onAddressChanged: {
        report = null
        unanswered = false
        noiseAsked = ""
        link.running = false
        warned = 100
        Qt.callLater(follow)
    }
    onWatchedChanged: follow()
    onDetailedChanged: follow()

    function follow() {
        if (watched && detailed && address !== "") {
            lingering.stop()
            link.running = true
        } else if (link.running) {
            lingering.restart()
        }
    }
    // Going from one view of the earbuds to another keeps the link.
    Timer {
        id: lingering
        interval: 2000
        onTriggered: link.running = false
    }

    Process {
        id: link
        command: [Quickshell.shellDir + "/scripts/earbuds.py", controller.address, controller.name]
        stdinEnabled: true
        onRunningChanged: controller.live = false
        stdout: SplitParser {
            onRead: line => {
                const report = Logic.parseEarbuds(line)
                if (!report)
                    return
                controller.report = report
                controller.live = true
                if (report.noise === controller.noiseAsked)
                    controller.noiseAsked = ""
            }
        }
        // Status 1: not earbuds it can talk to.
        onExited: exitCode => {
            if (exitCode === 1 && controller.report === null)
                controller.unanswered = true
        }
    }

    // ── Low battery ─────────────────────────────────────────────────────────
    property int warned: 100
    onLowestChanged: {
        if (lowest > 30)
            warned = 100
        const step = Logic.lowBatteryStep(lowest, warned)
        if (step === 0)
            return
        warned = step
        if (warnings)
            batteryLow(lowest, step === 10)
    }
}
