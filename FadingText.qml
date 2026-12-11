pragma ComponentBehavior: Bound

import QtQuick

// Single line of text that cross-fades and slides when its value changes,
// used for lyric lines and the clock.
Item {
    id: fading

    property string text: ""
    property color color: "white"
    property string fontFamily: ""
    property int pixelSize: 13
    property int weight: Font.Normal
    property bool tabular: false
    property int horizontalAlignment: Text.AlignHCenter

    property bool showingA: true

    clip: false

    onTextChanged: {
        const incoming = showingA ? labelB : labelA
        const outgoing = showingA ? labelA : labelB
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

    ParallelAnimation {
        id: swap
        NumberAnimation { id: outAnim; property: "opacity"; to: 0; duration: 160; easing.type: Easing.OutCubic }
        NumberAnimation { id: outSlide; property: "y"; to: -6; duration: 200; easing.type: Easing.OutCubic }
        NumberAnimation { id: inAnim; property: "opacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
        NumberAnimation { id: inSlide; property: "y"; from: 7; to: 0; duration: 280; easing.type: Easing.OutCubic }
    }

    component Label: Text {
        textFormat: Text.PlainText
        width: fading.width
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

    Label { id: labelA; opacity: 1 }
    Label { id: labelB; opacity: 0 }
}
