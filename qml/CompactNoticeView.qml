pragma ComponentBehavior: Bound

import QtQuick

ModeView {
    id: view
    modeName: "notice"
    fadeDuration: 200
    anchors.fill: parent
    anchors.leftMargin: 11
    anchors.rightMargin: 24

    Rectangle {
        id: noticeChip
        anchors.verticalCenter: parent.verticalCenter
        width: 38; height: 38; radius: 19
        antialiasing: true
        color: Qt.rgba(view.shell.noticeColor.r, view.shell.noticeColor.g, view.shell.noticeColor.b, 0.18)
        IslandIcon {
            id: noticeGlyph
            anchors.centerIn: parent
            name: view.shell.noticeIcon
            size: 20
            color: view.shell.noticeColor
        }
        SequentialAnimation {
            running: view.shell.mode === "notice"
            loops: 3
            NumberAnimation { target: noticeGlyph; property: "rotation"; to: 14; duration: 90 }
            NumberAnimation { target: noticeGlyph; property: "rotation"; to: -14; duration: 160 }
            NumberAnimation { target: noticeGlyph; property: "rotation"; to: 0; duration: 110 }
            PauseAnimation { duration: 500 }
        }
    }
    Column {
        anchors.left: noticeChip.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Text {
            width: parent.width
            text: view.shell.noticeText
            textFormat: Text.PlainText
            color: view.shell.themeOnSurface
            font.family: view.shell.uiFont
            font.pixelSize: 13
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
            font.pixelSize: 11
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }
}
