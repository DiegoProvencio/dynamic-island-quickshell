pragma ComponentBehavior: Bound

import Quickshell.Services.UPower
import QtQuick
import "tokens.js" as Tokens

// The battery, with its charge as water in it, and one row below: how hard the
// laptop works and where the charge stops.
ControlPage {
    id: page

    title: page.shell.tr("Power")
    contentHeight: modes.y + modes.height

    readonly property color ink: shell.themeOnSurface
    readonly property var system: shell.system
    readonly property var rule: system.chargeLimit

    BatteryTide {
        id: battery
        visible: page.system.hasBattery
        width: parent.width
        height: 72
        shell: page.shell
        level: page.system.batteryLevel
        flowing: page.system.filling
        pace: page.system.powerSaver ? 0 : page.system.performance ? 2 : 1
        limit: page.rule.supported && page.rule.enabled ? page.rule.end : 0

        Row {
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Text {
                textFormat: Text.PlainText
                text: page.shell.tr("%1%", Math.round(page.system.batteryLevel))
                color: page.ink
                font.family: page.shell.uiFont
                font.pixelSize: Tokens.text.display
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            IslandIcon {
                visible: page.system.charging
                anchors.verticalCenter: parent.verticalCenter
                name: "bolt"
                size: 20
                color: page.ink
            }
        }
        Column {
            anchors.right: parent.right
            anchors.rightMargin: 18 + battery.cap
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                textFormat: Text.PlainText
                anchors.right: parent.right
                text: battery.limit > 0 && page.system.charging && !page.system.filling
                    && Math.abs(page.system.batteryLevel - battery.limit) < 2
                    ? page.shell.tr("Charged to its limit") : page.system.batteryDetail
                color: page.ink
                font.family: page.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: Font.DemiBold
            }
            Text {
                textFormat: Text.PlainText
                anchors.right: parent.right
                visible: text !== ""
                // The limit only stops a charge: what is above it stays there
                // for as long as the cable is in.
                text: battery.limit > 0 && page.system.charging && page.system.batteryLevel > battery.limit + 1
                    ? page.shell.tr("It will go down once unplugged") : page.system.batteryNote
                color: page.ink
                opacity: 0.75
                font.family: page.shell.uiFont
                font.pixelSize: Tokens.text.caption
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
            }
        }
    }

    PowerModes {
        id: modes
        y: battery.visible ? battery.height + 12 : 0
        anchors.left: parent.left
        anchors.right: limit.visible ? limit.left : parent.right
        anchors.rightMargin: limit.visible ? 8 : 0
        shell: page.shell
        options: [{ key: "saver", icon: "leaf", label: page.shell.tr("Power saver"), accent: page.shell.toneFor(Tokens.tone.green) },
            { key: "balanced", icon: "gauge", label: page.shell.tr("Balanced") }]
            .concat(page.system.hasPerformance ? [{ key: "performance", icon: "bolt", label: page.shell.tr("Performance"),
                accent: page.shell.toneFor(Tokens.tone.blue) }] : [])
        value: page.system.powerSaver ? "saver" : page.system.performance ? "performance" : "balanced"
        onPicked: key => page.system.setPowerProfile(key === "saver" ? PowerProfile.PowerSaver
            : key === "performance" ? PowerProfile.Performance : PowerProfile.Balanced)
    }

    // Where the charge stops, for the battery to last more years.
    Rectangle {
        id: limit
        readonly property bool on: page.rule.enabled
        visible: battery.visible && page.rule.supported
        anchors.right: parent.right
        anchors.verticalCenter: modes.verticalCenter
        width: Math.ceil(figure.implicitWidth) + 82
        height: modes.height
        radius: height / 2
        antialiasing: true
        color: Qt.rgba(page.ink.r, page.ink.g, page.ink.b, 0.07)

        Text {
            id: figure
            textFormat: Text.PlainText
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            text: page.shell.tr("Up to %1%", page.rule.end)
            color: limit.on ? page.ink : page.shell.themeOnSurfaceVariant
            font.family: page.shell.uiFont
            font.pixelSize: Tokens.text.label
            font.weight: Font.DemiBold
            Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
        }
        IslandSwitch {
            shell: page.shell
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            label: page.shell.tr("Stop charging at %1%", page.rule.end)
            checked: limit.on
            enabled: !page.system.chargeLimitBusy
            onToggled: page.system.setChargeLimit(!checked)
        }
    }
}
