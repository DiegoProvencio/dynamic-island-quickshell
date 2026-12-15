pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "tokens.js" as Tokens

// Where the notices come out: cards at the top right corner, below the bar, as
// any notification. A window of its own, on screen only while there is one.
PanelWindow {
    id: corner

    required property var shell
    // The island's window.
    required property var host

    readonly property NoticesController notices: shell.notices
    readonly property int count: notices.shown.length
    readonly property bool moving: coming.running || going.running || closing.running
    readonly property real cardWidth: Math.min(Tokens.notice.width, (screen ? screen.width : 1280) - 2 * Tokens.notice.apart)   // qmllint disable missing-property
    readonly property real pitch: Tokens.notice.height + Tokens.notice.gap
    // Of so many cards.
    function tall(cards) { return Math.max(0, cards * pitch - Tokens.notice.gap) }

    anchors { top: true; right: true }
    // Room for the shadows too: above, over the bar.
    margins { top: -Tokens.notice.apart }   // qmllint disable missing-property
    implicitWidth: cardWidth + Tokens.notice.apart + Tokens.notice.shade
    implicitHeight: 2 * Tokens.notice.apart + tall(3) + Tokens.notice.shade
    color: "transparent"
    visible: open
    // The last card needs the window for as long as it takes to leave.
    property bool open: false
    onCountChanged: {
        if (count > 0) {
            emptied.stop()
            open = true
        } else {
            emptied.restart()
        }
    }
    Component.onCompleted: open = count > 0
    Timer { id: emptied; interval: 2 * Tokens.time.base; onTriggered: corner.open = false }
    screen: host.screen
    // Below what others reserve, and it reserves nothing.
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "earbud-island"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        x: cards.x
        y: cards.y
        width: corner.cardWidth
        height: corner.tall(corner.count)
    }

    // The blur reaches the screen before the cards drawn with it: it waits for
    // them to be still.
    BackgroundEffect.blurRegion: shell.glassBlur && visible && !moving ? glass : null
    readonly property Region glassRegion: Region {
        id: glass
        Region { x: cards.x + 1; y: cards.y + 1; width: corner.cardWidth - 2; height: corner.count > 0 ? Tokens.notice.height - 2 : 0; radius: Tokens.notice.radius }
        Region { x: cards.x + 1; y: cards.y + 1 + corner.pitch; width: corner.cardWidth - 2; height: corner.count > 1 ? Tokens.notice.height - 2 : 0; radius: Tokens.notice.radius }
        Region { x: cards.x + 1; y: cards.y + 1 + 2 * corner.pitch; width: corner.cardWidth - 2; height: corner.count > 2 ? Tokens.notice.height - 2 : 0; radius: Tokens.notice.radius }
    }

    // How many cards have the pointer on them. Counted by the cards, as one may
    // go from under it.
    property int touched: 0
    // One left there holds nothing. Nor does one that went while the window was
    // closed, of which no news came.
    property bool awake: false
    Timer { id: parking; interval: Tokens.time.parked; onTriggered: corner.awake = false }
    Binding { target: corner.notices; property: "held"; value: corner.touched > 0 && corner.awake }

    ListView {
        id: cards
        x: Tokens.notice.shade
        y: 2 * Tokens.notice.apart
        width: corner.cardWidth
        height: corner.tall(3)
        interactive: false
        spacing: Tokens.notice.gap
        // Only the ids: a notice brought up to date keeps its card.
        model: ScriptModel { values: corner.notices.shown.map(notice => notice.id) }
        delegate: NoticeCard {
            required property int modelData
            width: corner.cardWidth
            shell: corner.shell
            found: corner.notices.find(modelData)
            onTouchedChanged: corner.touched += touched ? 1 : -1
            onStirred: {
                corner.awake = true
                parking.restart()
            }
            Component.onDestruction: if (touched) corner.touched -= 1
        }

        // From beyond the edge of the screen, and back there.
        readonly property real away: width + Tokens.notice.apart
        populate: coming
        add: Transition {
            id: coming
            SequentialAnimation {
                PropertyAction { property: "opacity"; value: 0 }
                // One that waited lets the others move up first.
                PauseAnimation { duration: corner.notices.refilling ? Tokens.time.appear : 0 }
                ParallelAnimation {
                    NumberAnimation { property: "x"; from: cards.away; to: 0; duration: Tokens.time.appear; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "opacity"; to: 1; duration: Tokens.time.appear; easing.type: Easing.OutCubic }
                }
            }
        }
        remove: Transition {
            id: going
            NumberAnimation { property: "x"; to: cards.away; duration: Tokens.time.base; easing.type: Easing.InCubic }
            NumberAnimation { property: "opacity"; to: 0; duration: Tokens.time.base; easing.type: Easing.InCubic }
        }
        // Once the one that goes is out of the way. It may catch one that was
        // still coming.
        displaced: Transition {
            id: closing
            NumberAnimation { property: "x"; to: 0; duration: Tokens.time.appear; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; to: 1; duration: Tokens.time.appear }
            SequentialAnimation {
                PauseAnimation { duration: Tokens.time.quick }
                NumberAnimation { property: "y"; duration: Tokens.time.appear; easing.type: Easing.OutCubic }
            }
        }
    }
}
