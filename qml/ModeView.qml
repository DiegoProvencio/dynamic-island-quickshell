import QtQuick
import "tokens.js" as Tokens

// Base of the island's views: shown while `shell.mode` is `modeName`. It is
// laid out at its own final size (shell.viewSizes), centred at the top of the
// card, so it never re-flows while the card morphs around it. The
// old view leaves before the new one enters: they are never both readable.
Item {
    id: modeView

    // The EarbudIsland root: state, colours and actions.
    required property var shell
    property string modeName
    readonly property bool activeContent: shell.mode === modeName
    // How far it has come: 0 (gone) to 1 (fully there).
    property real presence: 0

    // After a view swipe the views slide a little the way the fingers went.
    readonly property real drift: (1 - presence) * 20 * shell.viewTravel * (activeContent ? 1 : -1)

    // Where the card's left edge is, from this view's: not 0 while it morphs.
    // What rests by that edge follows it instead of waiting outside.
    readonly property real edge: parent ? (width - parent.width) / 2 : 0

    x: ((parent ? parent.width : width) - width) / 2 + drift
    width: shell.viewSizes[modeName].width
    height: shell.viewSizes[modeName].height
    visible: activeContent || presence > 0
    enabled: activeContent
    opacity: presence

    function settle() {
        transition.stop()
        hold.duration = activeContent && presence < 0.5 ? Tokens.time.handover : 0
        fade.to = activeContent ? 1 : 0
        fade.duration = activeContent ? Tokens.time.enter : Tokens.time.out
        transition.start()
    }
    onActiveContentChanged: settle()

    // The island leaves with what it was showing: no other view comes in
    // behind it, only to be seen for a moment in the closing card.
    readonly property bool away: !shell.shown
    onAwayChanged: {
        if (!activeContent)
            return
        if (!away) {
            settle()
        } else if (presence < 0.5) {
            transition.stop()
            presence = 0
        }
    }
    Component.onCompleted: presence = activeContent ? 1 : 0

    SequentialAnimation {
        id: transition
        PauseAnimation { id: hold }
        NumberAnimation { id: fade; target: modeView; property: "presence"; easing.type: Easing.OutCubic }
    }
}
