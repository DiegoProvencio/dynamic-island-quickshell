pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// Control centre: the time and the battery, connectivity, quick toggles,
// volume, brightness and timer on the main page; the details of Wi-Fi,
// Bluetooth, sound output and power on pages that slide in over it.
// `shell` is the EarbudIsland scope; `shell.system` what is shown and switched.
Item {
    id: center

    required property var shell
    readonly property var system: shell.system

    // ── Pages ───────────────────────────────────────────────────────────────
    PageSlide { id: pages; page: center.shell.controlPage }

    Loader {
        width: parent.width
        height: parent.height
        x: pages.pageX
        opacity: pages.come
        active: pages.depth > 0
        enabled: pages.arrived
        sourceComponent: ({ wifi: wifiPage, bluetooth: bluetoothPage, audio: audioPage, power: powerPage, privacy: privacyPage })[pages.shown] ?? null
    }
    Component { id: wifiPage; WifiPage { shell: center.shell } }
    Component { id: bluetoothPage; BluetoothPage { shell: center.shell } }
    Component { id: audioPage; AudioPage { shell: center.shell } }
    Component { id: powerPage; PowerPage { shell: center.shell } }
    Component { id: privacyPage; PrivacyPage { shell: center.shell } }

    Item {
        id: main
        width: parent.width
        // Its own, also while the panel takes the height of a page.
        height: center.shell.controlHeight
        x: pages.mainX
        opacity: 1 - pages.gone
        visible: opacity > 0
        enabled: pages.page === ""

        // ── Time and date, battery ──────────────────────────────────────────
        Item {
            id: header
            x: Tokens.space.panel
            y: Tokens.space.panel
            width: parent.width - 2 * x
            height: Tokens.header.height

            readonly property real column: (width - 10) / 2
            // Room for a note with its arrow. One that is too long is said in
            // fewer words: it must not reach what is next to it.
            readonly property real dateRoom: column - 2 * Tokens.header.inset - 15
            readonly property real chargeRoom: cover.visible
                ? column - Tokens.header.inset - 15 - cover.offset - cover.width - Tokens.header.inset - 4 : dateRoom
            readonly property string longDate: center.shell.formatDate(center.shell.now, center.shell.tr("dddd, d MMMM"))
            TextMetrics { id: dateSize; font: dateText.font; text: header.longDate }
            TextMetrics { id: chargeSize; font: dateText.font; text: center.system.batteryDetail }

            LinkPlate {
                shell: center.shell
                width: header.column
                height: parent.height
                radius: Tokens.radius.tile
                label: center.shell.tr("Open the calendar")
                onClicked: center.shell.openPanel("calendar")

                RollingText {
                    x: Tokens.header.inset
                    anchors.verticalCenter: parent.top
                    anchors.verticalCenterOffset: Tokens.header.title
                    visible: !center.shell.clockFlying
                    text: center.shell.formatClock(center.shell.now)
                    color: center.shell.themeOnSurface
                    font.family: center.shell.uiFont
                    font.pixelSize: Tokens.text.display
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Row {
                    x: Tokens.header.inset
                    anchors.verticalCenter: parent.top
                    anchors.verticalCenterOffset: Tokens.header.note
                    spacing: 3
                    NoteText {
                        id: dateText
                        shell: center.shell
                        text: dateSize.advanceWidth <= header.dateRoom ? header.longDate
                            : center.shell.formatDate(center.shell.now, center.shell.tr("ddd, d MMMM"))
                    }
                    IslandIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevronRight"
                        size: 12
                        color: center.shell.themeOnSurfaceVariant
                    }
                }
            }

            LinkPlate {
                shell: center.shell
                visible: center.system.hasBattery
                anchors.right: parent.right
                // No wider than what it says.
                width: Math.min(header.column, 2 * Tokens.header.inset
                    + Math.max(chargeNote.width, charge.width + (center.system.charging ? 17 : 0)))
                height: parent.height
                radius: Tokens.radius.tile
                label: center.shell.tr("Battery and power")
                onClicked: center.shell.controlPage = "power"

                BatteryLabel {
                    id: charge
                    shell: center.shell
                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.header.inset
                    anchors.verticalCenter: parent.top
                    anchors.verticalCenterOffset: Tokens.header.title
                    level: center.system.batteryLevel
                }
                IslandIcon {
                    visible: center.system.charging
                    anchors.right: charge.left
                    anchors.rightMargin: 3
                    anchors.verticalCenter: charge.verticalCenter
                    name: "bolt"
                    size: 14
                    color: center.shell.toneFor(Tokens.tone.green)
                }
                Row {
                    id: chargeNote
                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.header.inset
                    anchors.verticalCenter: parent.top
                    anchors.verticalCenterOffset: Tokens.header.note
                    spacing: 3
                    NoteText {
                        shell: center.shell
                        text: chargeSize.advanceWidth <= header.chargeRoom || center.system.batteryTime === ""
                            ? center.system.batteryDetail : center.system.batteryTime
                    }
                    IslandIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevronRight"
                        size: 12
                        color: center.shell.themeOnSurfaceVariant
                    }
                }
            }
        }

        // What sounds, beside the charge and in line with the round button of
        // the tile below. It opens the player.
        CoverButton {
            id: cover
            readonly property real offset: Tokens.header.cover.x
            shell: center.shell
            visible: center.shell.mediaAvailable
            x: center.system.hasBattery ? header.x + header.width - header.column + offset : header.x + header.width - width
            y: header.y + (header.height - height) / 2
        }

        Column {
            x: Tokens.space.panel
            anchors.top: header.bottom
            anchors.topMargin: Tokens.space.row
            width: parent.width - 2 * x
            spacing: Tokens.space.row

            // ── Connectivity ────────────────────────────────────────────────
            Row {
                transform: Rise { shell: center.shell; step: 1 }
                width: parent.width
                spacing: 10

                ControlTile {
                    shell: center.shell
                    width: (parent.width - 10) / 2
                    icon: "wifi"
                    readonly property string found: center.system.wifiState
                    readonly property bool byCable: found === "missing" && center.system.wired
                    title: byCable ? center.shell.tr("Network") : "Wi-Fi"
                    active: found === "on"
                    subtitle: byCable ? center.shell.tr("Wired")
                        : found === "missing" ? center.shell.tr("No adapter")
                        : found === "unmanaged" ? center.shell.tr("Unavailable")
                        : found === "blocked" ? center.shell.tr("Blocked")
                        : !active ? center.shell.tr("Off") : center.system.wifiName || center.shell.tr("No network")
                    // With nothing to turn on, its page says why.
                    onToggled: {
                        if (center.system.wifiSwitchable)
                            center.system.setWifiEnabled(!active)
                        else
                            opened()
                    }
                    onOpened: center.shell.controlPage = "wifi"
                }
                ControlTile {
                    shell: center.shell
                    width: (parent.width - 10) / 2
                    icon: "bluetooth"
                    title: "Bluetooth"
                    active: center.system.bluetoothEnabled
                    subtitle: center.system.adapter === null ? center.shell.tr("Unavailable") : !active ? center.shell.tr("Off") : center.system.bluetoothName || center.shell.tr("Not connected")
                    onToggled: {
                        if (center.system.adapter !== null)
                            center.system.setBluetoothEnabled(!active)
                        else
                            opened()
                    }
                    onOpened: center.shell.controlPage = "bluetooth"
                }
            }

            // ── Quick toggles ───────────────────────────────────────────────
            Row {
                id: toggles
                transform: Rise { shell: center.shell; step: 2 }
                width: parent.width
                // Those that this system cannot do leave their room to the rest.
                readonly property real cell: width / Math.max(1, children.filter(toggle => toggle.available).length)

                RoundToggle {
                    shell: center.shell
                    width: toggles.cell
                    icon: "moon"
                    caption: center.shell.tr("Do not disturb")
                    active: center.system.dndState === "on"
                    available: center.system.dndState !== "na"
                    accent: center.shell.toneFor(Tokens.tone.indigo)
                    onClicked: center.system.setToggle("dnd", !active)
                }
                RoundToggle {
                    shell: center.shell
                    width: toggles.cell
                    icon: "sunset"
                    caption: center.shell.tr("Night light")
                    active: center.system.nightState === "on"
                    available: center.system.nightState !== "na"
                    accent: center.shell.toneFor(Tokens.tone.orange)
                    onClicked: center.system.setToggle("night", !active)
                }
                RoundToggle {
                    shell: center.shell
                    width: toggles.cell
                    icon: "coffee"
                    caption: center.shell.tr("Caffeine")
                    active: center.system.caffeine
                    accent: center.shell.toneFor(Tokens.tone.brown)
                    onClicked: center.system.caffeine = !center.system.caffeine
                }
                RoundToggle {
                    shell: center.shell
                    width: toggles.cell
                    // In use, it says who is listening; a click mutes it.
                    icon: center.system.micMuted ? "micOff" : "mic"
                    caption: center.system.micMuted ? center.shell.tr("Muted")
                        : center.system.micHeard ? center.system.micApps.join(", ") : center.shell.tr("Microphone")
                    active: center.system.micMuted || center.system.micHeard
                    available: center.system.source !== null
                    accent: center.shell.toneFor(center.system.micMuted ? Tokens.tone.red : Tokens.tone.orange)
                    onClicked: center.system.toggleMic()
                }
                RoundToggle {
                    shell: center.shell
                    width: toggles.cell
                    icon: center.system.powerSaver ? "leaf" : center.system.performance ? "bolt" : "gauge"
                    caption: center.system.powerSaver ? center.shell.tr("Power saver") : center.system.performance ? center.shell.tr("Performance") : center.shell.tr("Balanced")
                    active: true
                    available: center.system.hasPowerModes
                    scene: center.system.powerMode
                    onClicked: center.system.cyclePowerProfile()
                }
            }

            // ── Levels ──────────────────────────────────────────────────────
            Item {
                transform: Rise { shell: center.shell; step: 3 }
                width: parent.width
                height: 40

                LevelSlider {
                    shell: center.shell
                    anchors.left: parent.left
                    anchors.right: output.left
                    anchors.rightMargin: 8
                    label: center.shell.tr("Volume")
                    value: center.system.volume
                    dimmed: center.system.volumeMuted
                    icon: dimmed || position <= 0.001 ? "volumeMute" : position < 0.5 ? "volumeLow" : "volumeHigh"
                    onMoved: (target) => center.system.setVolume(target)
                    onIconClicked: center.system.toggleMute()
                }
                Rectangle {
                    id: output
                    anchors.right: parent.right
                    width: 40; height: 40; radius: 20
                    antialiasing: true
                    color: Qt.rgba(center.shell.themeOnSurface.r, center.shell.themeOnSurface.g, center.shell.themeOnSurface.b, 0.09)
                    IslandButton {
                        anchors.fill: parent
                        icon: center.shell.sinkIcon(center.system.sink)
                        iconSize: 19
                        label: center.shell.tr("Choose the sound output")
                        foreground: center.shell.themeOnSurface
                        onClicked: center.shell.controlPage = "audio"
                    }
                }
            }
            LevelSlider {
                transform: Rise { shell: center.shell; step: 4 }
                shell: center.shell
                width: parent.width
                visible: center.shell.backlightDevice !== ""
                label: center.shell.tr("Brightness")
                icon: "brightness"
                value: Math.max(0, center.shell.lastBrightness)
                onMoved: (target) => center.shell.setBrightness(target)
            }
        }

        // ── Timer ───────────────────────────────────────────────────────────
        Item {
            id: timerSlot
            x: Tokens.space.panel
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 15
            width: parent.width - 2 * x
            height: 40
            transform: Rise { shell: center.shell; step: 5 }
            // 0 the minutes to start one, 1 the one that is running.
            property real running: center.shell.timerActive ? 1 : 0
            Behavior on running { NumberAnimation { duration: Tokens.time.appear; easing.type: Easing.OutCubic } }

            Item {
                anchors.fill: parent
                opacity: Math.max(0, 1 - 2 * parent.running)
                visible: opacity > 0
                enabled: !center.shell.timerActive

                IslandIcon {
                    id: timerIcon
                    // Under the icons of the sliders.
                    x: 20 - size / 2
                    anchors.verticalCenter: parent.verticalCenter
                    name: "timer"
                    size: 19
                    color: center.shell.themeOnSurfaceVariant
                }
                NoteText {
                    shell: center.shell
                    anchors.left: timerIcon.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    // The unit goes here, once: the buttons are all alike.
                    text: center.shell.tr("Timer · min")
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: [5, 10, 25, 50]
                        delegate: Chip {
                            id: preset
                            required property int modelData
                            shell: center.shell
                            width: 46
                            text: modelData
                            label: center.shell.tr("%1 minute timer", modelData)
                            onClicked: center.shell.startTimer(preset.modelData * 60)
                        }
                    }
                }
            }

            TimerRow {
                shell: center.shell
                anchors.fill: parent
                opacity: Math.max(0, 2 * parent.running - 1)
                scale: 0.94 + 0.06 * parent.running
                transformOrigin: Item.Left
                visible: opacity > 0
                enabled: center.shell.timerActive
            }
        }
    }
}
