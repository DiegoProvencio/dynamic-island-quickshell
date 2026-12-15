import QtQuick
import "tokens.js" as Tokens

// A text that, when its value changes, leaves with a short fade and slide and
// the new one comes in. It is a plain `Text`: at rest it sits exactly where one
// would, so it can stand in for one. `dim` is the opacity for whoever uses it
// (a traveller hides it), as `opacity` belongs to the swap.
Text {
    id: swapText

    property string value: ""
    property real dim: 1
    // How visible the swap leaves it.
    property real fade: 1

    // The first value is not a change: nothing animates as a panel opens.
    property bool ready: false
    textFormat: Text.PlainText
    opacity: dim * fade
    transform: Translate { id: shift }

    Component.onCompleted: {
        text = value
        ready = true
    }
    // Interrupted, it leaves from where it is, so nothing jumps.
    onValueChanged: {
        if (ready)
            swap.restart()
    }

    SequentialAnimation {
        id: swap
        ParallelAnimation {
            NumberAnimation { target: swapText; property: "fade"; to: 0; duration: Tokens.time.out; easing.type: Easing.OutQuad }
            NumberAnimation { target: shift; property: "y"; to: Tokens.motion.slide.out; duration: Tokens.time.out; easing.type: Easing.OutQuad }
        }
        ScriptAction { script: swapText.text = swapText.value }
        ParallelAnimation {
            NumberAnimation { target: swapText; property: "fade"; to: 1; duration: Tokens.time.enter; easing.type: Easing.OutCubic }
            NumberAnimation { target: shift; property: "y"; from: Tokens.motion.slide.come; to: 0; duration: Tokens.time.enter; easing.type: Easing.OutCubic }
        }
    }
}
