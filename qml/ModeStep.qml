import QtQuick

// One step of a gesture of ModeIcon: takes it to `pose` in its `ms`.
ParallelAnimation {
    id: step

    required property Item subject
    property var pose: ({ ms: 0 })
    property int curve: Easing.OutCubic

    NumberAnimation { target: step.subject; property: "turn"; to: step.pose.turn ?? 0; duration: step.pose.ms; easing.type: step.curve }
    NumberAnimation { target: step.subject; property: "grow"; to: step.pose.grow ?? 1; duration: step.pose.ms; easing.type: step.curve }
    NumberAnimation { target: step.subject; property: "lift"; to: step.pose.lift ?? 0; duration: step.pose.ms; easing.type: step.curve }
    NumberAnimation { target: step.subject; property: "flash"; to: step.pose.flash ?? 0; duration: step.pose.ms; easing.type: step.curve }
    NumberAnimation { target: step.subject; property: "glow"; to: step.pose.glow ?? 0; duration: step.pose.ms; easing.type: step.curve }
}
