import QtQuick
import "tokens.js" as Tokens

// Thick capsule slider. The fill never gets narrower than the icon's circle,
// so the icon always rests on it. While dragging it follows the pointer, not
// the (slightly late) value reported by the system.
Item {
    id: slider

    required property var shell
    property real value: 0
    property string icon: "volumeHigh"
    property string label: ""
    property bool dimmed: false
    property real dragValue: 0
    readonly property color foreground: shell.themeOnSurface
    readonly property color fillColor: shell.tideTheme ? "white" : shell.themePrimary
    readonly property color iconColor: shell.tideTheme ? "#2c2c2e" : shell.themeSurfaceLow

    // Let go, it stays where it was left until the system says the same.
    readonly property bool held: mouse.pressed || landing.running
    readonly property real position: Math.max(0, Math.min(1, held ? dragValue : value))
    onValueChanged: if (landing.running && Math.abs(value - dragValue) < 0.015) landing.stop()
    Timer { id: landing; interval: 500 }

    signal moved(real value)
    signal iconClicked()

    implicitHeight: 40

    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.onIncreaseAction: slider.moved(Math.min(1, slider.value + 0.05))
    Accessible.onDecreaseAction: slider.moved(Math.max(0, slider.value - 0.05))

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        antialiasing: true
        color: Qt.rgba(slider.foreground.r, slider.foreground.g, slider.foreground.b, mouse.containsMouse ? 0.13 : 0.09)
        Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
    }

    Rectangle {
        id: fill
        height: parent.height
        // It fills up as the control centre opens.
        width: height + (parent.width - height) * slider.position * slider.shell.unfold
        radius: height / 2
        antialiasing: true
        color: slider.fillColor
        opacity: slider.dimmed ? 0.45 : 0.94
        Behavior on width { enabled: !mouse.pressed && slider.shell.unfold === 1; NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
    }

    IslandIcon {
        x: (parent.height - size) / 2
        anchors.verticalCenter: parent.verticalCenter
        name: slider.icon
        size: 18
        color: slider.iconColor
    }

    // Written twice, each one cut where the fill ends: it changes colour as the
    // fill goes under it.
    component Reading: Text {
        // Where the right end of the slider is, inside what cuts it.
        required property real end
        required property LevelSlider owner
        textFormat: Text.PlainText
        x: end - 14 - width
        anchors.verticalCenter: parent.verticalCenter
        text: owner.shell.tr("%1%", Math.round(owner.position * 100))
        font.family: owner.shell.uiFont
        font.pixelSize: Tokens.text.label
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
    Item {
        x: fill.width
        width: slider.width - x
        height: parent.height
        clip: true
        Reading { owner: slider; end: parent.width; color: slider.foreground }
    }
    Item {
        width: fill.width
        height: parent.height
        clip: true
        Reading { owner: slider; end: slider.width; color: slider.iconColor }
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
        onReleased: {
            if (onIcon)
                slider.iconClicked()
            else
                landing.restart()
        }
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
