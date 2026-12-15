import QtQuick
import "tokens.js" as Tokens

// A row in the control centre's lists: something to pick (`selected` marks the
// one in use) with, on the right, a button, a padlock or the tick. `prominent`
// makes it the card that heads a page with what is in use; what is put in it
// goes below, `extra` tall.
Rectangle {
    id: option

    required property var shell
    property string icon: ""
    property string title: ""
    property string caption: ""
    property color captionColor: shell.themeOnSurfaceVariant
    property bool selected: false
    property bool locked: false
    // Text of the button on the right, if any.
    property string action: ""
    // Connecting or the like: the row dims and takes no clicks.
    property bool busy: false
    property bool prominent: false
    property real extra: 0
    default property alias content: below.data
    // Nothing happens on a click.
    property bool inert: false
    readonly property color ink: shell.themeOnSurface
    readonly property color accent: shell.toneFor(Tokens.tone.blue)

    signal clicked()
    signal actionClicked()

    readonly property real rowHeight: prominent ? 62 : 48
    implicitHeight: rowHeight + extra
    radius: prominent ? Tokens.radius.tile : 16
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, (mouse.pressed ? 0.15 : mouse.containsMouse ? 0.1 : prominent ? 0.08 : 0))
    Behavior on color { ColorAnimation { duration: Tokens.time.quick } }

    Accessible.role: Accessible.Button
    Accessible.name: title + (caption !== "" ? ", " + caption : "")
    Accessible.onPressAction: option.clicked()

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !option.busy && !option.inert
        cursorShape: Qt.PointingHandCursor
        onClicked: option.clicked()
    }

    Item {
        id: row
        width: parent.width
        height: option.rowHeight
        // The caption says what it is doing. Still, as it can take minutes.
        opacity: option.busy ? 0.6 : 1
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }

        Rectangle {
            id: chip
            // In one column with the card's, whatever their size.
            x: 30 - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: option.prominent ? 38 : 32; height: width; radius: width / 2
            antialiasing: true
            color: option.selected ? option.accent : Qt.rgba(option.ink.r, option.ink.g, option.ink.b, 0.1)
            Behavior on color { ColorAnimation { duration: Tokens.time.base } }
            scale: mouse.pressed ? 0.92 : mouse.containsMouse ? 1.05 : 1
            Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }
            IslandIcon {
                anchors.centerIn: parent
                name: option.icon
                size: option.prominent ? 19 : 17
                color: option.selected ? (option.shell.tideTheme ? "white" : option.shell.themeSurfaceLow) : option.ink
            }
        }
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 60
            anchors.right: trailing.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: option.title
                color: option.ink
                font.family: option.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                textFormat: Text.PlainText
                width: parent.width
                visible: text !== ""
                text: option.caption
                color: option.captionColor
                font.family: option.shell.uiFont
                font.pixelSize: Tokens.text.caption
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
        }
        Row {
            id: trailing
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            IslandIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: option.locked && option.action === ""
                name: "lock"
                size: 15
                color: option.shell.themeOnSurfaceVariant
            }
            Chip {
                shell: option.shell
                anchors.verticalCenter: parent.verticalCenter
                visible: option.action !== ""
                height: 28
                text: option.action
                label: option.action + " " + option.title
                onClicked: option.actionClicked()
            }
            IslandIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: option.selected && option.action === ""
                name: "check"
                size: 18
                color: option.accent
            }
        }
    }

    Item {
        id: below
        x: 11
        anchors.top: row.bottom
        width: parent.width - 2 * x
        height: option.extra
    }
}
