import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// An earbud in its panel: beside the case, or in it. When it is seen going in
// or out it travels: over the case, then down into its well. Goes inside the
// CaseArt `box`, whose coordinates it uses.
Item {
    id: bud

    required property var shell
    required property CaseArt box
    // "left" or "right".
    required property string part
    // Milliseconds it lets the other one go first.
    property int wait: 0

    readonly property var entry: part === "left" ? shell.buds.left : shell.buds.right
    readonly property var place: shell.earbudPlace(part, "details")
    readonly property int side: part === "left" ? -1 : 1
    readonly property bool stowed: entry.place === "case"
    // Laid down somewhere: neither worn nor put away.
    readonly property bool idle: entry.place === "out"
    readonly property bool moving: travel.running

    // 0 beside the case, 1 in its well.
    property real docked: 0
    readonly property var path: Logic.dockPath(docked)

    onStowedChanged: {
        travel.stop()
        const there = stowed ? 1 : 0
        if (docked === there)
            return
        if (shell.buds.live && !shell.budsFlying) {
            // Set here: bindings on `stowed` may not have caught up yet. The
            // lid goes first.
            hold.duration = (box.lid < 0.5 ? 240 : 0) + wait
            trip.to = there
            travel.start()
            return
        }
        // It was already so before anyone was looking: no trip to show.
        docked = there
        appear.restart()
    }
    Component.onCompleted: docked = stowed ? 1 : 0
    NumberAnimation { id: appear; target: bud; property: "opacity"; from: 0; to: 1; duration: Tokens.time.enter }
    SequentialAnimation {
        id: travel
        PauseAnimation { id: hold }
        NumberAnimation { id: trip; target: bud; property: "docked"; duration: 820 }
    }

    // Where it is gone from.
    EarbudArt {
        shell: bud.shell
        part: bud.part
        height: bud.place.size
        x: bud.place.x - bud.box.x
        y: bud.place.y - bud.box.y - height / 2
        visible: bud.docked > 0
        opacity: 0.4 * bud.docked
    }

    // Below the rim the case hides it.
    Item {
        x: -bud.box.x
        y: -bud.box.y
        width: bud.box.parent.width
        height: bud.box.y + bud.box.rim
        clip: bud.path.down > 0

        EarbudArt {
            id: art
            readonly property real seatX: bud.box.x + bud.box.width / 2 + 24 * bud.side - width / 2
            readonly property real homeY: bud.place.y - height / 2
            // Just over the rim, and with only its head out.
            readonly property real overY: parent.height - height
            readonly property real seatY: parent.height - height * 0.38

            shell: bud.shell
            part: bud.part
            level: bud.entry.level
            charging: bud.entry.charging
            lit: bud.docked === 0
            height: bud.place.size
            visible: !bud.shell.budFlying(bud.part)
            x: bud.place.x + (seatX - bud.place.x) * bud.path.across
            y: homeY + (overY - homeY) * bud.path.raised + (seatY - overY) * bud.path.down + 4 * resting
            transformOrigin: Item.Bottom
            // Leans into the turn on its way; lies a little when put down.
            property real resting: bud.idle && !bud.shell.budsFlying ? 1 : 0
            rotation: bud.side * (10 * resting - 12 * Math.sin(Math.PI * bud.path.across))
            opacity: 1 - 0.45 * resting
            Behavior on resting { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
        }
    }
}
