import QtQuick

// Small round toggle with a caption below it.
Item {
    id: toggle

    property string icon: "moon"
    property string caption: ""
    property bool active: false
    property color foreground: "white"
    property color secondary: "#8e8e93"
    property color accent: "#5e5ce6"
    property color accentContrast: "white"
    property string fontFamily: ""

    signal clicked()

    implicitWidth: 64
    implicitHeight: 62

    Accessible.role: Accessible.CheckBox
    Accessible.name: caption
    Accessible.checked: active
    Accessible.onPressAction: toggle.clicked()

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 44; height: 44; radius: 22
        antialiasing: true
        color: toggle.active ? toggle.accent
            : Qt.rgba(toggle.foreground.r, toggle.foreground.g, toggle.foreground.b, mouse.containsMouse ? 0.15 : 0.09)
        scale: mouse.pressed ? 0.88 : 1
        Behavior on color { ColorAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 2.4 } }

        IslandIcon {
            anchors.centerIn: parent
            name: toggle.icon
            size: 20
            color: toggle.active ? toggle.accentContrast : toggle.foreground
        }
    }

    Text {
        textFormat: Text.PlainText
        anchors.bottom: parent.bottom
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: toggle.caption
        color: toggle.secondary
        font.family: toggle.fontFamily
        font.pixelSize: 10
        font.weight: Font.Medium
        elide: Text.ElideRight
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: toggle.clicked()
    }
}
