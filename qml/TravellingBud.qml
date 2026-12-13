import QtQuick
import "tokens.js" as Tokens

// One earbud between the pill, where it is half of the charge ring, and its
// panel, where it is drawn whole: the half grows into the earbud, and the
// other way round. `slotX` is its centre here, as what it is has no one width.
Traveller {
    id: bud

    // "left" or "right".
    required property string part

    readonly property var entry: part === "left" ? shell.buds.left : shell.buds.right
    readonly property int side: part === "left" ? -1 : 1
    // 0 the half ring, 1 the earbud.
    readonly property real formed: Math.max(0, Math.min(1, (size - shell.musicCoverSize) / (Tokens.earbuds.bud - shell.musicCoverSize)))
    // Laid down somewhere it lies a little, as in the panel (see DockingBud).
    readonly property bool idle: entry.place === "out"

    x: parent.width / 2 + slotX
    height: size

    ChargeArc {
        width: bud.shell.musicCoverSize
        height: width
        anchors.centerIn: parent
        side: bud.side
        gap: 17
        thickness: 3
        filled: 1
        level: bud.entry.level
        tint: bud.shell.chargeColorFor(bud.entry.level, bud.entry.charging)
        scale: 1 + bud.formed
        opacity: Math.max(0, 1 - bud.formed / 0.4)
    }
    EarbudArt {
        shell: bud.shell
        part: bud.part
        level: bud.entry.level
        charging: bud.entry.charging
        height: bud.size
        x: -width / 2
        transformOrigin: Item.Bottom
        rotation: bud.idle ? 10 * bud.side * bud.formed : 0
        opacity: Math.min(1, bud.formed / 0.4) * (bud.idle ? 0.55 : 1)
    }
}
