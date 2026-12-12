pragma ComponentBehavior: Bound

import QtQuick

// Single line of text that slides and fades when its value changes, used for
// lyric lines. The old text is gone before the new one can be read, and keeps
// the shape it had: the room may already be the new one's.
Item {
    id: fading

    property string text: ""
    property color color: "white"
    property string fontFamily: ""
    property int pixelSize: 13
    property int weight: Font.Normal
    property bool tabular: false
    property int horizontalAlignment: Text.AlignHCenter

    // Room a text may take on its way out, if this changes size with the text.
    property real widest: width

    property bool showingA: true

    onTextChanged: {
        const incoming = showingA ? labelB : labelA
        const outgoing = showingA ? labelA : labelB
        // Left half-seen by a change that came before the last one ended.
        incoming.opacity = 0
        incoming.text = text
        showingA = !showingA
        swap.stop()
        outAnim.target = outgoing
        inAnim.target = incoming
        outSlide.target = outgoing
        inSlide.target = incoming
        swap.start()
    }

    Component.onCompleted: labelA.text = text

    FontMetrics {
        id: metrics
        font.family: fading.fontFamily
        font.pixelSize: fading.pixelSize
        font.weight: fading.weight
    }

    SequentialAnimation {
        id: swap
        ParallelAnimation {
            NumberAnimation { id: outAnim; property: "opacity"; to: 0; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { id: outSlide; property: "y"; to: -5; duration: 110; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { id: inAnim; property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
            NumberAnimation { id: inSlide; property: "y"; from: 6; to: 0; duration: 260; easing.type: Easing.OutCubic }
        }
    }

    component Label: Text {
        textFormat: Text.PlainText
        required property bool current
        width: current ? fading.width : Math.min(Math.ceil(metrics.advanceWidth(text)) + 1, fading.widest)
        x: current || fading.horizontalAlignment !== Text.AlignHCenter ? 0 : (fading.width - width) / 2
        height: fading.height
        color: fading.color
        font.family: fading.fontFamily
        font.pixelSize: fading.pixelSize
        font.weight: fading.weight
        font.features: fading.tabular ? { "tnum": 1 } : {}
        elide: Text.ElideRight
        horizontalAlignment: fading.horizontalAlignment
        verticalAlignment: Text.AlignVCenter
    }

    Label { id: labelA; current: fading.showingA; opacity: 1 }
    Label { id: labelB; current: !fading.showingA; opacity: 0 }
}
