import QtQuick
import Quickshell
import Quickshell.Wayland
import "tokens.js" as Tokens

// The two small pills that float beside the island: the countdown to its left
// and the notices to its right. They have a window of their own, so neither
// moves the island nor makes its window bigger, and a notice does not wait for
// a panel to close. It is on screen only while there is one of them.
//
// Both are born as a drop the size of an icon and unroll away from the island.
PanelWindow {
    id: satellites

    required property var shell
    // The island's window and its card.
    required property var host
    required property Item islandCard
    readonly property bool hovered: notice.open && notice.hovered

    // Beside the island, or in its place while it is away.
    property real beside: shell.shown || shell.reviving ? 1 : 0
    Behavior on beside { enabled: notice.presence > 0; NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }

    // Half of what the island takes. After the cut it is born small: they stay
    // where they were.
    readonly property real reach: Math.max(islandCard.width, shell.revivalWidth) / 2 + shell.satelliteGap
    readonly property real centre: width / 2 - host.width / 2 + islandCard.x + islandCard.width / 2
    function onPixel(place) { return Math.round(place * shell.qtScale) / shell.qtScale }
    // From the end of a pill to the end of the screen, at least.
    readonly property real margin: 16

    // As wide as the screen, so that it is centred as the island is.
    anchors { top: true }
    implicitWidth: screen ? screen.width : 1280   // qmllint disable missing-property
    implicitHeight: Math.ceil(shell.satelliteY + shell.satelliteHeight + 48)
    color: "transparent"
    visible: notice.open || notice.presence > 0 || timer.wanted || timer.presence > 0
    screen: host.screen
    // It never reserves room. Like the island: over the bar, or below it.
    exclusionMode: shell.barMode || shell.notch ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "earbud-island"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        item: notice.open ? notice : null
        // Also as it goes: a second click on its button is for nobody.
        Region { item: timer.presence > 0 ? timer : null }
    }

    // The blur reaches the screen before the pill drawn with it: while one
    // moves it keeps away from its ends.
    component Glass: Region {
        required property Satellite pill
        readonly property real inset: pill.presence === 1 && !pill.moving ? 1 : 8
        x: Math.ceil(pill.x + inset)
        y: Math.ceil(pill.y + 1)
        width: pill.presence > 0.3 ? Math.max(0, Math.floor(pill.width - 2 * inset)) : 0
        height: Math.max(0, Math.floor(pill.height - 2))
        radius: Math.floor(pill.height / 2 - 1)
    }
    BackgroundEffect.blurRegion: shell.glassBlur && !shell.notch && visible ? glass : null
    readonly property Region glassRegion: Glass {
        id: glass
        pill: notice
        Glass { pill: timer }
    }

    TimerPill {
        id: timer
        shell: satellites.shell
        x: satellites.onPixel(satellites.centre - satellites.reach) - width
        y: satellites.shell.satelliteY
    }

    NoticeBubble {
        id: notice
        shell: satellites.shell
        enabled: open
        // On a narrow screen it takes what a panel leaves: never its corner.
        room: Math.max(110, Math.min(440, satellites.width - satellites.margin
            - (satellites.beside > 0 ? satellites.centre + satellites.reach : satellites.margin)))
        x: {
            const alone = (satellites.width - width) / 2
            const next = Math.min(satellites.centre + satellites.reach, satellites.width - satellites.margin - wantedWidth)
            return satellites.onPixel(alone + (next - alone) * satellites.beside)
        }
        // Level with the island; alone or beside a panel, where that floats.
        y: satellites.shell.satelliteY + (satellites.shell.notch
            ? (Tokens.afloat - satellites.shell.satelliteY) * Math.max(1 - satellites.beside, 1 - satellites.shell.attached) : 0)
        // Its time stops when the pointer comes to it, or moves on it: one
        // that was already there is not reading.
        onHoveredChanged: satellites.shell.holdNotice(hovered && presence === 1)
        onPointerChanged: if (hovered && presence === 1) satellites.shell.holdNotice(true)
    }
}
