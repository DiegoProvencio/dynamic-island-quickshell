pragma ComponentBehavior: Bound

import Quickshell.Services.UPower
import QtQuick
import "tokens.js" as Tokens

// The battery and how hard the laptop works.
ControlPage {
    id: page

    title: "Energía"

    Column {
        width: parent.width
        spacing: 4

        Item {
            width: parent.width
            height: 64
            visible: page.shell.system.hasBattery

            Text {
                id: level
                textFormat: Text.PlainText
                x: 8
                text: Math.round(page.shell.system.batteryLevel) + " %"
                color: page.shell.themeOnSurface
                font.family: page.shell.uiFont
                font.pixelSize: Tokens.text.display
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            Text {
                textFormat: Text.PlainText
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.baseline: level.baseline
                text: page.shell.system.batteryDetail
                color: page.shell.themeOnSurfaceVariant
                font.family: page.shell.uiFont
                font.pixelSize: Tokens.text.label
                font.weight: Font.Medium
            }
            Rectangle {
                x: 8
                y: 42
                width: parent.width - 18
                height: 6
                radius: 3
                antialiasing: true
                color: Qt.rgba(page.shell.themeOnSurface.r, page.shell.themeOnSurface.g, page.shell.themeOnSurface.b, 0.12)
                Rectangle {
                    width: Math.max(height, parent.width * page.shell.system.batteryLevel / 100)
                    height: parent.height
                    radius: parent.radius
                    antialiasing: true
                    color: page.shell.batteryColorFor(page.shell.system.batteryLevel)
                }
            }
        }

        Repeater {
            model: [
                { profile: PowerProfile.PowerSaver, icon: "leaf", title: "Ahorro", caption: "Alarga la batería" },
                { profile: PowerProfile.Balanced, icon: "gauge", title: "Equilibrado", caption: "Para el día a día" },
                { profile: PowerProfile.Performance, icon: "bolt", title: "Rendimiento", caption: "Más rápido, más consumo" }
            ]
            delegate: OptionRow {
                id: entry
                required property var modelData
                width: parent?.width ?? 0
                visible: modelData.profile !== PowerProfile.Performance || page.shell.system.hasPerformance
                shell: page.shell
                icon: modelData.icon
                title: modelData.title
                caption: modelData.caption
                selected: page.shell.system.powerProfile === modelData.profile
                onClicked: page.shell.system.setPowerProfile(entry.modelData.profile)
            }
        }
    }
}
