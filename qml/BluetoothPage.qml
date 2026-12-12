pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Bluetooth
import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The devices in use, then the other paired ones: click one to connect it, or
// the earbuds in use to see them.
ControlPage {
    id: page

    title: "Bluetooth"
    switchable: shell.system.adapter !== null
    checked: shell.system.bluetoothEnabled
    onToggled: shell.system.setBluetoothEnabled(!checked)
    emptyText: shell.system.adapter === null ? "Este equipo no tiene Bluetooth"
        : !shell.system.bluetoothEnabled ? "El Bluetooth está desactivado"
        : shell.system.bluetoothDevices.length === 0 ? "No hay dispositivos emparejados" : ""
    emptyIcon: "bluetooth"

    readonly property var inUse: shell.system.bluetoothDevices.filter(device => device.connected)
    readonly property var others: shell.system.bluetoothDevices.filter(device => !device.connected)
    contentHeight: cards.height + (others.length > 0 ? heading.height + 50 * others.length - 2 : 0)

    function iconOf(device) {
        if (!String(device.icon).startsWith("audio"))
            return "bluetooth"
        return Logic.audioKind(device.icon, device.name)
    }

    Column {
        id: cards
        width: parent.width
        spacing: 8
        Repeater {
            model: ScriptModel { values: page.inUse }
            delegate: OptionRow {
                id: card
                required property var modelData
                readonly property var device: modelData
                // The earbuds the island follows: their own report is finer.
                readonly property bool followed: device.address === page.shell.deviceAddress
                readonly property var buds: page.shell.buds
                width: cards.width
                shell: page.shell
                prominent: true
                inert: !followed
                icon: followed && buds.detailed ? "earbuds" : page.iconOf(device)
                title: device.name
                selected: true
                busy: device.state === BluetoothDeviceState.Disconnecting
                action: "Desconectar"
                caption: busy ? "Desconectando…"
                    : followed && buds.report ? "Izquierdo " + buds.left.level + " % · derecho " + buds.right.level + " %"
                    : device.batteryAvailable ? "Conectado · " + Math.round(device.battery * 100) + " % de batería" : "Conectado"
                onActionClicked: card.device.disconnect()
                onClicked: page.shell.openPanel("details")
            }
        }
    }
    SectionLabel {
        id: heading
        shell: page.shell
        y: cards.height
        visible: page.others.length > 0
        text: page.inUse.length > 0 ? "Otros dispositivos" : "Dispositivos emparejados"
    }
    ListView {
        id: list
        anchors.top: heading.bottom
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        bottomMargin: Tokens.space.panel - 8
        width: parent.width
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: page.others }
        delegate: OptionRow {
            id: entry
            required property var modelData
            width: list.width
            shell: page.shell
            icon: page.iconOf(modelData)
            title: modelData.name
            busy: modelData.state === BluetoothDeviceState.Connecting
            caption: busy ? "Conectando…" : "Sin conectar"
            onClicked: entry.modelData.connect()
        }
    }
}
