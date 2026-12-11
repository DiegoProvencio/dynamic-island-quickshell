pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects

ModeView {
    id: connectionCompact
    modeName: "device"
    anchors.fill: parent
    anchors.leftMargin: 14
    anchors.rightMargin: 22

    Rectangle {
        id: compactChip
        width: 38
        height: 38
        radius: 19
        anchors.verticalCenter: parent.verticalCenter
        antialiasing: true
        color: Qt.rgba(connectionCompact.shell.batteryColor().r, connectionCompact.shell.batteryColor().g, connectionCompact.shell.batteryColor().b, 0.15)
        border.width: 1
        border.color: Qt.rgba(connectionCompact.shell.batteryColor().r, connectionCompact.shell.batteryColor().g, connectionCompact.shell.batteryColor().b, 0.22)

        Image {
            id: compactEarbudIcon
            anchors.centerIn: parent
            width: 22
            height: 22
            sourceSize: Qt.size(44, 44)
            source: Qt.resolvedUrl("../assets/earbuds.svg")
            fillMode: Image.PreserveAspectFit
            smooth: true
            visible: false
        }
        ColorOverlay {
            anchors.centerIn: parent
            width: 22
            height: 22
            source: compactEarbudIcon
            color: connectionCompact.shell.batteryColor()
            antialiasing: true
        }
    }

    Column {
        anchors.left: compactChip.right
        anchors.leftMargin: 11
        anchors.right: compactBattery.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: connectionCompact.shell.deviceName || "Auriculares"
            color: connectionCompact.shell.themeOnSurface
            font.family: connectionCompact.shell.uiFont
            font.pixelSize: 13
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Row {
            spacing: 5
            Rectangle {
                width: 5; height: 5; radius: 2.5
                anchors.verticalCenter: parent.verticalCenter
                color: connectionCompact.shell.batteryColor()
            }
            Text {
                textFormat: Text.PlainText
                text: "Conectado"
                color: connectionCompact.shell.themeOnSurfaceVariant
                font.family: connectionCompact.shell.uiFont
                font.pixelSize: 11
                font.weight: Font.Medium
                opacity: 0.85
            }
        }
    }

    Row {
        id: compactBattery
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: connectionCompact.shell.battery === "" ? "—" : connectionCompact.shell.battery + "%"
            color: connectionCompact.shell.themeOnSurface
            font.family: connectionCompact.shell.uiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        BatteryGlyph {
            anchors.verticalCenter: parent.verticalCenter
            width: 23
            height: 11.5
            level: connectionCompact.shell.battery === "" ? -1 : (Number(connectionCompact.shell.battery) || 0)
            fillColor: connectionCompact.shell.batteryColor()
            outlineColor: connectionCompact.shell.themeOnSurface
        }
    }
}
