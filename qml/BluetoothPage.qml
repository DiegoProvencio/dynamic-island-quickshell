pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Bluetooth
import QtQuick

// Paired devices: click one to connect it, or the earbuds in use to see them.
ControlPage {
    id: page

    title: "Bluetooth"
    switchable: shell.system.adapter !== null
    checked: shell.system.bluetoothEnabled
    onToggled: shell.system.setBluetoothEnabled(!checked)
    emptyText: shell.system.adapter === null ? "Este equipo no tiene Bluetooth"
        : !shell.system.bluetoothEnabled ? "El Bluetooth está desactivado"
        : shell.system.bluetoothDevices.length === 0 ? "No hay dispositivos emparejados" : ""

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: page.shell.system.bluetoothDevices }
        delegate: OptionRow {
            id: entry
            required property var modelData
            readonly property var device: modelData
            // The earbuds the island follows: their own report is finer.
            readonly property bool followed: device.connected && device.address === page.shell.deviceAddress
            readonly property var buds: page.shell.buds
            width: list.width
            shell: page.shell
            icon: followed && buds.detailed ? "earbuds" : String(device.icon).startsWith("audio") ? "headphones" : "bluetooth"
            title: device.name
            selected: device.connected
            busy: device.state === BluetoothDeviceState.Connecting || device.state === BluetoothDeviceState.Disconnecting
            action: device.connected ? "Desconectar" : ""
            caption: device.state === BluetoothDeviceState.Connecting ? "Conectando…"
                : device.state === BluetoothDeviceState.Disconnecting ? "Desconectando…"
                : !device.connected ? "Sin conectar"
                : followed && buds.report ? "Izquierdo " + buds.left.level + " % · derecho " + buds.right.level + " %"
                : device.batteryAvailable ? "Conectado · " + Math.round(device.battery * 100) + " % de batería" : "Conectado"
            onActionClicked: entry.device.disconnect()
            onClicked: {
                if (!entry.device.connected)
                    entry.device.connect()
                else if (entry.followed)
                    page.shell.openPanel("details")
            }
        }
    }
}
