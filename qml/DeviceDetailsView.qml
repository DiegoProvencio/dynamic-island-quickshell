pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The earbuds: each one and their case as glass pieces filled up to their
// charge, what they are doing, and how they treat the noise around. The case
// stands between them, and what happens to it is seen: its lid opens, and a
// bud that is put away goes in through it.
Item {
    id: view

    required property var shell
    readonly property var buds: shell.buds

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
    CaseArt {
        id: casing
        readonly property var place: view.shell.earbudPlace("case", "details")
        // The lid is known to be open while the case reports, and a bud does
        // not go through a closed one.
        readonly property bool open: view.buds.lidOpen || leftBud.moving || rightBud.moving
        // It only speaks with its lid open: this is what it last said.
        readonly property string ago: view.buds.box.at > 0 && !view.buds.lidOpen
            ? Logic.formatAgo(view.shell.now.getTime() / 1000 - view.buds.box.at) : ""

        shell: view.shell
        level: view.buds.box.level
        charging: view.buds.box.charging
        x: place.x
        y: place.y - height / 2
        height: place.size
        presence: !view.buds.detailed ? 0 : ago !== "" ? 0.6 : 1
        lid: open ? 1 : 0
        Behavior on lid {
            enabled: view.buds.live
            NumberAnimation { duration: 340; easing.type: Easing.InOutSine }
        }
        Behavior on presence { NumberAnimation { duration: Tokens.time.enter } }
        transform: Rise { shell: view.shell }

        DockingBud { id: leftBud; shell: view.shell; part: "left"; box: casing }
        // Both at once: the right one follows the left one in.
        DockingBud { id: rightBud; shell: view.shell; part: "right"; box: casing; wait: leftBud.moving ? 110 : 0 }
    }

    // ── What each one says ──────────────────────────────────────────────────
    Repeater {
        model: ["left", "case", "right"]
        delegate: Column {
            id: reading
            required property string modelData
            readonly property bool isCase: modelData === "case"
            readonly property var entry: isCase ? view.buds.box : modelData === "left" ? view.buds.left : view.buds.right
            readonly property var place: view.shell.earbudPlace(modelData, "details")

            // One reading for both when they do not report on their own.
            visible: view.buds.detailed || modelData === "left"
            x: (view.buds.detailed ? place.x + place.size * (isCase ? 104 / 80 : 66 / 104) / 2 : view.width / 2) - width / 2
            y: 191
            spacing: 1
            transform: Rise { shell: view.shell; step: 2 }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2
                IslandIcon {
                    visible: reading.entry.charging
                    anchors.verticalCenter: parent.verticalCenter
                    name: "bolt"
                    size: 13
                    color: view.shell.toneFor(Tokens.tone.green)
                }
                Text {
                    textFormat: Text.PlainText
                    text: reading.entry.level < 0 ? "—" : reading.entry.level + " %"
                    color: reading.entry.level < 0 || reading.isCase && casing.ago !== "" ? view.shell.themeOnSurfaceVariant : view.shell.themeOnSurface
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
                text: !view.buds.detailed ? "Batería" : reading.modelData === "left" ? "Izquierdo" : reading.modelData === "right" ? "Derecho"
                    : reading.entry.level < 0 ? "Caja · ábrela para verla" : "Caja" + (casing.ago !== "" ? " · " + casing.ago : "")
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
