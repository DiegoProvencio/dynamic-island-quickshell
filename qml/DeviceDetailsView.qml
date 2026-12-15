pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The device that sounds. Earbuds that tell of themselves are seen as glass
// pieces filled up to their charge, with their case: its lid opens, a bud that
// is put away goes in through it, and what is left makes room for both (see
// Logic.earbudStage). Any other shows what it is and its one reading.
Item {
    id: view

    required property var shell
    readonly property var buds: shell.buds
    readonly property var stage: Logic.earbudStage(leftBud.docked, rightBud.docked)
    readonly property bool pair: buds.kind === "earbuds"

    // ── Name and state ──────────────────────────────────────────────────────
    Item {
        id: header
        x: Tokens.space.panel
        y: Tokens.space.panel - 4
        width: parent.width - 2 * x
        height: 46

        LinkPlate {
            shell: view.shell
            width: Math.max(title.width + 18, doing.width) + 2 * Tokens.header.inset
            height: parent.height
            radius: Tokens.radius.tile
            label: view.shell.tr("Other Bluetooth devices")
            onClicked: view.shell.openControlPage("bluetooth")
        }
        Text {
            id: title
            x: Tokens.header.inset
            y: 4
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, header.width - release.width - 60)
            // On its way from the pill or back it is drawn by its Traveller.
            opacity: view.shell.nameFlying ? 0 : 1
            text: view.shell.deviceLabel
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
            transform: Rise { shell: view.shell }
        }
        NoteText {
            id: doing
            shell: view.shell
            x: Tokens.header.inset
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            readonly property int lowest: view.buds.lowest
            readonly property string status: Logic.earbudsStatus(view.buds.left, view.buds.right, view.shell.tr)
            text: lowest < 0 || lowest >= 35 ? status
                : lowest < 15 ? view.shell.tr("%1 · charge them soon", status) : view.shell.tr("%1 · battery low", status)
            transform: Rise { shell: view.shell; step: 1 }
            // A bud on its way passes over it.
            opacity: leftBud.moving || rightBud.moving ? 0.2 : 1
            Behavior on opacity { NumberAnimation { duration: Tokens.time.base } }
        }
        Chip {
            id: release
            shell: view.shell
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: view.shell.tr("Disconnect")
            onClicked: view.shell.disconnectDevice()
            transform: Rise { shell: view.shell }
        }
    }

    // ── The pieces ──────────────────────────────────────────────────────────
    Item {
        width: parent.width
        height: Tokens.earbuds.floor
        // They come forward as the panel opens.
        scale: 0.9 + 0.1 * view.shell.unfold
        transformOrigin: Item.Bottom
        transform: Rise { shell: view.shell; step: 1 }

        CaseArt {
            id: casing
            // The lid is known to be open while the case reports, and a bud
            // does not go through a closed one.
            readonly property bool open: view.buds.lidOpen || leftBud.moving || rightBud.moving
            // It only speaks with its lid open: this is what it last said.
            readonly property string ago: view.buds.box.at > 0 && !view.buds.lidOpen
                ? Logic.formatAgo(view.shell.now.getTime() / 1000 - view.buds.box.at, view.shell.tr) : ""

            visible: view.buds.detailed
            shell: view.shell
            level: view.buds.box.level
            charging: view.buds.box.charging
            x: view.width / 2 + view.stage.box.x - width / 2
            y: Tokens.earbuds.floor - height
            height: view.stage.box.size
            presence: ago !== "" ? 0.6 : 1
            lid: open ? 1 : 0
            Behavior on lid {
                enabled: view.buds.live
                NumberAnimation { duration: 340; easing.type: Easing.InOutSine }
            }
            Behavior on presence { NumberAnimation { duration: Tokens.time.enter } }

            DockingBud {
                id: leftBud
                shell: view.shell
                part: "left"
                box: casing
                home: ({ x: view.width / 2 + view.stage.left.x, size: view.stage.left.size })
            }
            // Both at once: the right one follows the left one in.
            DockingBud {
                id: rightBud
                shell: view.shell
                part: "right"
                box: casing
                home: ({ x: view.width / 2 + view.stage.right.x, size: view.stage.right.size })
                wait: leftBud.moving ? 110 : 0
            }
        }

        // Earbuds with a single reading for the two.
        Repeater {
            model: !view.buds.detailed && view.pair ? 2 : 0
            delegate: EarbudArt {
                required property int index
                shell: view.shell
                part: index === 0 ? "left" : "right"
                level: view.buds.left.level
                height: Tokens.earbuds.bud + 8
                x: view.width / 2 + (index === 0 ? -38 : 38) - width / 2
                y: Tokens.earbuds.floor - 2 - height
            }
        }
        Loader {
            active: !view.buds.detailed && !view.pair
            x: (view.width - width) / 2
            y: Tokens.earbuds.floor - height
            sourceComponent: DeviceArt {
                shell: view.shell
                kind: view.buds.kind
                level: view.buds.left.level
                height: 100
            }
        }
    }

    // ── What each one says ──────────────────────────────────────────────────
    Repeater {
        model: view.buds.detailed ? ["left", "case", "right"] : ["both"]
        delegate: Column {
            id: reading
            required property string modelData
            readonly property bool isCase: modelData === "case"
            readonly property var entry: isCase ? view.buds.box : modelData === "right" ? view.buds.right : view.buds.left

            x: view.width / 2 + (view.stage.readings[modelData] ?? 0) - width / 2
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
                    text: reading.entry.level < 0 ? "—" : view.shell.tr("%1%", reading.entry.level)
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
                text: reading.modelData === "both" ? view.shell.tr("Battery")
                    : reading.modelData === "left" ? view.shell.tr("Left")
                    : reading.modelData === "right" ? view.shell.tr("Right")
                    : reading.entry.level < 0 ? view.shell.tr("Case · open it to see")
                    : casing.ago !== "" ? view.shell.tr("Case · %1", casing.ago) : view.shell.tr("Case")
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
        options: [{ key: "cancel", label: view.shell.tr("Cancelling") }, { key: "off", label: view.shell.tr("Normal") },
            { key: "ambient", label: view.shell.tr("Ambient") }]
        value: view.buds.noise
        onPicked: key => view.buds.setNoise(key)
    }
}
