import QtQuick

// An element that two views share (the cover, the clock, each earbud, each
// workspace…). While the card morphs between them it is drawn here, moving
// from its place in one to its place in the other with the card's own spring;
// the views hide theirs meanwhile (`flying`). shell.slotFor() says where each
// place is.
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
    // Cover side, text size or earbud height, whichever the element has.
    property real size: 1
    property real corner: 0
    // Width and height of those that are not square, and where the ink is
    // inside them.
    property real spanX: 0
    property real spanY: 0
    property real inkX: 0
    property real inkY: 0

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
        const places = { slotX: "x", slotY: "y", size: "size", corner: "corner",
            spanX: "width", spanY: "height", inkX: "inkX", inkY: "inkY" }
        if (!flying) {
            const start = from === to ? null : shell.slotFor(kind, from)
            if (!start)
                return []
            for (const name in places)
                traveller[name] = start[places[name]] ?? 0
            flying = true
        }
        return Object.keys(places).filter(name => target[places[name]] !== undefined)
            .map(name => [traveller, name, target[places[name]]])
    }
}
