import QtQuick
import "tokens.js" as Tokens

// The colour of a round button that is on. It fills the button from its middle
// as that is turned on and fades as it is turned off. Goes behind the icon.
Rectangle {
    id: disc

    property bool on: false
    property color tone: "white"
    // The one it had while it was on: it goes with it, whatever comes next.
    property color kept: tone
    function keep() {
        if (on)
            kept = tone
    }
    onToneChanged: Qt.callLater(keep)
    // 0 to 1 and back as it fills, for the icon to jump with it.
    readonly property real jump: filling.running ? Math.sin(Math.PI * grown) : 0
    property real grown: on ? 1 : 0

    anchors.fill: parent
    radius: width / 2
    antialiasing: true
    color: kept
    scale: grown
    opacity: 0
    visible: opacity > 0
    Behavior on color { enabled: disc.on && !filling.running; ColorAnimation { duration: Tokens.time.quick } }

    // As it opens it is simply there.
    Component.onCompleted: {
        kept = tone
        filling.stop()
        grown = on ? 1 : 0
        opacity = grown
    }
    onOnChanged: {
        filling.stop()
        fading.stop()
        if (on) {
            Qt.callLater(keep)
            // One that had not gone yet goes on from there.
            grown = opacity > 0.3 ? grown : 0
            opacity = 1
            filling.start()
        } else {
            fading.start()
        }
    }
    NumberAnimation { id: filling; target: disc; property: "grown"; to: 1; duration: Tokens.time.fill; easing.type: Easing.OutCubic }
    NumberAnimation { id: fading; target: disc; property: "opacity"; to: 0; duration: Tokens.time.base }
}
