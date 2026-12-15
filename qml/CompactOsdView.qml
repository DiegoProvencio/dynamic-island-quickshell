pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import "tokens.js" as Tokens

// Volume and brightness as a bar that follows the key presses, the charger as
// a state with its battery, and the workspace as its row of kanji.
ModeView {
    id: osdView
    modeName: "osd"
    // The workspace row stays clickable while it fades out.
    enabled: true
    readonly property bool isPower: osdView.shell.osdShownKind === "power"
    readonly property bool isWorkspace: osdView.shell.osdShownKind === "workspace"
    readonly property bool isLevel: !isPower && !isWorkspace
    readonly property real shownValue: osdView.shell.osdMuted ? 0 : osdView.shell.osdValue

    // Plugged in: the light goes along the pill once.
    readonly property bool plugged: activeContent && isPower && !UPower.onBattery
    onPluggedChanged: plugged ? glint.run() : glint.rest()
    PassingGlint {
        id: glint
        anchors.fill: parent
        radius: osdView.shell.compactRadius
        fade: osdView.shell.fadeFor(height)
        tint: osdView.shell.toneFor(Tokens.tone.green)
    }

    IslandIcon {
        id: osdIcon
        visible: !osdView.isWorkspace
        x: 13   // its middle where the others have that of a cover
        anchors.verticalCenter: parent.verticalCenter
        size: 20
        color: osdView.isPower ? osdView.shell.batteryColorFor(osdView.shell.osdValue * 100) : osdView.shell.themeOnSurface
        name: osdView.shell.osdShownKind === "brightness" ? "brightness"
            : osdView.isPower ? "bolt"
            : osdView.shownValue <= 0.001 ? "volumeMute"
            : osdView.shownValue < 0.5 ? "volumeLow" : "volumeHigh"
        // The glyph that is leaving stays in the ghost while this one comes.
        property string last: ""
        Component.onCompleted: last = name
        onNameChanged: {
            osdGhost.name = last
            last = name
            // Not as the view comes in: it would bring the icon of the last time.
            if (osdView.presence > 0.5)
                osdIconSwap.restart()
        }
        ParallelAnimation {
            id: osdIconSwap
            NumberAnimation { target: osdIcon; property: "opacity"; from: 0; to: 1; duration: Tokens.time.base; easing.type: Easing.OutCubic }
            NumberAnimation { target: osdIcon; property: "scale"; from: 0.86; to: 1; duration: Tokens.time.base; easing.type: Easing.OutCubic }
            NumberAnimation { target: osdGhost; property: "opacity"; from: 1; to: 0; duration: Tokens.time.quick; easing.type: Easing.OutCubic }
            NumberAnimation { target: osdGhost; property: "scale"; from: 1; to: 0.86; duration: Tokens.time.quick; easing.type: Easing.OutCubic }
        }
    }
    IslandIcon {
        id: osdGhost
        visible: opacity > 0 && !osdView.isWorkspace
        x: osdIcon.x
        anchors.verticalCenter: parent.verticalCenter
        size: osdIcon.size
        color: osdIcon.color
        opacity: 0
    }

    // ── Level ───────────────────────────────────────────────────────────────
    Rectangle {
        visible: osdView.isLevel
        anchors.left: osdIcon.right
        anchors.leftMargin: 11
        anchors.right: percent.left
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        height: 6
        radius: 3
        antialiasing: true
        color: Qt.rgba(osdView.shell.themeOnSurface.r, osdView.shell.themeOnSurface.g, osdView.shell.themeOnSurface.b, 0.18)
        Rectangle {
            height: parent.height
            width: parent.width * Math.min(1, osdView.shownValue)
            radius: 3
            antialiasing: true
            // Above 100 % the sound may distort.
            color: osdView.shownValue > 1.001 ? osdView.shell.toneFor(Tokens.tone.orange)
                : osdView.shell.tideTheme ? "white" : osdView.shell.themePrimary
            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Tokens.time.quick } }
        }
    }
    Text {
        id: percent
        textFormat: Text.PlainText
        visible: osdView.isLevel
        anchors.right: parent.right
        anchors.rightMargin: Tokens.pill.text + osdView.shell.dotRoom
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        horizontalAlignment: Text.AlignRight
        text: Math.round(osdView.shownValue * 100)
        color: osdView.shell.themeOnSurface
        font.family: osdView.shell.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
        // Reaching either end of the scale answers with a small beat.
        transformOrigin: Item.Right
        SequentialAnimation {
            id: beat
            NumberAnimation { target: percent; property: "scale"; to: 1.18; duration: Tokens.time.quick; easing.type: Easing.OutCubic }
            NumberAnimation { target: percent; property: "scale"; to: 1; duration: Tokens.time.base; easing.type: Easing.OutCubic }
        }
    }
    onShownValueChanged: {
        if (activeContent && isLevel && (shownValue <= 0.001 || Math.abs(shownValue - 1) < 0.001))
            beat.restart()
    }

    // ── Power ───────────────────────────────────────────────────────────────
    Text {
        textFormat: Text.PlainText
        visible: osdView.isPower
        anchors.left: osdIcon.right
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: UPower.onBattery ? osdView.shell.tr("On battery") : osdView.shell.tr("Charging")
        color: osdView.shell.themeOnSurface
        font.family: osdView.shell.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.DemiBold
    }
    BatteryLabel {
        shell: osdView.shell
        visible: osdView.isPower
        anchors.right: parent.right
        anchors.rightMargin: Tokens.pill.text + osdView.shell.dotRoom
        anchors.verticalCenter: parent.verticalCenter
        level: osdView.shell.osdValue * 100
        // The level is set as the view comes: nothing to roll from.
        rolls: false
    }

    WorkspaceRow {
        shell: osdView.shell
        visible: osdView.isWorkspace
        anchors.centerIn: parent
    }
}
