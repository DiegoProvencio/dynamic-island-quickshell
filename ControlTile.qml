import QtQuick

// Wide toggle tile: round status chip, title and live subtitle.
Rectangle {
    id: tile

    property string icon: "wifi"
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property color foreground: "white"
    property color secondary: "#8e8e93"
    property color accent: "#0a84ff"
    property color accentContrast: "white"
    property string fontFamily: ""

    signal clicked()

    implicitHeight: 58
    radius: 20
    antialiasing: true
    color: Qt.rgba(foreground.r, foreground.g, foreground.b, mouse.pressed ? 0.16 : mouse.containsMouse ? 0.12 : 0.08)
    scale: mouse.pressed ? 0.97 : 1
    Behavior on color { ColorAnimation { duration: 140 } }
    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 2 } }

    Accessible.role: Accessible.CheckBox
    Accessible.name: title
    Accessible.checked: active
    Accessible.onPressAction: tile.clicked()

    Rectangle {
        id: chip
        x: 11
        anchors.verticalCenter: parent.verticalCenter
        width: 36; height: 36; radius: 18
        antialiasing: true
        color: tile.active ? tile.accent : Qt.rgba(tile.foreground.r, tile.foreground.g, tile.foreground.b, 0.12)
        Behavior on color { ColorAnimation { duration: 200 } }

        IslandIcon {
            anchors.centerIn: parent
            name: tile.icon
            size: 18
            color: tile.active ? tile.accentContrast : tile.foreground
        }
    }

    Column {
        anchors.left: chip.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: tile.title
            color: tile.foreground
            font.family: tile.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: tile.subtitle
            color: tile.secondary
            font.family: tile.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.clicked()
    }
}
