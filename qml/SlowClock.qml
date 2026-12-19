import QtQuick

// The slow clock of the control centre, for one of those that follow it
// (EarbudIsland.slowFrame): it runs only while some of them want it.
Item {
    id: clock

    required property var shell
    property bool wanted: false
    property bool counted: false

    signal ticked(real seconds)

    function count(on) {
        if (counted === on)
            return
        counted = on
        shell.slowFollowers += on ? 1 : -1
    }
    onWantedChanged: count(wanted)
    Component.onCompleted: count(wanted)
    Component.onDestruction: count(false)

    Connections {
        target: clock.shell
        enabled: clock.counted
        function onSlowFrame(seconds) { clock.ticked(seconds) }
    }
}
