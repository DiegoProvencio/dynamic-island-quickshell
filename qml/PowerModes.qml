pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// How hard the laptop works: an icon for each mode, and the chosen one opens
// to say its name. It all moves when the mode changes in sight, and only then.
Rectangle {
    id: modes

    required property var shell
    // [{ key, icon, label }], in order. The key is also that of its colours.
    property var options: []
    property string value: ""
    readonly property int current: options.findIndex(option => option.key === value)
    readonly property real folded: 50
    readonly property real open: width - 6 - folded * (options.length - 1)
    readonly property color ink: shell.themeOnSurface

    // The one that is drawn as chosen, what each had of the room of the name
    // when it became so, and how far it has come since: a change of width, as
    // when the limit of the charge shows up, moves nothing.
    property int at: -1
    property var was: []
    property real come: 1
    // Where the pill is, in options: it goes a little too far and comes back.
    property real spot: 0

    // 0 folded, 1 open.
    function share(index) {
        const goal = index === at ? 1 : 0
        return goal + ((was[index] ?? goal) - goal) * (1 - come)
    }
    function shareBefore(index) {
        let sum = 0
        for (let other = 0; other < index; other++)
            sum += share(other)
        return sum
    }

    // Simply there, with nothing moving.
    function settle() {
        moving.stop()
        burst.stop()
        at = current
        spot = Math.max(0, current)
        come = 1
    }
    function follow() {
        if (!settled || at < 0 || current < 0) {
            settle()
            return
        }
        if (current === at)
            return
        const shares = options.map((option, index) => share(index))
        moving.stop()
        was = shares
        come = 0
        at = current
        // Some 2 px too far, be it one place or two: the capsule leaves 3.
        sliding.easing.overshoot = Math.abs(at - spot) > 1.2 ? 0.75 : 1.05
        sliding.to = at
        moving.start()
        burst.play(options[at].key)
    }
    onCurrentChanged: follow()
    ParallelAnimation {
        id: moving
        NumberAnimation {
            id: sliding
            target: modes
            property: "spot"
            duration: 340
            easing.type: Easing.OutBack
        }
        NumberAnimation {
            target: modes
            property: "come"
            to: 1
            duration: 340
            easing.type: Easing.OutCubic
        }
    }

    // Nothing moves until it has been laid out, nor out of sight.
    property bool settled: false
    function arrive() {
        settled = visible
    }
    Component.onCompleted: {
        settle()
        Qt.callLater(arrive)
    }
    onVisibleChanged: {
        if (visible) {
            Qt.callLater(arrive)
        } else {
            settled = false
            watched.stop()
            settle()
        }
    }

    // Somebody has chosen here a moment ago: only then does the icon repeat its
    // gesture now and then.
    readonly property bool awake: watched.running
    Timer {
        id: watched
        interval: Tokens.time.parked
    }

    signal picked(string key)

    implicitHeight: 40
    radius: height / 2
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, 0.07)

    Rectangle {
        id: pill
        property color tone: Tokens.powerFill[modes.options[modes.at]?.key] ?? "transparent"
        Behavior on tone {
            enabled: modes.settled
            ColorAnimation { duration: Tokens.time.base }
        }

        x: 3 + modes.spot * modes.folded
        y: 3
        width: modes.open
        height: parent.height - 6
        radius: height / 2
        antialiasing: true
        visible: modes.at >= 0
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(pill.tone, 1.14) }
            GradientStop { position: 1; color: pill.tone }
        }

        // The light on its upper edge, gone before the round ends.
        Rectangle {
            x: pill.radius / 2
            y: 1
            width: parent.width - pill.radius
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.3; color: Qt.rgba(1, 1, 1, 0.3) }
                GradientStop { position: 0.7; color: Qt.rgba(1, 1, 1, 0.3) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        ModeBurst {
            id: burst
            anchors.fill: parent
        }
    }

    Repeater {
        model: modes.options.length
        delegate: Item {
            id: option
            required property int index
            readonly property var entry: modes.options[index]
            readonly property bool chosen: index === modes.at
            readonly property real share: modes.share(index)

            function pick() {
                if (!chosen)
                    watched.restart()
                modes.picked(entry.key)
            }

            x: 3 + index * modes.folded + (modes.open - modes.folded) * modes.shareBefore(index)
            width: modes.folded + (modes.open - modes.folded) * share
            height: modes.height
            clip: true

            Accessible.role: Accessible.RadioButton
            Accessible.name: entry.label
            Accessible.checked: chosen
            Accessible.onPressAction: option.pick()

            // What the chosen one does starts at its icon, wherever it is.
            Binding {
                when: option.chosen
                target: burst
                property: "axis"
                value: option.x + row.x + icon.width / 2 - pill.x
                restoreMode: Binding.RestoreNone
            }

            Rectangle {
                anchors.centerIn: parent
                width: 32
                height: width
                radius: width / 2
                antialiasing: true
                color: Tokens.power[option.entry.key]
                opacity: mouse.containsMouse && !option.chosen ? 0.16 : 0
                visible: opacity > 0
                Behavior on opacity {
                    enabled: modes.settled
                    NumberAnimation { duration: Tokens.time.quick }
                }
            }
            Row {
                id: row
                anchors.centerIn: parent
                scale: mouse.pressed ? 0.94 : 1
                Behavior on scale { NumberAnimation { duration: Tokens.time.quick } }
                ModeIcon {
                    id: icon
                    anchors.verticalCenter: parent.verticalCenter
                    name: option.entry.icon
                    size: 20
                    color: option.chosen ? "white"
                        : mouse.containsMouse ? Tokens.power[option.entry.key] : modes.shell.themeOnSurfaceVariant
                    chosen: option.chosen
                    hovered: mouse.containsMouse
                    awake: modes.awake
                    Behavior on color {
                        enabled: modes.settled
                        ColorAnimation { duration: Tokens.time.quick }
                    }
                }
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: option.share * (name.implicitWidth + 7)
                    height: name.implicitHeight
                    // One name is gone before the other can be read.
                    opacity: Math.max(0, 2 * option.share - 1)
                    Text {
                        id: name
                        x: 7
                        textFormat: Text.PlainText
                        text: option.entry.label
                        color: option.chosen ? "white" : modes.shell.themeOnSurface
                        font.family: modes.shell.uiFont
                        font.pixelSize: Tokens.text.label
                        font.weight: Font.DemiBold
                        Behavior on color {
                            enabled: modes.settled
                            ColorAnimation { duration: Tokens.time.quick }
                        }
                    }
                }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: option.pick()
            }
        }
    }
}
