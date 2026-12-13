import QtQuick

// The charge of a pair of earbuds in a ring cut in two: the left half is the
// left one, the right half the right one, each filling up from below. A device
// with a single reading gets a whole ring. What it is, or a bolt while it
// charges, goes in the middle.
Item {
    id: ring

    required property var shell
    property string icon: "headphones"
    // { level, charging } of each half; `first` alone when it is not `split`.
    property var first: ({ level: -1, charging: false })
    property var second: first
    property bool split: true
    property real thickness: 3
    // 0 to 1: how much of their charge they show, to fill up from empty.
    property real filled: 1
    // Only what goes in the middle.
    property bool bare: false

    readonly property bool charging: first.charging || split && second.charging

    implicitWidth: 24
    height: width

    ChargeArc {
        anchors.fill: parent
        visible: !ring.bare
        side: ring.split ? -1 : 0
        gap: 17
        thickness: ring.thickness
        filled: ring.filled
        level: ring.first.level
        tint: ring.shell.chargeColorFor(ring.first.level, ring.first.charging)
    }
    ChargeArc {
        anchors.fill: parent
        visible: ring.split && !ring.bare
        side: 1
        gap: 17
        thickness: ring.thickness
        filled: ring.filled
        level: ring.second.level
        tint: ring.shell.chargeColorFor(ring.second.level, ring.second.charging)
    }
    IslandIcon {
        anchors.centerIn: parent
        // Upright while the ring leans into the blade.
        rotation: -ring.rotation
        name: ring.charging ? "bolt" : ring.icon
        size: ring.width * 0.5
        color: ring.charging ? ring.shell.chargeColorFor(100, true) : ring.shell.themeOnSurface
    }
}
