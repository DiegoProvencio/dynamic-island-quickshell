import QtQuick
import "tokens.js" as Tokens

// The earbuds: name, one reading of their charge, and letting them go.
Item {
    id: view

    required property var shell

    EarbudChip {
        id: chip
        shell: view.shell
        x: Tokens.space.panel
        y: Tokens.space.panel
        width: 48
    }
    Column {
        anchors.left: chip.right
        anchors.leftMargin: 14
        anchors.right: percent.left
        anchors.rightMargin: 12
        anchors.verticalCenter: chip.verticalCenter
        spacing: 2
        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: view.shell.deviceName || "Auriculares"
            color: view.shell.themeOnSurface
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.title
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            textFormat: Text.PlainText
            width: parent.width
            readonly property real level: view.shell.batteryLevel
            text: level < 0 ? "Conectados" : level < 15 ? "Ponlos a cargar pronto" : level < 35 ? "Batería baja" : "Conectados"
            color: level >= 0 && level < 35 ? view.shell.batteryColor() : view.shell.themeOnSurfaceVariant
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.label
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }
    Text {
        id: percent
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: Tokens.space.panel + 2
        anchors.verticalCenter: chip.verticalCenter
        text: view.shell.batteryLevel < 0 ? "" : view.shell.batteryLevel + " %"
        color: view.shell.themeOnSurface
        font.family: view.shell.uiFont
        font.pixelSize: Tokens.text.heading
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }

    Rectangle {
        id: bar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.space.panel
        anchors.rightMargin: Tokens.space.panel
        anchors.top: chip.bottom
        anchors.topMargin: 16
        height: 6
        radius: 3
        antialiasing: true
        color: Qt.rgba(view.shell.themeOnSurface.r, view.shell.themeOnSurface.g, view.shell.themeOnSurface.b, 0.12)
        Rectangle {
            width: view.shell.batteryLevel < 0 ? 0 : Math.max(height, parent.width * view.shell.batteryLevel / 100)
            height: parent.height
            radius: parent.radius
            antialiasing: true
            color: view.shell.batteryColor()
            Behavior on width { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
        }
    }

    Row {
        anchors.right: bar.right
        anchors.top: bar.bottom
        anchors.topMargin: 16
        spacing: 8
        Chip {
            shell: view.shell
            text: "Otros dispositivos"
            onClicked: view.shell.openControlPage("bluetooth")
        }
        Chip {
            shell: view.shell
            text: "Desconectar"
            onClicked: view.shell.disconnectDevice()
        }
    }
}
