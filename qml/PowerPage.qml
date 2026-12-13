pragma ComponentBehavior: Bound

import Quickshell.Services.UPower
import QtQuick
import "tokens.js" as Tokens

// The battery, as a card that is itself filled to its level, and how hard the
// laptop works.
ControlPage {
    id: page

    title: page.shell.tr("Power")
    contentHeight: modes.y + modes.height

    readonly property color ink: shell.themeOnSurface

    Rectangle {
        id: battery
        readonly property var system: page.shell.system
        readonly property color tone: page.shell.batteryColorFor(system.batteryLevel)
        visible: system.hasBattery
        width: parent.width
        height: 96
        radius: Tokens.radius.tile
        antialiasing: true
        color: Qt.rgba(page.ink.r, page.ink.g, page.ink.b, 0.08)

        Rectangle {
            // Never narrower than its own corners.
            width: Math.max(2 * radius, parent.width * battery.system.batteryLevel / 100)
            height: parent.height
            radius: parent.radius
            antialiasing: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(battery.tone.r, battery.tone.g, battery.tone.b, 0.2) }
                GradientStop { position: 1; color: Qt.rgba(battery.tone.r, battery.tone.g, battery.tone.b, 0.46) }
            }
        }
        Column {
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Row {
                spacing: 6
                Text {
                    textFormat: Text.PlainText
                    text: page.shell.tr("%1%", Math.round(battery.system.batteryLevel))
                    color: page.ink
                    font.family: page.shell.uiFont
                    font.pixelSize: Tokens.text.display
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                IslandIcon {
                    visible: battery.system.charging
                    anchors.verticalCenter: parent.verticalCenter
                    name: "bolt"
                    size: 22
                    color: page.shell.toneFor(Tokens.tone.green)
                }
            }
            Text {
                textFormat: Text.PlainText
                text: battery.system.batteryDetail
                color: page.ink
                opacity: 0.75
                font.family: page.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: Font.Medium
            }
        }
    }

    Item {
        id: limit
        readonly property var rule: page.shell.system.chargeLimit
        visible: rule.supported
        y: battery.visible ? battery.height : 0
        width: parent.width
        height: visible ? 62 : 0

        Column {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 2
            spacing: 1
            Text {
                textFormat: Text.PlainText
                text: page.shell.tr("Stop charging at %1%", limit.rule.end)
                color: page.ink
                font.family: page.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: Font.DemiBold
            }
            // The limit only stops a charge: what is above it stays there
            // for as long as the cable is in.
            NoteText {
                shell: page.shell
                text: limit.rule.enabled && page.shell.system.batteryLevel > limit.rule.end + 1
                    ? page.shell.tr("It will go down once unplugged") : page.shell.tr("The battery lasts more years")
            }
        }
        IslandSwitch {
            shell: page.shell
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 2
            label: page.shell.tr("Stop charging at %1%", limit.rule.end)
            checked: limit.rule.enabled
            enabled: !page.shell.system.chargeLimitBusy
            onToggled: page.shell.system.setChargeLimit(!checked)
        }
    }

    SectionLabel {
        id: heading
        shell: page.shell
        y: limit.y + limit.height
        text: page.shell.tr("Power mode")
    }
    SegmentedControl {
        id: modes
        anchors.top: heading.bottom
        width: parent.width
        shell: page.shell
        options: [{ key: "saver", label: page.shell.tr("Power saver") }, { key: "balanced", label: page.shell.tr("Balanced") }]
            .concat(page.shell.system.hasPerformance ? [{ key: "performance", label: page.shell.tr("Performance") }] : [])
        value: page.shell.system.powerSaver ? "saver" : page.shell.system.performance ? "performance" : "balanced"
        onPicked: key => page.shell.system.setPowerProfile(key === "saver" ? PowerProfile.PowerSaver
            : key === "performance" ? PowerProfile.Performance : PowerProfile.Balanced)
    }
}
