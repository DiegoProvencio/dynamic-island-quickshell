import QtQuick
import "tokens.js" as Tokens

// The light behind the island while a special workspace is open. All of it is
// outside the card, so nothing inside gives room to it. It flares as it comes
// and then rests: it can stay for hours, and whatever moves redraws the island.
Item {
    id: halo

    required property var host
    property bool notch: false
    property real detach: 1
    property color tint: "white"
    property bool lit: false

    // 0 out, 1 at rest, above it as it flares.
    property real glow: 0
    onLitChanged: {
        flare.stop()
        fading.stop()
        if (lit)
            flare.start()
        else
            fading.start()
    }
    Component.onCompleted: if (lit) glow = 1
    SequentialAnimation {
        id: flare
        NumberAnimation { target: halo; property: "glow"; to: 1.7; duration: 320; easing.type: Easing.OutCubic }
        NumberAnimation { target: halo; property: "glow"; to: 1; duration: 900; easing.type: Easing.InOutSine }
    }
    NumberAnimation { id: fading; target: halo; property: "glow"; to: 0; duration: Tokens.time.base; easing.type: Easing.OutCubic }

    x: host.x
    y: host.y
    width: host.width
    height: host.height
    scale: host.scale
    transformOrigin: Item.Top
    visible: glow > 0.005 && host.opacity > 0.01
    opacity: Math.min(1, glow) * host.opacity

    NotchSurface {
        radius: halo.host.radius
        ear: halo.notch ? halo.host.ear : 0
        detach: halo.detach
        drop: halo.host.y
        fill: "transparent"
        // Deeper than what it lights: pale, it is lost over a light window.
        light: Qt.hsla(Math.max(0, halo.tint.hslHue), Math.min(1, halo.tint.hslSaturation * 1.7), Math.min(0.74, halo.tint.hslLightness), 1)
        reach: Tokens.halo * (0.5 + 0.5 * halo.glow)
    }
}
