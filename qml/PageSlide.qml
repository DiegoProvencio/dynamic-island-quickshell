import QtQuick
import "tokens.js" as Tokens

// How a panel goes from its main page to another and back. One leaves before
// the other can be read, both sliding the same way and no further than the
// margin, where the card would cut them. From one page to another, the first
// leaves by where it came.
QtObject {
    id: slide

    // The page asked for, "" for the main one.
    required property string page
    // The page on screen, kept while it slides out.
    property string shown: ""
    // While set, a page is there at once: it opens with its panel.
    property bool still: false

    // 0: main page, 1: `shown`. Neither can be seen at `middle`.
    property real depth: 0
    readonly property real middle: 0.46
    readonly property real gone: Math.min(1, depth / middle)
    readonly property real come: Math.max(0, (depth - middle) / (1 - middle))
    readonly property real mainX: -Tokens.space.panel * gone
    readonly property real pageX: Tokens.space.panel * (1 - come)
    // Not before it has arrived: the second click of a double one would land
    // on a row that was not there for the first.
    readonly property bool arrived: page !== "" && page === shown && depth === 1

    onPageChanged: follow()
    Component.onCompleted: {
        shown = page
        depth = page !== "" ? 1 : 0
    }

    function follow() {
        motion.stop()
        const swaps = page !== "" && page !== shown && depth > middle && !still
        if (page !== "" && !swaps)
            shown = page
        if (still) {
            depth = page !== "" ? 1 : 0
            return
        }
        leave.to = swaps ? middle : depth
        leave.duration = swaps ? Tokens.time.out : 0
        arrive.to = page !== "" ? 1 : 0
        arrive.duration = swaps ? Tokens.time.enter : Tokens.time.out + Tokens.time.enter
        motion.start()
    }

    readonly property SequentialAnimation motion: SequentialAnimation {
        NumberAnimation { id: leave; target: slide; property: "depth"; easing.type: Easing.InSine }
        ScriptAction { script: if (slide.page !== "") slide.shown = slide.page }
        NumberAnimation { id: arrive; target: slide; property: "depth"; easing.type: Easing.OutSine }
    }
}
