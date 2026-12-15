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

    // Dragged past an end it gives a little that way, less and less, and comes
    // back when it is let go.
    property real pull: 0
    SpringAnimation { id: back; target: slider; property: "pull"; to: 0; spring: 4; damping: 0.36; epsilon: 0.05 }
    property real swell: mouse.pressed ? 1.04 : 1
    Behavior on swell { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }
    transform: Scale {
        origin.x: slider.pull < 0 ? slider.width : 0
        origin.y: slider.height / 2
        xScale: 1 + Math.abs(slider.pull) / Math.max(1, slider.width)
        yScale: slider.swell
    }
    // Its icon jumps as it reaches an end by hand.
    readonly property int end: position <= 0 ? -1 : position >= 1 ? 1 : 0
    onEndChanged: if (end !== 0 && held) bump.restart()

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
        id: glyph
        x: (parent.height - size) / 2
        anchors.verticalCenter: parent.verticalCenter
        name: slider.icon
        size: 18
        color: slider.iconColor
        SequentialAnimation {
            id: bump
            NumberAnimation { target: glyph; property: "scale"; to: 1.18; duration: 100; easing.type: Easing.OutCubic }
            NumberAnimation { target: glyph; property: "scale"; to: 1; duration: Tokens.time.base; easing.type: Easing.OutCubic }
        }
    }

    // Written twice, each one cut where the fill ends: it changes colour as the
    // fill goes under it.
    Item {
        x: fill.width
        width: slider.width - x
        height: parent.height
        clip: true
        SliderReading { owner: slider; end: parent.width; color: slider.foreground }
    }
    Item {
        width: fill.width
        height: parent.height
        clip: true
        SliderReading { owner: slider; end: slider.width; color: slider.iconColor }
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
            const past = x < 0 ? x : Math.max(0, x - slider.width)
            back.stop()
            slider.pull = Math.sign(past) * Tokens.slider.stretch * (1 - Math.exp(-Math.abs(past) / 60))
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
        onCanceled: back.start()
        onReleased: {
            back.start()
            if (onIcon)
                slider.iconClicked()
            else
                landing.restart()
        }
        onWheel: (wheel) => {
            if (wheel.angleDelta.y === 0)
                return
            landing.stop()
            const next = Math.max(0, Math.min(1, slider.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)))
            // Scrolling up never lowers a value above the range (volume over 100 %).
            if (wheel.angleDelta.y > 0 && next <= slider.value)
                return
            slider.moved(next)
        }
    }
}
