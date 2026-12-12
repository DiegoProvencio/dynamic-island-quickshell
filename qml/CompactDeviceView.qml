pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The charge as a ring where the music has its cover, the device's name and
// the lower reading; with the pointer on it, or as it connects, the pill widens
// and what the earbuds are doing joins in. It arrives filling up, with a glint
// that runs along the glass; on disconnecting the ring goes to the middle and
// leans, and the katana parts its two halves.
ModeView {
    id: view
    modeName: "device"

    readonly property var buds: shell.buds
    readonly property bool parting: shell.disconnecting
    readonly property bool uneven: buds.left.level >= 0 && buds.right.level >= 0
        && Math.abs(buds.left.level - buds.right.level) >= 5
    readonly property bool open: shell.devicePillOpen
    readonly property real textX: Tokens.pill.art + shell.musicCoverSize + Tokens.pill.gap
    // The pill is as wide as this (see shell.viewSizes).
    readonly property real contentWidth: textX + label.width + (open ? 8 + Math.ceil(detail.implicitWidth) : 0)
        + (charge.text !== "" ? 12 + Math.ceil(charge.implicitWidth) : 0) + Tokens.pill.text
    readonly property real labelWidth: label.width
    // 0 to 1 as it arrives.
    property real arrival: 1

    onActiveContentChanged: {
        if (!activeContent)
            return
        // Read from the shell: `parting` may not have caught up yet here.
        if (shell.restingMode === "details" || shell.disconnecting)
            arrival = 1
        else
            arrive.restart()
    }
    SequentialAnimation {
        id: arrive
        ScriptAction {
            script: {
                view.arrival = 0
                glint.strength = 0
                glint.middle = 20
            }
        }
        PauseAnimation { duration: Tokens.time.handover }
        ParallelAnimation {
            NumberAnimation { target: view; property: "arrival"; to: 1; duration: 760; easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 230 }
                ParallelAnimation {
                    NumberAnimation { target: glint; property: "middle"; to: view.width + 40; duration: 640; easing.type: Easing.InOutSine }
                    SequentialAnimation {
                        NumberAnimation { target: glint; property: "strength"; to: 0.62; duration: 150 }
                        PauseAnimation { duration: 190 }
                        NumberAnimation { target: glint; property: "strength"; to: 0; duration: 300; easing.type: Easing.InQuad }
                    }
                }
            }
        }
    }
    Glint {
        id: glint
        anchors.fill: parent
        radius: height / 2
        tint: view.shell.themePrimary
        spread: 15
        tail: 5
    }

    ChargeRing {
        id: ring
        shell: view.shell
        icon: view.buds.kind === "speaker" ? "speaker" : "headphones"
        width: view.shell.musicCoverSize
        anchors.verticalCenter: parent.verticalCenter
        x: view.parting ? (view.width - width) / 2 : Tokens.pill.art + view.edge
        split: view.buds.detailed || view.buds.kind === "earbuds"
        first: view.buds.left
        second: view.buds.right
        filled: view.visible ? view.arrival : 0
        scale: view.parting ? 1.12 : 0.7 + 0.3 * view.arrival
        // Its cut in line with the blade's (DisconnectEffect.lean).
        rotation: view.parting ? view.shell.bladeTilt : 0
        Behavior on x { enabled: view.parting; NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
        Behavior on rotation { enabled: view.parting; NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
        Behavior on scale { enabled: view.parting; NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
    }

    // The text gives way to the katana.
    Item {
        anchors.fill: parent
        opacity: view.parting ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }

        Text {
            id: label
            textFormat: Text.PlainText
            x: view.textX + view.edge
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(150, Math.ceil(implicitWidth))
            // On its way to the panel or back it is drawn by its Traveller.
            opacity: view.shell.nameFlying ? 0 : 1
            text: view.shell.deviceLabel
            color: view.shell.themeOnSurface
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            id: detail
            textFormat: Text.PlainText
            anchors.left: label.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: view.uneven ? view.shell.tr("L %1 · R %2", view.buds.left.level, view.buds.right.level)
                : Logic.earbudsStatus(view.buds.left, view.buds.right, view.shell.tr)
            color: view.shell.themeOnSurfaceVariant
            opacity: view.open ? 1 : 0
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.Medium
            font.features: { "tnum": 1 }
            Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
        }
        Text {
            id: charge
            textFormat: Text.PlainText
            x: view.width - view.edge - Tokens.pill.text - width
            anchors.verticalCenter: parent.verticalCenter
            text: view.buds.lowest < 0 ? "" : view.shell.tr("%1%", view.buds.lowest)
            color: view.buds.lowest >= 35 ? view.shell.themeOnSurface : view.shell.chargeColorFor(view.buds.lowest, false)
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }
}
