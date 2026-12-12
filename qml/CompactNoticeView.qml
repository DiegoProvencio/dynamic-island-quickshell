pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

ModeView {
    id: view
    modeName: "notice"

    Rectangle {
        id: chip
        x: 11
        anchors.verticalCenter: parent.verticalCenter
        width: 38; height: 38; radius: 19
        antialiasing: true
        color: Qt.rgba(view.shell.noticeColor.r, view.shell.noticeColor.g, view.shell.noticeColor.b, 0.18)
        IslandIcon {
            id: glyph
            anchors.centerIn: parent
            name: view.shell.noticeIcon
            size: 20
            color: view.shell.noticeColor
        }
        // Two short shakes, like a bell: enough to be seen from the side.
        SequentialAnimation {
            running: view.activeContent
            loops: 2
            NumberAnimation { target: glyph; property: "rotation"; to: 14; duration: 90 }
            NumberAnimation { target: glyph; property: "rotation"; to: -14; duration: 160 }
            NumberAnimation { target: glyph; property: "rotation"; to: 0; duration: 110 }
            PauseAnimation { duration: 500 }
        }
    }
    Column {
        anchors.left: chip.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Text {
            width: parent.width
            text: view.shell.noticeText
            textFormat: Text.PlainText
            color: view.shell.themeOnSurface
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            visible: text !== ""
            text: view.shell.noticeDetail
            textFormat: Text.PlainText
            color: view.shell.themeOnSurfaceVariant
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.caption
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }
}
