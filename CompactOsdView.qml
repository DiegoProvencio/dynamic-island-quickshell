pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower

ModeView {
    id: osdView
    modeName: "osd"
    fadeDuration: 160
    // The workspace row stays clickable while it fades out.
    enabled: true
    anchors.fill: parent
    anchors.leftMargin: 17
    anchors.rightMargin: 9
    readonly property bool isPower: osdView.shell.osdShownKind === "power"
    readonly property bool isWorkspace: osdView.shell.osdShownKind === "workspace"
    readonly property real shownValue: osdView.shell.osdMuted ? 0 : Math.min(1, osdView.shell.osdValue)
    readonly property color accent: isPower
        ? osdView.shell.batteryColorFor(osdView.shell.osdValue * 100)
        : osdView.shell.tideTheme ? "white" : osdView.shell.themePrimary

    IslandIcon {
        id: osdIcon
        visible: !osdView.isWorkspace
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        size: 20
        color: osdView.isPower ? osdView.accent : osdView.shell.themeOnSurface
        name: osdView.shell.osdShownKind === "brightness" ? "brightness"
            : osdView.isPower ? "bolt"
            : osdView.shell.osdMuted || osdView.shell.osdValue <= 0.001 ? "volumeMute"
            : osdView.shell.osdValue < 0.5 ? "volumeLow" : "volumeHigh"
        onNameChanged: osdIconPop.restart()
        NumberAnimation {
            id: osdIconPop
            target: osdIcon; property: "scale"
            from: 0.75; to: 1; duration: 260
            easing.type: Easing.OutBack; easing.overshoot: 2.2
        }
    }

    Text {
        textFormat: Text.PlainText
        anchors.left: osdIcon.right
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: !osdView.isWorkspace
        text: osdView.isPower ? (UPower.onBattery ? "Con batería" : "Cargando")
            : osdView.shell.osdMuted ? "Silencio" : Math.round(osdView.shell.osdValue * 100) + "%"
        color: osdView.shell.themeOnSurface
        font.family: osdView.shell.uiFont
        font.pixelSize: osdView.isPower ? 13 : 15
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }

    LevelRing {
        visible: !osdView.isWorkspace
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        height: 28
        value: osdView.shownValue
        color: osdView.accent
        trackColor: Qt.rgba(osdView.shell.themeOnSurface.r, osdView.shell.themeOnSurface.g, osdView.shell.themeOnSurface.b, 0.16)
        Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            visible: osdView.isPower
            text: Math.round(osdView.shell.osdValue * 100)
            color: osdView.shell.themeOnSurface
            font.family: osdView.shell.uiFont
            font.pixelSize: osdView.shell.osdValue >= 0.995 ? 8 : 10
            font.weight: Font.Bold
        }
    }

    WorkspaceRow {
        shell: osdView.shell
        visible: osdView.isWorkspace
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: -4
    }
}
