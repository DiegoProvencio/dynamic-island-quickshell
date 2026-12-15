import QtQuick
import Quickshell
import Quickshell.Wayland
import "tokens.js" as Tokens

// Where the countdown floats, to the left of the island. A window of its own,
// so it neither moves the island nor makes its window bigger, and is on screen
// only while there is a countdown.
PanelWindow {
    id: place

    required property var shell
    // The island's window and its card.
    required property var host
    required property Item islandCard

    // Half of what the island takes. After the cut it is born small: the pill
    // stays where it was.
    readonly property real reach: Math.max(islandCard.width, shell.revivalWidth) / 2 + shell.timerGap
    readonly property real centre: width / 2 - host.width / 2 + islandCard.x + islandCard.width / 2

    // As wide as the screen, so that it is centred as the island is.
    anchors { top: true }
    implicitWidth: screen ? screen.width : 1280   // qmllint disable missing-property
    // Room for its shadow too.
    implicitHeight: Math.ceil(shell.timerY + timer.openHeight + 48)
    color: "transparent"
    visible: timer.wanted || timer.presence > 0
    screen: host.screen
    // It never reserves room. Like the island: over the bar, or below it.
    exclusionMode: shell.barMode || shell.notch ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "earbud-island"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Also as it goes: a second click on its button is for nobody.
    mask: Region { item: timer.presence > 0 ? timer : null }

    // The blur reaches the screen before the pill drawn with it: while that
    // moves it keeps away from its ends.
    BackgroundEffect.blurRegion: shell.glassBlur && !shell.notch && visible ? glass : null
    readonly property Region glassRegion: Region {
        id: glass
        readonly property real inset: timer.presence === 1 && !timer.moving ? 1 : 8
        x: Math.ceil(timer.x + inset)
        y: Math.ceil(timer.y + 1)
        width: timer.presence > 0.3 ? Math.max(0, Math.floor(timer.width - 2 * inset)) : 0
        height: Math.max(0, Math.floor(timer.height - 1 - inset))
        radius: Math.floor(timer.height / 2 - 1)
    }

    TimerPill {
        id: timer
        shell: place.shell
        x: Math.round((place.centre - place.reach) * shell.qtScale) / shell.qtScale - width
        y: place.shell.timerY
    }
}
