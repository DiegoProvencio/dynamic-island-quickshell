pragma ComponentBehavior: Bound

import Quickshell.Services.UPower
import QtQuick
import "tokens.js" as Tokens

// The battery, as a card that is itself filled to its level, and how hard the
// laptop works.
ControlPage {
    id: page

    title: page.shell.tr("Power")
    contentHeight: (battery.visible ? battery.height : 0) + heading.height + modes.height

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

    SectionLabel {
        id: heading
        shell: page.shell
        y: battery.visible ? battery.height : 0
        text: page.shell.tr("Power mode")
    }
    Row {
        id: modes
        anchors.top: heading.bottom
        width: parent.width
        spacing: 10
        readonly property int count: page.shell.system.hasPerformance ? 3 : 2

        Repeater {
            model: [
                { profile: PowerProfile.PowerSaver, icon: "leaf", title: page.shell.tr("Power saver"), caption: page.shell.tr("Lasts longer"), tone: Tokens.tone.green },
                { profile: PowerProfile.Balanced, icon: "gauge", title: page.shell.tr("Balanced"), caption: page.shell.tr("For every day"), tone: Tokens.tone.blue },
                { profile: PowerProfile.Performance, icon: "bolt", title: page.shell.tr("Performance"), caption: page.shell.tr("Uses more power"), tone: Tokens.tone.blue }
            ]
            delegate: Rectangle {
                id: mode
                required property var modelData
                readonly property bool chosen: page.shell.system.powerProfile === modelData.profile
                visible: modelData.profile !== PowerProfile.Performance || page.shell.system.hasPerformance
                width: (modes.width - modes.spacing * (modes.count - 1)) / modes.count
                height: 106
                radius: Tokens.radius.tile
                antialiasing: true
                color: Qt.rgba(page.ink.r, page.ink.g, page.ink.b, mouse.pressed ? 0.16 : chosen || mouse.containsMouse ? 0.12 : 0.06)
                scale: mouse.pressed ? 0.975 : 1
                Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
                Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.title + ", " + modelData.caption
                Accessible.checked: chosen
                Accessible.onPressAction: page.shell.system.setPowerProfile(mode.modelData.profile)

                Rectangle {
                    x: 11; y: 11
                    width: 38; height: 38; radius: 19
                    antialiasing: true
                    color: mode.chosen ? page.shell.toneFor(mode.modelData.tone) : Qt.rgba(page.ink.r, page.ink.g, page.ink.b, 0.1)
                    Behavior on color { ColorAnimation { duration: Tokens.time.base } }
                    IslandIcon {
                        anchors.centerIn: parent
                        name: mode.modelData.icon
                        size: 19
                        color: mode.chosen ? (page.shell.tideTheme ? "white" : page.shell.themeSurfaceLow) : page.ink
                    }
                }
                Column {
                    x: 12
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 11
                    width: parent.width - 2 * x
                    spacing: 1
                    Text {
                        textFormat: Text.PlainText
                        width: parent.width
                        text: mode.modelData.title
                        color: page.ink
                        font.family: page.shell.uiFont
                        font.pixelSize: Tokens.text.body
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        textFormat: Text.PlainText
                        width: parent.width
                        text: mode.modelData.caption
                        color: page.shell.themeOnSurfaceVariant
                        font.family: page.shell.uiFont
                        font.pixelSize: Tokens.text.caption
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.shell.system.setPowerProfile(mode.modelData.profile)
                }
            }
        }
    }
}
