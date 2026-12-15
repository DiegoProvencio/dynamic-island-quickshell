import QtQuick
import "tokens.js" as Tokens

// Slim bar with a knob: the track's position and the player's volume. While
// it is held it follows the pointer, not the value.
Item {
    id: slider

    property real value: 0
    property string label: ""
    property color color: "white"
    property color trackColor: Qt.rgba(color.r, color.g, color.b, 0.16)
    readonly property bool held: mouse.pressed
    readonly property real position: Math.max(0, Math.min(1, held ? mouse.fraction : value))
    // Whether it goes to a new value or jumps to it. Not for a position, which
    // moves all the time.
    property bool glides: false
    property real place: position
    Behavior on place {
        enabled: slider.glides && !slider.held
        NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic }
    }
    readonly property bool hot: mouse.containsMouse || held

    // While dragging, and once on release.
    signal moved(real value)
    signal released(real value)

    implicitHeight: 16

    Accessible.role: Accessible.Slider
    Accessible.name: label

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: slider.held ? 8 : slider.hot ? 6 : 4
        radius: height / 2
        antialiasing: true
        color: slider.trackColor
        Behavior on height { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

        Rectangle {
            width: Math.max(parent.height, parent.width * slider.place)
            height: parent.height
            radius: parent.radius
            antialiasing: true
            // It may tell where it is and not let itself be moved.
            visible: slider.enabled || slider.value > 0
            color: slider.color
        }
    }
    Rectangle {
        x: (slider.width - width) * slider.place
        anchors.verticalCenter: parent.verticalCenter
        width: 12; height: 12; radius: 6
        antialiasing: true
        color: slider.color
        // Grows once more under the pointer's grip.
        scale: slider.held ? 1.25 : slider.hot ? 1 : 0.4
        opacity: slider.hot ? 1 : 0
        Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        property real fraction: 0
        function follow(x) {
            fraction = Math.max(0, Math.min(1, x / slider.width))
            slider.moved(fraction)
        }
        onPressed: (event) => follow(event.x)
        onPositionChanged: (event) => { if (pressed) follow(event.x) }
        onReleased: slider.released(fraction)
    }
}
