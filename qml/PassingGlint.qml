import QtQuick

// A light that runs once along a pill (see Glint): earbuds arriving, the
// charger plugged in.
Glint {
    id: glint

    spread: 15
    tail: 5

    function run() { pass.restart() }
    function rest() {
        pass.stop()
        strength = 0
    }

    SequentialAnimation {
        id: pass
        ScriptAction {
            script: {
                glint.strength = 0
                glint.middle = 20
            }
        }
        PauseAnimation { duration: 230 }
        ParallelAnimation {
            NumberAnimation { target: glint; property: "middle"; to: glint.width + 40; duration: 640; easing.type: Easing.InOutSine }
            SequentialAnimation {
                NumberAnimation { target: glint; property: "strength"; to: 0.62; duration: 150 }
                PauseAnimation { duration: 190 }
                NumberAnimation { target: glint; property: "strength"; to: 0; duration: 300; easing.type: Easing.InQuad }
            }
        }
    }
}
