pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// Small round toggle with a caption below it.
Item {
    id: toggle

    required property var shell
    property string icon: "moon"
    property string caption: ""
    property bool active: false
    // The program behind it is not installed or not running.
    property bool available: true
    property color accent: shell.toneFor(Tokens.tone.blue)
    // The power mode whose colour fills it, and whose scene a click brings
    // ("saver", "balanced" or "performance"), "" for the plain accent.
    property string scene: ""
    readonly property color ink: shell.themeOnSurface

    signal clicked()
    // The disc first: it has to know that the change to come is of a click.
    function press() {
        (living.item as ModeDisc)?.play()
        clicked()
    }

    implicitWidth: 64
    implicitHeight: 62
    visible: available

    // One with a scene goes from mode to mode: it is never off.
    Accessible.role: scene === "" ? Accessible.CheckBox : Accessible.Button
    Accessible.name: caption
    Accessible.checked: active
    Accessible.onPressAction: toggle.press()

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 44; height: 44; radius: 22
        antialiasing: true
        color: Qt.rgba(toggle.ink.r, toggle.ink.g, toggle.ink.b, mouse.pressed ? 0.2 : mouse.containsMouse ? 0.16 : 0.09)
        scale: mouse.pressed ? 0.9 : 1
        Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
        Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

        FillDisc {
            id: disc
            on: toggle.active && toggle.scene === ""
            tone: Qt.lighter(toggle.accent, mouse.containsMouse ? 1.1 : 1)
        }
        Loader {
            id: living
            anchors.fill: parent
            active: toggle.scene !== ""
            sourceComponent: ModeDisc {
                shell: toggle.shell
                scene: toggle.scene
                hovered: mouse.containsMouse
            }
        }
        IslandIcon {
            anchors.centerIn: parent
            scale: 1 + 0.12 * ((living.item as ModeDisc)?.jump ?? disc.jump)
            name: toggle.icon
            size: 20
            // A scene is dark behind it in every theme.
            color: toggle.scene !== "" ? "white"
                : toggle.active ? (toggle.shell.tideTheme ? "white" : toggle.shell.themeSurfaceLow) : toggle.ink
        }
    }

    Text {
        textFormat: Text.PlainText
        anchors.bottom: parent.bottom
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: toggle.caption
        color: toggle.active ? toggle.ink : toggle.shell.themeOnSurfaceVariant
        font.family: toggle.shell.uiFont
        font.pixelSize: Tokens.text.caption
        font.weight: Font.Medium
        elide: Text.ElideRight
        Behavior on color { ColorAnimation { duration: Tokens.time.base } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: toggle.press()
    }
}
