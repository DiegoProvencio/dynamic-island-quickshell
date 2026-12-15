import QtQuick
import "tokens.js" as Tokens

// Host for one large panel. The content only exists while it can be seen.
ModeView {
    id: view

    property Component content
    // What travels out of it still shows it: it waits (see TravellingTile).
    property bool held: false

    // Grows and shrinks with the card, as one surface: at its full size it
    // would be seen cut at the sides until the card reached it.
    scale: parent ? Math.min(1, parent.width / width) : 1
    transformOrigin: Item.Top

    // The content's rows follow shell.unfold into place (see Rise). It is shared
    // with the panel that goes, that is nearly gone when it starts again.
    onActiveContentChanged: {
        if (activeContent)
            unfold.restart()
        else
            unfold.stop()
    }
    SequentialAnimation {
        id: unfold
        PauseAnimation { duration: Tokens.time.handover }
        ScriptAction { script: view.shell.unfold = 0 }
        NumberAnimation {
            target: view.shell; property: "unfold"
            to: 1; duration: Tokens.time.unfold; easing.type: Easing.OutQuint
        }
    }

    Loader {
        anchors.fill: parent
        active: view.visible || view.held
        sourceComponent: view.content
    }
}
