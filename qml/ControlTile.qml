import QtQuick
import "tokens.js" as Tokens

// Wide tile in two parts: the round chip switches the service on and off, the
// rest opens its list (`opened`). Without a list the whole tile switches.
Rectangle {
    id: tile

    required property var shell
    property string icon: "wifi"
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool expandable: true
    readonly property color ink: shell.themeOnSurface

    signal toggled()
    signal opened()

    implicitHeight: Tokens.control.tile
    radius: Tokens.radius.tile
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, body.pressed ? 0.16 : body.containsMouse ? 0.12 : 0.08)
    scale: body.pressed ? 0.975 : 1
    Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
    Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: title + ": " + subtitle
    Accessible.onPressAction: tile.expandable ? tile.opened() : tile.toggled()

    MouseArea {
        id: body
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.expandable ? tile.opened() : tile.toggled()
    }

    Rectangle {
        id: chip
        x: 11
        anchors.verticalCenter: parent.verticalCenter
        width: 38; height: 38; radius: 19
        antialiasing: true
        color: Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, chipMouse.containsMouse ? 0.2 : 0.12)
        scale: chipMouse.pressed ? 0.9 : chipMouse.containsMouse ? 1.06 : 1
        Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
        Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

        Accessible.role: Accessible.CheckBox
        Accessible.name: tile.title
        Accessible.checked: tile.active
        Accessible.onPressAction: tile.toggled()

        FillDisc {
            id: disc
            on: tile.active
            tone: Qt.lighter(tile.shell.toneFor(Tokens.tone.blue), chipMouse.containsMouse ? 1.1 : 1)
        }
        IslandIcon {
            anchors.centerIn: parent
            scale: 1 + 0.12 * disc.jump
            name: tile.icon
            size: 19
            color: tile.active ? (tile.shell.tideTheme ? "white" : tile.shell.themeSurfaceLow) : tile.ink
        }
        MouseArea {
            id: chipMouse
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.toggled()
        }
    }

    Column {
        anchors.left: chip.right
        anchors.leftMargin: 10
        anchors.right: arrow.visible ? arrow.left : parent.right
        anchors.rightMargin: arrow.visible ? 0 : 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: tile.title
            color: tile.ink
            font.family: tile.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: tile.subtitle
            color: tile.shell.themeOnSurfaceVariant
            font.family: tile.shell.uiFont
            font.pixelSize: Tokens.text.caption
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }
    IslandIcon {
        id: arrow
        visible: tile.expandable
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        name: "chevronRight"
        size: 15
        color: tile.shell.themeOnSurfaceVariant
        opacity: body.containsMouse ? 1 : 0.6
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
    }
}
