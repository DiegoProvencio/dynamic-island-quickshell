pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// The earbuds filled up to their charge, their name and the lower reading.
// They come together with a glint that runs along the glass; on disconnecting
// they step to the middle, where the katana parts them.
ModeView {
    id: view
    modeName: "device"

    readonly property var buds: shell.buds
    readonly property bool parting: shell.disconnecting
    readonly property bool uneven: buds.left.level >= 0 && buds.right.level >= 0
        && Math.abs(buds.left.level - buds.right.level) >= 5
    // 0 to 1 as they come together, when they did not travel from a panel.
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
            NumberAnimation { target: view; property: "arrival"; to: 1; duration: 560; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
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

    Repeater {
        model: ["left", "right"]
        delegate: EarbudArt {
            id: bud
            required property string modelData
            readonly property var entry: modelData === "left" ? view.buds.left : view.buds.right
            readonly property var place: view.shell.earbudPlace(modelData, "device")
            readonly property int side: modelData === "left" ? -1 : 1
            shell: view.shell
            part: modelData
            level: view.visible ? entry.level : 0
            charging: entry.charging
            height: place.size
            x: place.x + side * 16 * (1 - view.arrival)
            y: place.y - height / 2 - 14 * (1 - view.arrival)
            rotation: side * 26 * (1 - view.arrival)
            visible: !view.shell.budsFlying
            Behavior on x { enabled: view.parting; NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
        }
    }

    Column {
        anchors.left: parent.left
        anchors.leftMargin: 88
        anchors.right: charge.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        opacity: view.parting ? 0 : Math.max(0, 1 - view.shell.budsTravel * 4)
        Behavior on opacity { enabled: !view.shell.budsFlying; NumberAnimation { duration: Tokens.time.quick } }

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: view.shell.deviceName || "Auriculares"
            color: view.shell.themeOnSurface
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        NoteText {
            shell: view.shell
            width: parent.width
            font.pixelSize: Tokens.text.caption
            elide: Text.ElideRight
            text: view.uneven ? "I " + view.buds.left.level + " %  ·  D " + view.buds.right.level + " %" : view.buds.status
        }
    }

    Text {
        id: charge
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.verticalCenter: parent.verticalCenter
        opacity: view.parting ? 0 : 1
        text: view.buds.lowest < 0 ? "" : view.buds.lowest + " %"
        color: view.buds.lowest >= 35 ? view.shell.themeOnSurface : view.shell.chargeColorFor(view.buds.lowest, false)
        font.family: view.shell.uiFont
        font.pixelSize: Tokens.text.title
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
    }
}
