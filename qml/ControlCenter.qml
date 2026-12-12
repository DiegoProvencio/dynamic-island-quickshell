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
    readonly property string page: shell.controlPage
    // The page on screen, kept while it slides out.
    property string shownPage: page
    onPageChanged: if (page !== "") shownPage = page
    // 0: main page, 1: `shownPage`.
    property real depth: page !== "" ? 1 : 0
    Behavior on depth { NumberAnimation { duration: Tokens.time.out + Tokens.time.enter; easing.type: Easing.InOutSine } }
    // One leaves before the other can be read, both sliding the same way
    // and no further than the margin, where the card would cut them.
    readonly property real gone: Math.min(1, depth / 0.46)
    readonly property real come: Math.max(0, (depth - 0.46) / 0.54)

    // What a page does not scroll ends here: behind it the card would take the
    // wheel as the volume, over a list that is short or at its end.
    MouseArea {
        anchors.fill: parent
        enabled: center.page !== ""
        acceptedButtons: Qt.NoButton
        onWheel: {}
    }
    Loader {
        id: pageLoader
        width: parent.width
        height: parent.height
        x: Tokens.space.panel * (1 - center.come)
        opacity: center.come
        active: center.depth > 0
        // Not before it has arrived: the second click of a double one would
        // land on a row that was not there for the first.
        enabled: center.page !== "" && center.depth === 1
        sourceComponent: ({ wifi: wifiPage, bluetooth: bluetoothPage, audio: audioPage, power: powerPage })[center.shownPage] ?? null
    }
    Component { id: wifiPage; WifiPage { shell: center.shell } }
    Component { id: bluetoothPage; BluetoothPage { shell: center.shell } }
    Component { id: audioPage; AudioPage { shell: center.shell } }
    Component { id: powerPage; PowerPage { shell: center.shell } }

    Item {
        id: main
        width: parent.width
        // Its own, also while the panel takes the height of a page.
        height: center.shell.controlHeight
        x: -Tokens.space.panel * center.gone
        opacity: 1 - center.gone
        visible: opacity > 0
        enabled: center.page === ""

        // ── Time and date, battery ──────────────────────────────────────────
        Item {
            id: header
            x: Tokens.space.panel
            y: 18
            width: parent.width - 2 * x
            height: 52

            LinkPlate {
                shell: center.shell
                anchors.left: parent.left
                anchors.leftMargin: -8
                y: -3
                width: Math.max(clock.width, date.width) + 16
                height: parent.height + 6
                label: center.shell.tr("Open the calendar")
                onClicked: center.shell.openPanel("calendar")
            }
            Text {
                id: clock
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.top
                anchors.verticalCenterOffset: 17
                visible: !center.shell.clockFlying
                text: center.shell.formatClock(center.shell.now)
                color: center.shell.themeOnSurface
                font.family: center.shell.uiFont
                font.pixelSize: Tokens.text.display
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            Row {
                id: date
                anchors.bottom: parent.bottom
                spacing: 3
                NoteText { shell: center.shell; text: center.shell.formatDate(center.shell.now, center.shell.tr("dddd, d MMMM")) }
                IslandIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "chevronRight"
                    size: 12
                    color: center.shell.themeOnSurfaceVariant
                }
            }

            LinkPlate {
                shell: center.shell
                id: battery
                visible: center.system.hasBattery
                anchors.right: parent.right
                anchors.rightMargin: -8
                y: -3
                width: Math.max(charge.width, detail.width) + 16
                height: parent.height + 6
                label: center.shell.tr("Battery and power")
                onClicked: center.shell.controlPage = "power"

                BatteryLabel {
                    id: charge
                    shell: center.shell
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    y: 12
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
                    id: detail
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 3
                    spacing: 3
                    NoteText { shell: center.shell; text: center.system.batteryDetail }
                    IslandIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevronRight"
                        size: 12
                        color: center.shell.themeOnSurfaceVariant
                    }
                }
            }
            IslandButton {
                visible: center.shell.mediaAvailable
                anchors.right: battery.visible ? battery.left : parent.right
                anchors.rightMargin: 4
                // In line with the charge beside it.
                y: battery.y + charge.y + (charge.height - height) / 2
                width: 36; height: 36
                icon: "music"
                iconSize: 19
                label: center.shell.tr("Open the player")
                foreground: center.shell.themeOnSurface
                onClicked: center.shell.openPanel("player")
            }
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
                    title: "Wi-Fi"
                    active: center.system.wifiEnabled && !center.system.wifiBlocked
                    subtitle: center.system.wifiBlocked ? center.shell.tr("Blocked") : !active ? center.shell.tr("Off") : center.system.wifiName || center.shell.tr("No network")
                    onToggled: center.system.setWifiEnabled(!active)
                    onOpened: center.shell.controlPage = "wifi"
                }
                ControlTile {
                    shell: center.shell
                    width: (parent.width - 10) / 2
                    icon: "bluetooth"
                    title: "Bluetooth"
                    active: center.system.bluetoothEnabled
                    subtitle: center.system.adapter === null ? center.shell.tr("Unavailable") : !active ? center.shell.tr("Off") : center.system.bluetoothName || center.shell.tr("Not connected")
                    onToggled: center.system.setBluetoothEnabled(!active)
                    onOpened: center.shell.controlPage = "bluetooth"
                }
            }

            // ── Quick toggles ───────────────────────────────────────────────
            Row {
                id: toggles
                transform: Rise { shell: center.shell; step: 2 }
                width: parent.width
                readonly property real cell: width / 5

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
                    active: center.system.powerSaver || center.system.performance
                    accent: center.shell.toneFor(center.system.powerSaver ? Tokens.tone.green : Tokens.tone.blue)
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
                        icon: center.system.sinkIcon(center.system.sink)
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
            x: Tokens.space.panel
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
            width: parent.width - 2 * x
            height: 34
            transform: Rise { shell: center.shell; step: 5 }

            Item {
                anchors.fill: parent
                visible: !center.shell.timerActive

                IslandIcon {
                    id: timerIcon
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
                    text: center.shell.tr("Timer")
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
                            width: modelData === 5 ? 54 : 46
                            text: modelData === 5 ? "5 min" : modelData
                            label: center.shell.tr("%1 minute timer", modelData)
                            onClicked: center.shell.startTimer(preset.modelData * 60)
                        }
                    }
                }
            }

            TimerReadout {
                shell: center.shell
                anchors.verticalCenter: parent.verticalCenter
                visible: center.shell.timerActive
                size: 27
            }
            Row {
                visible: center.shell.timerActive
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Chip {
                    shell: center.shell
                    anchors.verticalCenter: parent.verticalCenter
                    text: "+5 min"
                    label: center.shell.tr("Add five minutes")
                    onClicked: center.shell.extendTimer(300)
                }
                IslandButton {
                    icon: center.shell.timerPaused ? "play" : "pause"
                    iconSize: 18
                    label: center.shell.timerPaused ? center.shell.tr("Resume the timer") : center.shell.tr("Pause the timer")
                    foreground: center.shell.themeOnSurface
                    onClicked: center.shell.toggleTimer()
                }
                IslandButton {
                    icon: "close"
                    iconSize: 17
                    label: center.shell.tr("Cancel the timer")
                    foreground: center.shell.themeOnSurface
                    onClicked: center.shell.cancelTimer()
                }
            }
        }
    }
}
