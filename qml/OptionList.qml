import Quickshell
import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The scrolling rows of a control centre page. They fade in and slide to their
// new place, but keep their order while the pointer is among them: a scan
// never moves a row from under a click.
ListView {
    id: list

    property var entries: []
    property var steady: []
    onEntriesChanged: steady = pointer.hovered ? Logic.keepOrder(steady, entries) : entries

    anchors.bottomMargin: 8
    bottomMargin: Tokens.space.panel - 8
    clip: true
    spacing: 2
    boundsBehavior: Flickable.StopAtBounds
    // Keeps the rows, and the text being typed, when the order changes.
    model: ScriptModel { values: list.steady }

    HoverHandler { id: pointer; onHoveredChanged: if (!hovered) list.steady = list.entries }

    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Tokens.time.enter } }
    remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Tokens.time.out } }
    move: Transition { NumberAnimation { property: "y"; duration: Tokens.time.enter; easing.type: Easing.OutCubic } }
    // A row moved aside while it was still fading in ends that too.
    displaced: Transition {
        NumberAnimation { property: "y"; duration: Tokens.time.enter; easing.type: Easing.OutCubic }
        NumberAnimation { property: "opacity"; to: 1; duration: Tokens.time.enter }
    }
}
