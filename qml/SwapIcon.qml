import QtQuick
import "tokens.js" as Tokens

// An icon that, when it becomes another, fades into it. The first one is simply
// there.
Item {
    id: swap

    property string name: ""
    property real size: 18
    property color color: "white"
    property string shown: ""

    width: size
    height: size

    Component.onCompleted: shown = name
    onNameChanged: {
        if (shown === "")
            return
        leaving.name = shown
        shown = name
        turn.restart()
    }
    IslandIcon {
        id: leaving
        anchors.centerIn: parent
        size: swap.size
        color: swap.color
        opacity: 0
        visible: opacity > 0
    }
    IslandIcon {
        id: coming
        anchors.centerIn: parent
        name: swap.name
        size: swap.size
        color: swap.color
    }
    ParallelAnimation {
        id: turn
        NumberAnimation { target: leaving; property: "opacity"; from: 1; to: 0; duration: Tokens.time.quick }
        NumberAnimation { target: leaving; property: "scale"; from: 1; to: 0.8; duration: Tokens.time.quick }
        NumberAnimation { target: coming; property: "opacity"; from: 0; to: 1; duration: Tokens.time.base }
        NumberAnimation { target: coming; property: "scale"; from: 0.8; to: 1; duration: Tokens.time.base; easing.type: Easing.OutCubic }
    }
}
