pragma ComponentBehavior: Bound

import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick

// Control centre: connectivity, quick toggles, volume, brightness and timer.
// `shell` is the EarbudIsland scope, which owns the theme and shared state.
Item {
    id: center

    required property var shell

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var laptopBattery: UPower.displayDevice
    readonly property bool hasLaptopBattery: laptopBattery !== null && laptopBattery.ready && laptopBattery.isLaptopBattery

    readonly property string wifiName: {
        for (const device of Networking.devices.values) {
            if (device.type !== DeviceType.Wifi)
                continue
            for (const network of device.networks.values)
                if (network.connected)
                    return network.name
        }
        return ""
    }
    readonly property string bluetoothName: {
        for (const device of Bluetooth.devices.values)
            if (device.connected)
                return device.name
        return ""
    }

    function cyclePowerProfile() {
        const order = PowerProfiles.hasPerformanceProfile
            ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
            : [PowerProfile.PowerSaver, PowerProfile.Balanced]
        PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length]
    }

    PwObjectTracker { objects: [center.source] }

    component Toggle: RoundToggle {
        foreground: center.shell.themeOnSurface
        secondary: center.shell.themeOnSurfaceVariant
        accentContrast: center.shell.tideTheme ? "white" : center.shell.themeSurfaceLow
        fontFamily: center.shell.uiFont
    }
    component Tile: ControlTile {
        foreground: center.shell.themeOnSurface
        secondary: center.shell.themeOnSurfaceVariant
        accent: center.shell.toneFor("#0a84ff")
        accentContrast: center.shell.tideTheme ? "white" : center.shell.themeSurfaceLow
        fontFamily: center.shell.uiFont
    }
    component Slider: LevelSlider {
        width: parent.width
        foreground: center.shell.themeOnSurface
        fillColor: center.shell.tideTheme ? "white" : center.shell.themePrimary
        iconColor: center.shell.tideTheme ? "#2c2c2e" : center.shell.themeSurfaceLow
        fontFamily: center.shell.uiFont
    }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        // ── Header ─────────────────────────────────────────────────────────
        Item {
            width: parent.width
            height: 42

            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    textFormat: Text.PlainText
                    text: center.shell.formatClock(center.shell.now, false)
                    color: center.shell.themeOnSurface
                    font.family: center.shell.uiFont
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Text {
                    textFormat: Text.PlainText
                    text: center.shell.formatDate(center.shell.now, "dddd, d 'de' MMMM")
                    color: center.shell.themeOnSurfaceVariant
                    font.family: center.shell.uiFont
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                BatteryGlyph {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: center.hasLaptopBattery
                    level: center.hasLaptopBattery ? center.laptopBattery.percentage * 100 : -1
                    fillColor: center.shell.batteryColorFor(level)
                    outlineColor: center.shell.themeOnSurface
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 6
                    leftPadding: 2
                    visible: center.hasLaptopBattery
                    text: center.hasLaptopBattery ? Math.round(center.laptopBattery.percentage * 100) + "%" : ""
                    color: center.shell.themeOnSurface
                    font.family: center.shell.uiFont
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                IslandButton {
                    visible: center.shell.mediaAvailable
                    icon: "music"
                    label: "Abrir reproductor"
                    foreground: center.shell.themeOnSurface
                    onClicked: center.shell.openPanel("")
                }
                IslandButton {
                    icon: "calendar"
                    label: "Abrir calendario"
                    foreground: center.shell.themeOnSurface
                    onClicked: center.shell.openPanel("calendar")
                }
            }
        }

        // ── Connectivity ───────────────────────────────────────────────────
        Row {
            width: parent.width
            spacing: 10

            Tile {
                width: (parent.width - 10) / 2
                icon: "wifi"
                title: "Wi-Fi"
                active: Networking.wifiEnabled
                subtitle: !Networking.wifiHardwareEnabled ? "Bloqueado" : !active ? "Desactivado" : center.wifiName || "Sin conexión"
                onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
            }
            Tile {
                width: (parent.width - 10) / 2
                icon: "bluetooth"
                title: "Bluetooth"
                active: center.adapter !== null && center.adapter.enabled
                subtitle: center.adapter === null ? "No disponible" : !active ? "Desactivado" : center.bluetoothName || "Sin dispositivos"
                onClicked: if (center.adapter) center.adapter.enabled = !center.adapter.enabled
            }
        }

        // ── Quick toggles ──────────────────────────────────────────────────
        Row {
            id: toggles
            width: parent.width
            readonly property real cell: width / 5

            Toggle {
                width: toggles.cell
                icon: "moon"
                caption: "No molestar"
                active: center.shell.dndState === "on"
                opacity: center.shell.dndState === "na" ? 0.4 : 1
                accent: center.shell.toneFor("#5e5ce6")
                onClicked: center.shell.setQuickToggle("dnd", !active)
            }
            Toggle {
                width: toggles.cell
                icon: "sunset"
                caption: "Luz nocturna"
                active: center.shell.nightState === "on"
                opacity: center.shell.nightState === "na" ? 0.4 : 1
                accent: center.shell.toneFor("#ff9f0a")
                onClicked: center.shell.setQuickToggle("night", !active)
            }
            Toggle {
                width: toggles.cell
                icon: "coffee"
                caption: "Cafeína"
                active: center.shell.caffeine
                accent: center.shell.toneFor("#bf8f5f")
                onClicked: center.shell.caffeine = !center.shell.caffeine
            }
            Toggle {
                width: toggles.cell
                readonly property bool muted: center.source !== null && center.source.audio !== null && center.source.audio.muted
                icon: muted ? "micOff" : "mic"
                caption: muted ? "Silenciado" : "Micrófono"
                active: muted
                accent: center.shell.toneFor("#ff453a")
                onClicked: if (center.source && center.source.audio) center.source.audio.muted = !muted
            }
            Toggle {
                width: toggles.cell
                readonly property bool saver: PowerProfiles.profile === PowerProfile.PowerSaver
                readonly property bool performance: PowerProfiles.profile === PowerProfile.Performance
                icon: saver ? "leaf" : "gauge"
                caption: saver ? "Ahorro" : performance ? "Rendimiento" : "Equilibrado"
                active: saver || performance
                accent: center.shell.toneFor(saver ? "#34c759" : "#ff453a")
                onClicked: center.cyclePowerProfile()
            }
        }

        // ── Levels ─────────────────────────────────────────────────────────
        Slider {
            readonly property var audio: center.sink ? center.sink.audio : null
            label: "Volumen"
            value: audio ? audio.volume : 0
            dimmed: audio !== null && audio.muted
            icon: dimmed || position <= 0.001 ? "volumeMute" : position < 0.5 ? "volumeLow" : "volumeHigh"
            onMoved: (target) => center.shell.setVolume(target)
            onIconClicked: if (audio) audio.muted = !audio.muted
        }
        Slider {
            visible: center.shell.backlightDevice !== ""
            label: "Brillo"
            icon: "brightness"
            value: Math.max(0, center.shell.lastBrightness)
            onMoved: (target) => center.shell.setBrightness(target)
        }

        // ── Timer ──────────────────────────────────────────────────────────
        Item {
            width: parent.width
            height: 34

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: !center.shell.timerActive
                spacing: 8

                IslandIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "timer"
                    size: 19
                    color: center.shell.themeOnSurfaceVariant
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 4
                    text: "Temporizador"
                    color: center.shell.themeOnSurfaceVariant
                    font.family: center.shell.uiFont
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                Repeater {
                    model: [5, 10, 25, 50]
                    delegate: Rectangle {
                        id: chip
                        required property int modelData
                        width: 54; height: 30; radius: 15
                        antialiasing: true
                        color: Qt.rgba(center.shell.themeOnSurface.r, center.shell.themeOnSurface.g, center.shell.themeOnSurface.b,
                            chipMouse.containsMouse ? 0.16 : 0.09)
                        scale: chipMouse.pressed ? 0.92 : 1
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        Accessible.role: Accessible.Button
                        Accessible.name: "Temporizador de " + modelData + " minutos"
                        Text {
                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: chip.modelData + " min"
                            color: center.shell.themeOnSurface
                            font.family: center.shell.uiFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: center.shell.startTimer(chip.modelData * 60)
                        }
                    }
                }
            }

            Item {
                anchors.fill: parent
                visible: center.shell.timerActive

                LevelRing {
                    id: timerRing
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26
                    thickness: 3
                    value: center.shell.timerFraction
                    color: center.shell.toneFor("#ff9f0a")
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.left: timerRing.right
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: center.shell.formatTime(center.shell.timerSeconds)
                    color: center.shell.toneFor("#ff9f0a")
                    font.family: center.shell.uiFont
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    IslandButton {
                        icon: center.shell.timerPaused ? "play" : "pause"
                        label: center.shell.timerPaused ? "Reanudar temporizador" : "Pausar temporizador"
                        foreground: center.shell.themeOnSurface
                        onClicked: center.shell.toggleTimer()
                    }
                    IslandButton {
                        icon: "close"
                        label: "Cancelar temporizador"
                        foreground: center.shell.themeOnSurface
                        onClicked: center.shell.cancelTimer()
                    }
                }
            }
        }
    }
}
