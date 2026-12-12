import QtQuick
import "tokens.js" as Tokens

ModeView {
    id: view
    modeName: "device"

    EarbudChip {
        id: chip
        shell: view.shell
        x: 13
        anchors.verticalCenter: parent.verticalCenter
    }

    Column {
        anchors.left: chip.right
        anchors.leftMargin: 12
        anchors.right: charge.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: view.shell.deviceName || "Auriculares"
            color: view.shell.themeOnSurface
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: "Conectados"
            color: view.shell.themeOnSurfaceVariant
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.caption
            font.weight: Font.Medium
        }
    }

    BatteryLabel {
        id: charge
        shell: view.shell
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.verticalCenter: parent.verticalCenter
        level: view.shell.batteryLevel
    }
}
