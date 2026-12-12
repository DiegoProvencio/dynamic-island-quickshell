pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The earbuds: each one and their case as glass pieces filled up to their
// charge, what they are doing, and how they treat the noise around.
Item {
    id: view

    required property var shell
    readonly property var buds: shell.buds
    readonly property bool flying: shell.budsFlying

    // ── Name and state ──────────────────────────────────────────────────────
    Item {
        id: header
        x: Tokens.space.panel
        y: Tokens.space.panel
        width: parent.width - 2 * x
        height: 38
        opacity: Math.max(0, view.shell.budsTravel * 2.5 - 1.5)
        transform: Rise { shell: view.shell }

        LinkPlate {
            shell: view.shell
            x: -8
            y: -4
            width: Math.max(title.width + 18, doing.width) + 16
            height: parent.height + 8
            label: "Otros dispositivos Bluetooth"
            onClicked: view.shell.openControlPage("bluetooth")
        }
        Text {
            id: title
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, header.width - release.width - 40)
            text: view.shell.deviceName || "Auriculares"
            color: view.shell.themeOnSurface
            font.family: view.shell.uiFont
            font.pixelSize: Tokens.text.title
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        IslandIcon {
            anchors.left: title.right
            anchors.leftMargin: 4
            anchors.verticalCenter: title.verticalCenter
            anchors.verticalCenterOffset: 1
            name: "chevronRight"
            size: 13
            color: view.shell.themeOnSurfaceVariant
        }
        NoteText {
            id: doing
            shell: view.shell
            anchors.bottom: parent.bottom
            readonly property int lowest: view.buds.lowest
            text: view.buds.status + (lowest < 0 || lowest >= 35 ? "" : lowest < 15 ? " · cárgalos pronto" : " · batería baja")
        }
        Chip {
            id: release
            shell: view.shell
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Desconectar"
            onClicked: view.shell.disconnectDevice()
        }
    }

    // ── The pieces ──────────────────────────────────────────────────────────
    Repeater {
        model: ["left", "right", "case"]
        delegate: Item {
            id: piece
            required property string modelData
            readonly property bool isCase: modelData === "case"
            readonly property var entry: modelData === "left" ? view.buds.left : isCase ? view.buds.box : view.buds.right
            readonly property var place: view.shell.earbudPlace(modelData, "details")
            // The case only speaks with its lid open: this is what it said.
            readonly property string ago: isCase && entry.at > 0 ? Logic.formatAgo(view.shell.now.getTime() / 1000 - entry.at) : ""
            // Not in the ear: laid down, or put away.
            readonly property real resting: view.flying || isCase ? 0 : entry.place === "out" ? 1 : entry.place === "case" ? 0.4 : 0

            visible: !isCase || view.buds.detailed
            x: place.x
            width: art.width
            height: parent.height

            EarbudArt {
                id: art
                shell: view.shell
                part: piece.modelData
                level: piece.entry.level
                charging: piece.entry.charging
                height: piece.place.size
                y: piece.place.y - height / 2 + 5 * piece.resting
                visible: piece.isCase || !view.flying
                transformOrigin: Item.Bottom
                rotation: (piece.modelData === "left" ? -11 : 11) * piece.resting
                opacity: (piece.isCase ? (piece.ago !== "" ? 0.6 : 1) : 1 - 0.45 * piece.resting)
                transform: Rise { shell: view.shell; step: piece.isCase ? 2 : 0 }
                Behavior on rotation { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
                Behavior on y { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
                Behavior on opacity { NumberAnimation { duration: Tokens.time.enter } }
            }

            // One reading for both when they do not report on their own.
            Column {
                visible: view.buds.detailed || piece.modelData === "left"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: view.buds.detailed ? 0 : 44
                y: 187
                spacing: 1
                transform: Rise { shell: view.shell; step: 2 }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2
                    IslandIcon {
                        visible: piece.entry.charging
                        anchors.verticalCenter: parent.verticalCenter
                        name: "bolt"
                        size: 13
                        color: view.shell.toneFor(Tokens.tone.green)
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: piece.entry.level < 0 ? "—" : piece.entry.level + " %"
                        color: piece.entry.level < 0 || piece.ago !== "" ? view.shell.themeOnSurfaceVariant : view.shell.themeOnSurface
                        font.family: view.shell.uiFont
                        font.pixelSize: Tokens.text.title
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                    }
                }
                NoteText {
                    shell: view.shell
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.pixelSize: Tokens.text.caption
                    text: !view.buds.detailed ? "Batería" : piece.modelData === "left" ? "Izquierdo" : piece.modelData === "right" ? "Derecho"
                        : piece.entry.level < 0 ? "Caja · ábrela para verla" : "Caja" + (piece.ago !== "" ? " · " + piece.ago : "")
                }
            }
        }
    }

    // ── Noise ───────────────────────────────────────────────────────────────
    SegmentedControl {
        shell: view.shell
        visible: view.buds.noiseSupported
        x: Tokens.space.panel
        width: parent.width - 2 * x
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.space.panel
        transform: Rise { shell: view.shell; step: 3 }
        enabled: value !== ""
        options: [{ key: "cancel", label: "Cancelación" }, { key: "off", label: "Normal" }, { key: "ambient", label: "Ambiente" }]
        value: view.buds.noise
        onPicked: key => view.buds.setNoise(key)
    }
}
