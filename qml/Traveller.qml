import QtQuick

// An element that two views share (the cover, the clock). While the
// card morphs between them it is drawn here, moving from its place in one to
// its place in the other with the card's own spring; the views hide theirs
// meanwhile (`flying`). shell.slotFor() says where each place is.
//
// `slotX` is the distance from the card's centre line to the left edge: the
// card is centred, so the element keeps pace with the edges it is next to.
Item {
    id: traveller

    required property var shell
    required property string kind

    property bool flying: false
    property real slotX: 0
    // Vertical centre, from the card's top.
    property real slotY: 0
    property real size: 1
    property real corner: 0

    x: parent.width / 2 + slotX
    y: slotY - height / 2
    visible: flying

    // Starts (or redirects) the flight from view `from` to view `to`.
    // Returns the moves for SpringMorph.go(), none if it does not travel.
    function depart(from, to) {
        const target = shell.slotFor(kind, to)
        if (!target) {
            flying = false
            return []
        }
        if (!flying) {
            const start = from === to ? null : shell.slotFor(kind, from)
            if (!start)
                return []
            slotX = start.x
            slotY = start.y
            size = start.size
            corner = start.corner || 0
            flying = true
        }
        return [[traveller, "slotX", target.x], [traveller, "slotY", target.y],
            [traveller, "size", target.size], [traveller, "corner", target.corner || 0]]
    }
}
