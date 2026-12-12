pragma ComponentBehavior: Bound

import QtQuick

// Waybar's "hyprland/workspaces#kanji" look: kanji labels in the outline
// colour, the focused one on a primary_fixed pill. Unlike Waybar the pill is a
// single highlight that slides between workspaces. Sizes are Waybar's
// (33 px active, 27 px idle, 25 px tall) times `shell.wb`.
Item {
    id: row
    // The EarbudIsland root: wb, workspaceIds, workspaceId, colours, actions.
    required property var shell

    readonly property real unit: shell.wb
    readonly property var ids: shell.workspaceIds
    // A special workspace (Super+A) gets no slot of its own: the highlight
    // stays on the workspace underneath, turns tertiary (pink) with a
    // breathing halo, and the other labels dim, so it reads as "something is
    // open on top of this workspace". Clicking it closes the special one.
    readonly property bool special: shell.specialOpen
    readonly property int slotCount: ids.length
    readonly property int currentIndex: ids.indexOf(shell.workspaceId)
    readonly property var bounce: [0.55, -0.68, 0.48, 1.682, 1, 1]   // Waybar's transition

    function slotX(index) {
        return (index * 27 + (currentIndex >= 0 && index > currentIndex ? 6 : 0)) * unit
    }
    function slotWidth(index) {
        return (index === currentIndex ? 33 : 27) * unit
    }

    implicitWidth: (27 * slotCount + (currentIndex >= 0 ? 6 : 0)) * unit
    implicitHeight: 25 * unit
    width: implicitWidth
    height: implicitHeight
    // On their way to their tiles, or back (see TravellingTile).
    visible: !shell.workspacesFlying

    Rectangle {
        id: highlight
        visible: row.currentIndex >= 0
        x: row.slotX(row.currentIndex)
        width: 33 * row.unit
        height: row.height
        radius: 9 * row.unit
        antialiasing: true
        color: row.special ? row.shell.specialAccent : row.shell.waybarActive
        Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: row.bounce } }
        Behavior on color { ColorAnimation { duration: 250 } }
    }

    // Halo around the highlight while a special workspace is open.
    Rectangle {
        id: specialHalo
        x: highlight.x - 3 * row.unit
        y: -3 * row.unit
        width: highlight.width + 6 * row.unit
        height: row.height + 6 * row.unit
        radius: 12 * row.unit
        antialiasing: true
        color: "transparent"
        border.width: 1.5
        border.color: row.shell.specialAccent
        visible: highlight.visible && (row.special || opacity > 0)
        opacity: row.special ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        // Breathes when the special workspace opens, then rests: it can stay
        // open for hours, and breathing redraws the island at the screen's rate.
        SequentialAnimation on border.color {
            running: row.special && specialHalo.visible
            loops: 3
            ColorAnimation { to: Qt.rgba(row.shell.specialAccent.r, row.shell.specialAccent.g, row.shell.specialAccent.b, 0.35); duration: 900; easing.type: Easing.InOutSine }
            ColorAnimation { to: row.shell.specialAccent; duration: 900; easing.type: Easing.InOutSine }
        }
    }

    // The model is a count, not the ids array: the array is rebuilt on every
    // switch, and a new model would recreate the delegates and skip their
    // animations. Delegates read their id from row.ids instead.
    Repeater {
        model: row.slotCount
        delegate: Item {
            id: slot
            required property int index
            readonly property int workspace: row.ids[index] ?? 0
            readonly property bool current: index === row.currentIndex
            x: row.slotX(index)
            width: row.slotWidth(index)
            height: row.height
            opacity: row.special && !slot.current ? 0.5 : 1
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: row.bounce } }
            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: row.bounce } }

            // A MouseArea (not a TapHandler) so the click does not also reach
            // the card's own MouseArea, which would open the control panel.
            MouseArea {
                id: slotHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // The workspace under an open special one closes it.
                onClicked: row.special && slot.current
                    ? row.shell.toggleSpecial()
                    : row.shell.focusWorkspace(slot.workspace)
            }

            Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: row.shell.workspaceLabel(slot.workspace)
                color: slot.current ? (row.special ? row.shell.specialAccentText : row.shell.waybarActiveText)
                    : slotHover.containsMouse ? row.shell.waybarPrimary : row.shell.waybarOutline
                Behavior on color { ColorAnimation { duration: 200 } }
                font.family: "Noto Sans CJK JP"
                font.pixelSize: Math.round(13 * row.unit)
                font.weight: Font.Bold
            }
        }
    }
}
