import QtQuick
import "tokens.js" as Tokens

// A row in the control centre's lists: something to pick (`selected` marks the
// one in use) with, on the right, a button, a padlock or the tick.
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
    // Connecting or the like: the row pulses and takes no clicks.
    property bool busy: false
    readonly property color ink: shell.themeOnSurface
    readonly property color accent: shell.toneFor(Tokens.tone.blue)

    signal clicked()
    signal actionClicked()

    implicitHeight: 48
    radius: 16
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, mouse.pressed ? 0.15 : mouse.containsMouse ? 0.1 : selected ? 0.07 : 0)
    Behavior on color { ColorAnimation { duration: Tokens.time.quick } }

    Accessible.role: Accessible.Button
    Accessible.name: title + (caption !== "" ? ", " + caption : "")
    Accessible.onPressAction: option.clicked()

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !option.busy
        cursorShape: Qt.PointingHandCursor
        onClicked: option.clicked()
    }

    Item {
        id: content
        anchors.fill: parent
        SequentialAnimation on opacity {
            running: option.busy
            loops: Animation.Infinite
            onRunningChanged: if (!running) content.opacity = 1
            NumberAnimation { to: 0.45; duration: 600; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
        }

        Rectangle {
            id: chip
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 32; height: 32; radius: 16
            antialiasing: true
            color: option.selected ? option.accent : Qt.rgba(option.ink.r, option.ink.g, option.ink.b, 0.1)
            Behavior on color { ColorAnimation { duration: Tokens.time.base } }
            IslandIcon {
                anchors.centerIn: parent
                name: option.icon
                size: 17
                color: option.selected ? (option.shell.tideTheme ? "white" : option.shell.themeSurfaceLow) : option.ink
            }
        }
        Column {
            anchors.left: chip.right
            anchors.leftMargin: 11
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
            anchors.rightMargin: 10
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
}
