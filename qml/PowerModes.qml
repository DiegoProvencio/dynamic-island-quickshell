pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// How hard the laptop works: an icon for each mode, and the chosen one opens
// to say its name.
Rectangle {
    id: modes

    required property var shell
    // [{ key, icon, label, accent }], in order; an accent may be missing.
    property var options: []
    property string value: ""
    readonly property int current: options.findIndex(option => option.key === value)
    readonly property real folded: 50
    readonly property real open: width - 6 - folded * (options.length - 1)
    readonly property color ink: shell.themeOnSurface

    // Nothing moves until it has been laid out.
    property bool settled: false
    Component.onCompleted: Qt.callLater(() => settled = true)

    // Somebody has chosen, or pointed at one, a moment ago: the icons move only
    // for who may be looking.
    readonly property bool awake: watched.running
    Timer {
        id: watched
        interval: Tokens.time.parked
        running: true
    }

    signal picked(string key)

    implicitHeight: 40
    radius: height / 2
    antialiasing: true
    color: Qt.rgba(ink.r, ink.g, ink.b, 0.07)

    Rectangle {
        readonly property var tone: modes.options[modes.current]?.accent
        x: 3 + Math.max(0, modes.current) * modes.folded
        y: 3
        width: modes.open
        height: parent.height - 6
        radius: height / 2
        antialiasing: true
        visible: modes.current >= 0
        color: tone ? Qt.alpha(tone, 0.6) : Qt.rgba(modes.ink.r, modes.ink.g, modes.ink.b, 0.17)
        Behavior on x { enabled: modes.settled; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Tokens.time.base } }
    }

    Repeater {
        model: modes.options.length
        delegate: Item {
            id: option
            required property int index
            readonly property var entry: modes.options[index]
            readonly property bool chosen: index === modes.current

            x: 3 + index * modes.folded + (modes.current >= 0 && index > modes.current ? modes.open - modes.folded : 0)
            width: chosen ? modes.open : modes.folded
            height: modes.height
            clip: true
            Behavior on x { enabled: modes.settled; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Behavior on width { enabled: modes.settled; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            Accessible.role: Accessible.RadioButton
            Accessible.name: entry.label
            Accessible.checked: chosen
            Accessible.onPressAction: modes.picked(entry.key)

            Row {
                anchors.centerIn: parent
                scale: mouse.pressed ? 0.94 : 1
                Behavior on scale { NumberAnimation { duration: Tokens.time.quick } }
                ModeIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: option.entry.icon
                    size: 18
                    color: option.chosen || mouse.containsMouse ? modes.shell.themeOnSurface : modes.shell.themeOnSurfaceVariant
                    chosen: option.chosen
                    hovered: mouse.containsMouse
                    awake: modes.awake
                }
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: option.chosen ? name.implicitWidth + 7 : 0
                    height: name.implicitHeight
                    // One name is gone before the other can be read.
                    opacity: Math.max(0, 2 * width / (name.implicitWidth + 7) - 1)
                    Behavior on width { enabled: modes.settled; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Text {
                        id: name
                        x: 7
                        textFormat: Text.PlainText
                        text: option.entry.label
                        color: modes.shell.themeOnSurface
                        font.family: modes.shell.uiFont
                        font.pixelSize: Tokens.text.label
                        font.weight: Font.DemiBold
                    }
                }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: watched.restart()
                onClicked: {
                    watched.restart()
                    modes.picked(option.entry.key)
                }
            }
        }
    }
}
