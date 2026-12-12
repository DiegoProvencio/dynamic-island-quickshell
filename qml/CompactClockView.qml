pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// The time; with the pointer on it the pill widens and the date joins in.
ModeView {
    id: view
    modeName: "clock"

    Text {
        id: time
        textFormat: Text.PlainText
        x: view.shell.clockPillX
        anchors.verticalCenter: parent.verticalCenter
        visible: !view.shell.clockFlying
        text: view.shell.formatClock(view.shell.now)
        color: view.shell.themeOnSurface
        font.family: view.shell.uiFont
        font.pixelSize: Tokens.text.title
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
        Behavior on x { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    }
    Text {
        textFormat: Text.PlainText
        anchors.left: time.right
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: view.shell.clockPillDate
        color: view.shell.themeOnSurfaceVariant
        opacity: view.shell.clockPillOpen ? 1 : 0
        font.family: view.shell.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.Medium
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
    }
}
