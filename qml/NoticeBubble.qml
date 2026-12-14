import QtQuick
import "tokens.js" as Tokens

// A notice, in a pill of its own to the right of the island: its icon, what
// happened, the detail and perhaps a button, in one line as tall as the pills.
// It has no logic: the notices and their queue are EarbudIsland's, and its
// place NoticeWindow's.
Item {
    id: bubble

    required property var shell
    // The most it may take.
    property real room: 440
    readonly property bool hovered: hover.hovered
    readonly property point pointer: hover.point.position

    readonly property bool offers: shell.noticeAction !== ""
    readonly property bool explained: shell.noticeDetail !== ""
    readonly property real textX: Tokens.pill.art + Tokens.pill.cover + Tokens.pill.gap
    readonly property real textEnd: offers ? 10 + offer.width + 8 : Tokens.pill.text
    readonly property real textRoom: Math.max(0, room - textX - textEnd)
    // The detail gives way first, but not all of it.
    readonly property real titleWidth: Math.min(Math.ceil(title.implicitWidth) + 1,
        explained ? Math.max(textRoom * 0.55, textRoom - Tokens.pill.gap - Math.ceil(detail.implicitWidth) - 1) : textRoom)
    readonly property real detailWidth: explained
        ? Math.min(Math.ceil(detail.implicitWidth) + 1, textRoom - titleWidth - Tokens.pill.gap) : 0
    readonly property real wantedWidth: shell.snap(textX + titleWidth + (explained ? Tokens.pill.gap + detailWidth : 0) + textEnd)

    width: wantedWidth
    height: shell.compactHeight

    Accessible.role: Accessible.Notification
    Accessible.name: shell.noticeText + (explained ? ", " + shell.noticeDetail : "")

    readonly property int serial: shell.noticeSerial
    onSerialChanged: {
        shake.stop()
        glyph.rotation = 0
        if (shell.noticeIcon === "bell" || shell.noticeIcon === "timer")
            shake.start()
        turn.restart()
    }
    // One notice giving way to the next.
    NumberAnimation { id: turn; target: content; property: "opacity"; from: 0; to: 1; duration: Tokens.time.enter; easing.type: Easing.OutCubic }

    HoverHandler { id: hover }

    BubbleSurface { shell: bubble.shell }

    // Left opens what it is about, if there is something to open. Any click
    // puts it away.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => bubble.shell.pressNotice(mouse.button === Qt.LeftButton)
    }

    Item {
        id: content
        anchors.fill: parent
        clip: true

        Rectangle {
            id: chip
            x: Tokens.pill.art
            anchors.verticalCenter: parent.verticalCenter
            width: Tokens.pill.cover; height: width; radius: width / 2
            antialiasing: true
            color: Qt.rgba(bubble.shell.noticeColor.r, bubble.shell.noticeColor.g, bubble.shell.noticeColor.b, 0.2)
            IslandIcon {
                id: glyph
                anchors.centerIn: parent
                name: bubble.shell.noticeIcon
                size: 15
                color: bubble.shell.noticeColor
            }
            // A short shake, as a bell or an alarm clock does.
            SequentialAnimation {
                id: shake
                PauseAnimation { duration: Tokens.time.base }
                NumberAnimation { target: glyph; property: "rotation"; to: 14; duration: 90 }
                NumberAnimation { target: glyph; property: "rotation"; to: -14; duration: 160 }
                NumberAnimation { target: glyph; property: "rotation"; to: 0; duration: 110 }
            }
        }
        Text {
            id: title
            x: bubble.textX
            width: bubble.titleWidth
            anchors.verticalCenter: parent.verticalCenter
            text: bubble.shell.noticeText
            textFormat: Text.PlainText
            maximumLineCount: 1
            color: bubble.shell.themeOnSurface
            font.family: bubble.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            id: detail
            x: bubble.textX + bubble.titleWidth + Tokens.pill.gap
            width: bubble.detailWidth
            visible: bubble.explained
            anchors.verticalCenter: parent.verticalCenter
            text: bubble.shell.noticeDetail
            textFormat: Text.PlainText
            maximumLineCount: 1
            color: bubble.shell.themeOnSurfaceVariant
            font.family: bubble.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        Chip {
            id: offer
            shell: bubble.shell
            visible: bubble.offers
            height: Tokens.pill.cover
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            readonly property bool joins: bubble.shell.noticeAction === "join"
            accented: joins
            text: joins ? bubble.shell.tr("Join") : "+5 min"
            label: joins ? bubble.shell.tr("Join the video call") : bubble.shell.tr("Five more minutes")
            onClicked: bubble.shell.runNoticeAction()
        }
    }
}
