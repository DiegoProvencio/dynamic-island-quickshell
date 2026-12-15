import QtQuick
import "tokens.js" as Tokens

// What is left of the countdown, as the colour that fills the plate it is in.
// Never narrower than it is tall, so its end stays round.
Rectangle {
    id: drain

    required property var shell
    // The pointer is on the plate, and presses it.
    property bool lit: false
    property bool pressed: false

    // Only a change that can be seen glides: a second is not one.
    property real share: 0
    readonly property real target: shell.timerFraction
    property bool ready: false
    onTargetChanged: {
        glide.stop()
        if (!ready || Math.abs(target - share) * parent.width < 2) {
            share = target
        } else {
            glide.to = target
            glide.start()
        }
    }
    Component.onCompleted: {
        share = target
        ready = true
    }
    NumberAnimation { id: glide; target: drain; property: "share"; duration: Tokens.time.page; easing.type: Easing.OutCubic }

    width: height + (parent.width - height) * share
    height: parent.height
    radius: height / 2
    antialiasing: true
    color: shell.toneFor(Tokens.tone.orange)
    opacity: (shell.timerPaused ? 0.16 : 0.32) + (pressed ? 0.14 : lit ? 0.08 : 0)
    Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
}
