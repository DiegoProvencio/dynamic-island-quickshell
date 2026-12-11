pragma ComponentBehavior: Bound

import QtQuick

// One-shot katana cut: the island swells, a blade stroke is drawn diagonally
// through it, and the two halves slide apart along the cut and fade out.
Item {
    id: effect

    property Rectangle target: null
    property color accent: "#cabeff"
    property color highlight: "#e6e1e9"
    property bool active: false

    // Blade angle from horizontal, in degrees (steep, rising to the right).
    property real cutAngle: 64

    // Geometry frozen at the moment of the cut.
    property real cutX: 0
    property real cutY: 0
    property real cutW: 0
    property real cutH: 0
    property real cutRadius: 0
    readonly property real cutOffset: cutH / 2 / Math.tan(cutAngle * Math.PI / 180)

    signal finished()

    visible: active || slash.opacity > 0
    anchors.fill: parent

    function freeze() {
        cutX = target.x
        cutY = target.y
        cutW = target.width
        cutH = target.height
        cutRadius = target.radius
    }

    function reset() {
        sequence.stop()
        slashDraw.stop()
        active = false
        if (!target)
            return
        freeze()
        for (const shard of [leftShard, rightShard]) {
            shard.x = cutX
            shard.y = cutY
            shard.rotation = 0
            shard.opacity = 1
        }
        slash.opacity = 0
        slash.progress = 0
        flash.opacity = 0
    }

    function play() {
        if (!target)
            return
        reset()
        sequence.restart()
    }

    SequentialAnimation {
        id: sequence

        // Wind-up: the island swells slightly before the strike.
        ParallelAnimation {
            NumberAnimation { target: effect.target; property: "width"; to: effect.target.width + 24; duration: 170; easing.type: Easing.OutCubic }
            NumberAnimation { target: effect.target; property: "height"; to: effect.target.height + 8; duration: 170; easing.type: Easing.OutCubic }
            NumberAnimation { target: effect.target; property: "radius"; to: effect.target.radius + 4; duration: 170; easing.type: Easing.OutCubic }
        }

        // Strike: freeze the island into two textured halves and draw the blade.
        ScriptAction {
            script: {
                effect.freeze()
                leftShard.x = effect.cutX
                leftShard.y = effect.cutY
                rightShard.x = effect.cutX
                rightShard.y = effect.cutY
                effect.active = true
                leftTexture.scheduleUpdate()
                rightTexture.scheduleUpdate()
                slashDraw.restart()
            }
        }

        // Hit-stop: a beat where the cut is visible but nothing moves yet.
        PauseAnimation { duration: 110 }

        // Separation: halves slide along the blade, drift apart and fade.
        ParallelAnimation {
            NumberAnimation { target: leftShard; property: "x"; to: effect.cutX - 46; duration: 460; easing.type: Easing.OutCubic }
            NumberAnimation { target: leftShard; property: "y"; to: effect.cutY + 30; duration: 460; easing.type: Easing.InQuad }
            NumberAnimation { target: leftShard; property: "rotation"; to: -7; duration: 460; easing.type: Easing.OutCubic }
            NumberAnimation { target: leftShard; property: "opacity"; to: 0; duration: 420; easing.type: Easing.InCubic }
            NumberAnimation { target: rightShard; property: "x"; to: effect.cutX + 46; duration: 460; easing.type: Easing.OutCubic }
            NumberAnimation { target: rightShard; property: "y"; to: effect.cutY - 14; duration: 460; easing.type: Easing.OutQuad }
            NumberAnimation { target: rightShard; property: "rotation"; to: 6; duration: 460; easing.type: Easing.OutCubic }
            NumberAnimation { target: rightShard; property: "opacity"; to: 0; duration: 420; easing.type: Easing.InCubic }
            SequentialAnimation {
                PauseAnimation { duration: 60 }
                NumberAnimation { target: slash; property: "opacity"; to: 0; duration: 240; easing.type: Easing.InCubic }
            }
        }

        ScriptAction {
            script: {
                effect.target.opacity = 0
                effect.active = false
                effect.finished()
            }
        }
    }

    // Blade stroke drawn from bottom-left to top-right, with a white flash.
    SequentialAnimation {
        id: slashDraw
        ParallelAnimation {
            NumberAnimation { target: slash; property: "opacity"; from: 0; to: 1; duration: 40 }
            NumberAnimation { target: slash; property: "progress"; from: 0; to: 1; duration: 130; easing.type: Easing.OutCubic }
            SequentialAnimation {
                NumberAnimation { target: flash; property: "opacity"; from: 0; to: 0.32; duration: 50 }
                NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 260; easing.type: Easing.OutCubic }
            }
        }
    }

    KatanaShard {
        id: leftShard
        leftSide: true
        sourceItem: effect.target
        hideSource: effect.active
        cutWidth: effect.cutW
        cutHeight: effect.cutH
        cutOffset: effect.cutOffset
    }
    KatanaShard {
        id: rightShard
        leftSide: false
        sourceItem: effect.target
        hideSource: effect.active
        cutWidth: effect.cutW
        cutHeight: effect.cutH
        cutOffset: effect.cutOffset
    }
    readonly property ShaderEffectSource leftTexture: leftShard.texture
    readonly property ShaderEffectSource rightTexture: rightShard.texture

    Rectangle {
        id: flash
        x: effect.cutX
        y: effect.cutY
        width: effect.cutW
        height: effect.cutH
        radius: effect.cutRadius
        color: effect.highlight
        opacity: 0
        visible: opacity > 0
        z: 2
    }

    // The blade: a thin bright core with a soft coloured bloom, centred on
    // the island and rotated to the cut angle.
    Item {
        id: slash
        property real progress: 0
        readonly property real length: effect.cutH / Math.sin(effect.cutAngle * Math.PI / 180) + 46
        x: effect.cutX + effect.cutW / 2 - length / 2
        y: effect.cutY + effect.cutH / 2
        width: length
        height: 0
        z: 3
        opacity: 0
        rotation: -effect.cutAngle
        transformOrigin: Item.Center

        Item {
            id: blade
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * slash.progress
            height: 16
            clip: true

            Repeater {
                model: [{ h: 16, a: 0.18 }, { h: 7, a: 0.42 }]
                delegate: Rectangle {
                    id: bladeLayer
                    required property var modelData
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: slash.length
                    height: bladeLayer.modelData.h
                    radius: height / 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.5; color: Qt.rgba(effect.accent.r, effect.accent.g, effect.accent.b, bladeLayer.modelData.a) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
            }

            Rectangle {
                x: 0
                anchors.verticalCenter: parent.verticalCenter
                width: slash.length
                height: 2
                radius: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.28; color: effect.accent }
                    GradientStop { position: 0.5; color: "white" }
                    GradientStop { position: 0.72; color: effect.accent }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
        }
    }
}
