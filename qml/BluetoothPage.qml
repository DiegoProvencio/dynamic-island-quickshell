pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Bluetooth
import QtQuick

// Paired devices: click one to connect it.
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
            width: list.width
            shell: page.shell
            icon: String(device.icon).startsWith("audio") ? "headphones" : "bluetooth"
            title: device.name
            selected: device.connected
            busy: device.state === BluetoothDeviceState.Connecting || device.state === BluetoothDeviceState.Disconnecting
            action: device.connected ? "Desconectar" : ""
            caption: device.state === BluetoothDeviceState.Connecting ? "Conectando…"
                : device.state === BluetoothDeviceState.Disconnecting ? "Desconectando…"
                : !device.connected ? "Sin conectar"
                : device.batteryAvailable ? "Conectado · " + Math.round(device.battery * 100) + " % de batería" : "Conectado"
            onActionClicked: entry.device.disconnect()
            onClicked: if (!entry.device.connected) entry.device.connect()
        }
    }
}
