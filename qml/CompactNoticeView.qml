pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

ModeView {
    id: view
    modeName: "notice"

    readonly property int serial: shell.noticeSerial
    onSerialChanged: {
        shake.restart()
        turn.restart()
    }
    // One notice giving way to the next.
    NumberAnimation { id: turn; target: words; property: "opacity"; from: 0; to: 1; duration: Tokens.time.enter; easing.type: Easing.OutCubic }

    Rectangle {
        id: chip
        x: 11
        anchors.verticalCenter: parent.verticalCenter
        width: 38; height: 38; radius: 19
        antialiasing: true
        color: Qt.rgba(view.shell.noticeColor.r, view.shell.noticeColor.g, view.shell.noticeColor.b, 0.18)
        Behavior on color { ColorAnimation { duration: Tokens.time.base } }
        IslandIcon {
            id: glyph
            anchors.centerIn: parent
            name: view.shell.noticeIcon
            size: 20
            color: view.shell.noticeColor
        }
        // Two short shakes, like a bell: enough to be seen from the side.
        SequentialAnimation {
            id: shake
            loops: 2
            NumberAnimation { target: glyph; property: "rotation"; to: 14; duration: 90 }
            NumberAnimation { target: glyph; property: "rotation"; to: -14; duration: 160 }
            NumberAnimation { target: glyph; property: "rotation"; to: 0; duration: 110 }
            PauseAnimation { duration: 500 }
        }
    }
    Chip {
        id: offer
        shell: view.shell
        visible: view.shell.noticeAction !== ""
        anchors.right: parent.right
        anchors.rightMargin: 15
        anchors.verticalCenter: parent.verticalCenter
        text: "+5 min"
        label: view.shell.tr("Five more minutes")
        onClicked: view.shell.runNoticeAction()
    }
    Column {
        id: words
        anchors.left: chip.right
        anchors.leftMargin: 12
        anchors.right: offer.visible ? offer.left : parent.right
        anchors.rightMargin: offer.visible ? 10 : 22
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
