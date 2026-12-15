pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// A short text of figures, such as the time: those that change roll up and the
// others stay. At rest it is one plain Text, in the same place as any other.
Item {
    id: rolling

    property string text: ""
    property alias font: label.font
    property alias color: label.color
    // False changes it at once.
    property bool rolls: true

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    // What it said before, and how far it is from that (0) to `text` (1).
    property string past: ""
    property string present: ""
    property real turn: 1
    // Stretches of the text, as { x, width, order }: the changed ones, with
    // their turn counted from the right, and the rest (-1).
    property var stretches: []

    onTextChanged: {
        // A second that goes by while they roll does not cut them short.
        if (!rolls && spin.running && text.length === present.length) {
            present = text
            return
        }
        past = present
        present = text
        spin.stop()
        turn = 1
        if (past === "" || !rolls || !visible)
            return
        stretches = cut()
        turn = 0
        spin.start()
    }

    function cut() {
        // One figure more or less moves the others: all of it changes.
        if (past.length !== present.length)
            return [{ x: 0, width: Math.max(metrics.advanceWidth(past), metrics.advanceWidth(present)), order: 0 }]
        const parts = []
        for (let start = 0, end; start < present.length; start = end) {
            const same = past[start] === present[start]
            end = start + 1
            while (same && end < present.length && past[end] === present[end])
                end += 1
            const x = metrics.advanceWidth(present.slice(0, start))
            parts.push({ x: x, width: metrics.advanceWidth(present.slice(0, end)) - x, order: same ? -1 : 0 })
        }
        let order = 0
        for (let k = parts.length - 1; k >= 0; k--) {
            if (parts[k].order === 0)
                parts[k].order = order++
        }
        return parts
    }

    NumberAnimation { id: spin; target: rolling; property: "turn"; to: 1; duration: Tokens.time.roll }
    FontMetrics { id: metrics; font: label.font }

    Text {
        id: label
        textFormat: Text.PlainText
        text: rolling.text
        visible: rolling.turn === 1
    }
    // Each stretch is a window on the whole text, not letters of its own: the
    // font shapes some by their neighbours, as the colon between two figures.
    Repeater {
        model: rolling.turn < 1 ? rolling.stretches : []
        delegate: Item {
            id: stretch
            required property var modelData
            readonly property bool changes: modelData.order >= 0
            // The one on the right goes first.
            readonly property real progress: {
                const late = Math.min(0.4, 0.15 * modelData.order)
                const part = Math.max(0, Math.min(1, (rolling.turn - late) / 0.6))
                return changes ? 1 - Math.pow(1 - part, 3) : 1
            }
            x: modelData.x
            width: modelData.width
            height: label.implicitHeight
            clip: true

            Text {
                x: -stretch.x
                y: (1 - stretch.progress) * parent.height * 0.7
                textFormat: Text.PlainText
                text: rolling.present
                font: label.font
                color: label.color
                opacity: stretch.progress
            }
            Text {
                visible: stretch.changes
                x: -stretch.x
                y: -stretch.progress * parent.height * 0.7
                textFormat: Text.PlainText
                text: rolling.past
                font: label.font
                color: label.color
                opacity: 1 - stretch.progress
            }
        }
    }
}
