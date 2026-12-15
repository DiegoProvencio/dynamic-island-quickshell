import QtQuick
import "tokens.js" as Tokens

// A charge level: its percentage and the battery drawn at it.
Row {
    id: label

    required property var shell
    property real level: -1     // 0–100, negative when unknown
    // False where the figure is set as the view arrives, not changed in sight.
    property bool rolls: true

    spacing: 6

    RollingText {
        rolls: label.rolls
        anchors.verticalCenter: parent.verticalCenter
        text: label.level < 0 ? "—" : label.shell.tr("%1%", Math.round(label.level))
        color: label.shell.themeOnSurface
        font.family: label.shell.uiFont
        font.pixelSize: Tokens.text.label
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
    BatteryGlyph {
        anchors.verticalCenter: parent.verticalCenter
        level: label.level
        fillColor: label.shell.batteryColorFor(label.level)
        outlineColor: label.shell.themeOnSurface
    }
}
