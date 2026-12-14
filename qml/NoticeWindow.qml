import QtQuick
import Quickshell
import Quickshell.Wayland
import "tokens.js" as Tokens

// Where the notices show: a window of their own, so they neither take the
// island's place nor wait for a panel to close, and the island's stays small.
// It is on screen only while there is one. The bubble keeps to the right of
// the island as that grows and shrinks, and takes its place if it is away.
PanelWindow {
    id: notices

    required property var shell
    // The island's window and its card.
    required property var host
    required property Item islandCard
    readonly property bool open: shell.noticeTitle !== ""
    readonly property alias hovered: bubble.hovered

    // How far it has come down from the edge.
    property real presence: 0
    onOpenChanged: {
        arrival.stop()
        arrival.to = open ? 1 : 0
        arrival.duration = open ? 340 : 220
        arrival.easing.type = open ? Easing.OutCubic : Easing.InCubic
        arrival.start()
    }
    NumberAnimation { id: arrival; target: notices; property: "presence" }

    // Next to the island, or in its place.
    property real beside: shell.shown || shell.reviving ? 1 : 0
    Behavior on beside { enabled: notices.presence > 0; NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }

    // After the cut the island is born small: this stays where it was.
    readonly property real cardEnd: width / 2 - host.width / 2 + islandCard.x + islandCard.width / 2
        + Math.max(islandCard.width, shell.revivalWidth) / 2
    readonly property real gap: shell.noticeGap
    // From the end of a bubble to the end of the screen, at least.
    readonly property real margin: 16

    // As wide as the screen, so that it is centred as the island is.
    anchors { top: true }
    implicitWidth: screen ? screen.width : 1280   // qmllint disable missing-property
    implicitHeight: Math.ceil(shell.pillY + shell.compactHeight + 40)
    color: "transparent"
    visible: open || presence > 0
    screen: host.screen
    // It never reserves room. Like the island: over the bar, or below it.
    exclusionMode: shell.barMode || shell.notch ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "earbud-island"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: notices.open ? bubble : null }

    readonly property bool blurred: shell.glassBlur && !shell.notch && presence > 0.02
    BackgroundEffect.blurRegion: blurred ? glass : null
    readonly property Region glassRegion: Region {
        id: glass
        x: Math.ceil(bubble.x + 1)
        y: Math.ceil(bubble.y + 1)
        width: Math.max(0, Math.floor(bubble.width - 2))
        // The region reaches the screen before the bubble drawn with it.
        height: Math.max(0, Math.floor(bubble.height - 2 - (notices.open ? 12 * (1 - notices.presence) : 0)))
        radius: Math.floor(bubble.height / 2 - 1)
    }

    NoticeBubble {
        id: bubble
        shell: notices.shell
        enabled: notices.open
        // On a narrow screen it takes what a panel leaves: never its corner.
        room: Math.max(110, Math.min(440, notices.width - notices.margin
            - (notices.beside > 0 ? notices.cardEnd + notices.gap : notices.margin)))
        x: {
            const alone = (notices.width - width) / 2
            const next = Math.min(notices.cardEnd + notices.gap, notices.width - notices.margin - width)
            return Math.round((alone + (next - alone) * notices.beside) * notices.shell.qtScale) / notices.shell.qtScale
        }
        y: notices.shell.pillY - (1 - notices.presence) * (notices.shell.pillY + height + 30)
        opacity: notices.shell.notch ? 1 : Math.min(1, 2 * notices.presence)
        // Its time stops when the pointer comes to it, or moves on it: one
        // that was already there is not reading.
        onHoveredChanged: notices.shell.holdNotice(hovered && notices.presence === 1)
        onPointerChanged: if (hovered && notices.presence === 1) notices.shell.holdNotice(true)
    }
}
