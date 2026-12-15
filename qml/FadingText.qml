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
    // What can be seen of it now, while a card grows or shrinks around it: a
    // text that does not fit yet waits instead of being read cut at its ends.
    property real room: widest

    property bool showingA: true
    // The old text is still on its way out; `between` when neither can be
    // seen, the moment to move this without a jump.
    property bool leaving: false
    signal between()

    onTextChanged: {
        // Another one before the last could be read: it takes its place.
        if (leaving) {
            (showingA ? labelA : labelB).text = text
            return
        }
        leaving = true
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
        ScriptAction {
            script: {
                fading.between()
                fading.leaving = false
            }
        }
        ParallelAnimation {
            NumberAnimation { id: inAnim; property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
            NumberAnimation { id: inSlide; property: "y"; from: 6; to: 0; duration: 260; easing.type: Easing.OutCubic }
        }
    }

    component Label: Item {
        id: line
        required property bool current
        property alias text: ink.text
        width: current ? fading.width : Math.min(Math.ceil(metrics.advanceWidth(text)) + 1, fading.widest)
        x: current || fading.horizontalAlignment !== Text.AlignHCenter ? 0 : (fading.width - width) / 2
        height: fading.height
        Text {
            id: ink
            textFormat: Text.PlainText
            anchors.fill: parent
            opacity: Math.max(0, Math.min(1, 1 - (Math.min(contentWidth, line.width) - fading.room) / 28))
            color: fading.color
            font.family: fading.fontFamily
            font.pixelSize: fading.pixelSize
            font.weight: fading.weight
            font.features: fading.tabular ? { "tnum": 1 } : {}
            elide: Text.ElideRight
            horizontalAlignment: fading.horizontalAlignment
            verticalAlignment: Text.AlignVCenter
        }
    }

    Label { id: labelA; current: fading.showingA; opacity: 1 }
    Label { id: labelB; current: !fading.showingA; opacity: 0 }
}
