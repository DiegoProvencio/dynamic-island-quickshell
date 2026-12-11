import QtQuick

// Thick capsule slider. The fill never gets narrower than the icon's circle,
// so the icon always rests on it. While dragging it follows the pointer, not
// the (slightly late) value reported by the system.
Item {
    id: slider

    property real value: 0
    property string icon: "volumeHigh"
    property string label: ""
    property color foreground: "white"
    property color fillColor: "white"
    property color iconColor: "black"
    property bool dimmed: false
    property string fontFamily: ""
    property real dragValue: 0

    readonly property real position: Math.max(0, Math.min(1, mouse.pressed ? dragValue : value))

    signal moved(real value)
    signal iconClicked()

    implicitHeight: 38

    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.onIncreaseAction: slider.moved(Math.min(1, slider.value + 0.05))
    Accessible.onDecreaseAction: slider.moved(Math.max(0, slider.value - 0.05))

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        antialiasing: true
        color: Qt.rgba(slider.foreground.r, slider.foreground.g, slider.foreground.b, mouse.containsMouse ? 0.13 : 0.09)
        Behavior on color { ColorAnimation { duration: 140 } }
    }

    Rectangle {
        height: parent.height
        width: height + (parent.width - height) * slider.position
        radius: height / 2
        antialiasing: true
        color: slider.fillColor
        opacity: slider.dimmed ? 0.45 : 0.94
        Behavior on width { enabled: !mouse.pressed; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }
    }

    IslandIcon {
        x: (parent.height - size) / 2
        anchors.verticalCenter: parent.verticalCenter
        name: slider.icon
        size: 18
        color: slider.iconColor
    }

    Text {
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(slider.position * 100) + "%"
        // Flips once the fill reaches the label.
        color: slider.position > 0.9 ? slider.iconColor : slider.foreground
        font.family: slider.fontFamily
        font.pixelSize: 12
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        property bool onIcon: false
        property real pressX: 0

        function update(x) {
            slider.dragValue = Math.max(0, Math.min(1, (x - slider.height / 2) / (slider.width - slider.height)))
            slider.moved(slider.dragValue)
        }

        onPressed: (event) => {
            onIcon = event.x < slider.height
            pressX = event.x
            slider.dragValue = slider.value
            if (!onIcon)
                update(event.x)
        }
        onPositionChanged: (event) => {
            if (!pressed)
                return
            if (onIcon && Math.abs(event.x - pressX) < 6)
                return
            onIcon = false
            update(event.x)
        }
        onReleased: if (onIcon) slider.iconClicked()
        onWheel: (wheel) => {
            if (wheel.angleDelta.y === 0)
                return
            const next = Math.max(0, Math.min(1, slider.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)))
            // Scrolling up never lowers a value above the range (volume over 100 %).
            if (wheel.angleDelta.y > 0 && next <= slider.value)
                return
            slider.moved(next)
        }
    }
}
