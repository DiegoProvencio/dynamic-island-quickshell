import QtQuick
import "tokens.js" as Tokens

// A notice: what it is about, a line of detail and, if there is something to
// do, its button. A click on it follows it to the calendar if it is an event;
// a right click only takes it away.
Item {
    id: card

    required property var shell
    // Undefined once it is gone: the card keeps what it said while it leaves.
    required property var found
    property var notice: ({ serial: 0, icon: "bell", title: "", detail: "", tone: "white", action: "" })
    onFoundChanged: if (found) notice = found
    Component.onCompleted: if (found) notice = found

    // The pointer moved on it.
    signal stirred()
    readonly property bool touched: hover.hovered && found !== undefined
    readonly property bool offers: notice.action !== ""
    readonly property bool joins: notice.action === "join"

    height: Tokens.notice.height
    enabled: found !== undefined

    Accessible.role: Accessible.Notification
    Accessible.name: notice.title
    Accessible.description: notice.detail

    HoverHandler {
        id: hover
        onPointChanged: if (hovered) card.stirred()
    }

    BubbleSurface {
        shell: card.shell
        radius: Tokens.notice.radius
        // Glass beside the notch too, as a panel that came off the edge.
        solid: false
    }

    // Lit under the pointer, and gives a little when it is pressed.
    Rectangle {
        anchors.fill: parent
        radius: Tokens.notice.radius
        antialiasing: true
        color: card.shell.themeOnSurface
        opacity: press.pressed ? 0.08 : card.touched ? 0.045 : 0
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
    }
    scale: press.pressed ? 0.98 : 1
    Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

    MouseArea {
        id: press
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => card.shell.pressNotice(mouse.button === Qt.LeftButton, card.notice)
    }

    Rectangle {
        id: tile
        x: Tokens.notice.side
        anchors.verticalCenter: parent.verticalCenter
        width: Tokens.notice.tile; height: width; radius: 14
        antialiasing: true
        color: Qt.alpha(card.notice.tone, 0.22)
        IslandIcon {
            id: glyph
            anchors.centerIn: parent
            name: card.notice.icon
            size: 24
            color: card.notice.tone
        }
    }
    // A short shake, as a bell or an alarm clock does.
    readonly property int serial: notice.serial
    onSerialChanged: if (notice.icon === "bell" || notice.icon === "timer") shake.restart()
    SequentialAnimation {
        id: shake
        PauseAnimation { duration: Tokens.time.appear }
        NumberAnimation { target: glyph; property: "rotation"; to: 14; duration: 90 }
        NumberAnimation { target: glyph; property: "rotation"; to: -14; duration: 160 }
        NumberAnimation { target: glyph; property: "rotation"; to: 0; duration: 110 }
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: tile.right
        anchors.leftMargin: 13
        anchors.right: card.offers ? offer.left : parent.right
        anchors.rightMargin: card.offers ? 12 : Tokens.notice.side
        spacing: 3
        Text {
            width: parent.width
            text: card.notice.title
            textFormat: Text.PlainText
            maximumLineCount: 1
            elide: Text.ElideRight
            color: card.shell.themeOnSurface
            font.family: card.shell.uiFont
            font.pixelSize: Tokens.text.notice
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            visible: text !== ""
            text: card.notice.detail
            textFormat: Text.PlainText
            maximumLineCount: 1
            elide: Text.ElideRight
            color: card.shell.themeOnSurfaceVariant
            font.family: card.shell.uiFont
            font.pixelSize: Tokens.text.label
            font.weight: Font.Medium
        }
    }
    Chip {
        id: offer
        shell: card.shell
        visible: card.offers
        anchors.right: parent.right
        anchors.rightMargin: Tokens.notice.side
        anchors.verticalCenter: parent.verticalCenter
        accented: card.joins
        text: card.joins ? card.shell.tr("Join") : "+5 min"
        label: card.joins ? card.shell.tr("Join the video call") : card.shell.tr("Five more minutes")
        onClicked: card.shell.runNoticeAction(card.notice)
    }
}
