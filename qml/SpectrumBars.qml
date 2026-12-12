pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: spectrum

    property var levels: []
    property int barCount: 20
    property real maxHeight: 18
    property real minimumHeight: 3
    property real amplitudeScale: 0.17
    property real gap: 4
    property color primary: "#cabeff"
    property color secondary: "#c9c3dc"
    property color tertiary: "#edb8cc"

    function valueAt(index) {
        if (!levels || levels.length === 0 || barCount <= 0)
            return 0
        return Number(levels[Math.floor(index * levels.length / barCount)]) || 0
    }

    function mix(start, end, amount) {
        const t = Math.max(0, Math.min(1, amount))
        return Qt.rgba(
            start.r * (1 - t) + end.r * t,
            start.g * (1 - t) + end.g * t,
            start.b * (1 - t) + end.b * t,
            start.a * (1 - t) + end.a * t
        )
    }

    function barColor(index) {
        const t = barCount <= 1 ? 0.5 : index / (barCount - 1)
        return t < 0.5
            ? mix(primary, secondary, t * 2)
            : mix(secondary, tertiary, (t - 0.5) * 2)
    }

    Row {
        id: bars
        anchors.fill: parent
        spacing: spectrum.gap

        Repeater {
            model: spectrum.barCount
            delegate: Rectangle {
                id: bar
                required property int index
                readonly property color tone: spectrum.barColor(index)
                readonly property real energy: Math.max(0, Math.min(1,
                    (height - spectrum.minimumHeight) / Math.max(1, spectrum.maxHeight - spectrum.minimumHeight)))

                width: Math.max(1, (bars.width - (spectrum.barCount - 1) * bars.spacing) / spectrum.barCount)
                height: Math.max(spectrum.minimumHeight,
                    Math.min(spectrum.maxHeight, spectrum.valueAt(index) * spectrum.amplitudeScale))
                y: (bars.height - height) / 2
                radius: width / 2
                antialiasing: true
                // Quiet bars recede; loud ones brighten toward a lighter tip.
                opacity: 0.55 + 0.45 * energy
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.lighter(bar.tone, 1.18) }
                    GradientStop { position: 0.5; color: bar.tone }
                    GradientStop { position: 1.0; color: Qt.lighter(bar.tone, 1.18) }
                }
                // CAVA already smooths its frames: easing between them would
                // redraw at the screen's rate. Only settling to rest glides.
                Behavior on height {
                    enabled: spectrum.levels.length === 0
                    NumberAnimation { duration: 260; easing.type: Easing.OutQuad }
                }
            }
        }
    }
}
