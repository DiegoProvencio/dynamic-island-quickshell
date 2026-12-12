pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Networking
import QtQuick
import "tokens.js" as Tokens

// The Wi-Fi network in use and the others in range. A saved or open one
// connects with a click; a new one with a password asks for it in its own row.
ControlPage {
    id: page

    title: "Wi-Fi"
    switchable: !shell.system.wifiBlocked
    checked: shell.system.wifiEnabled
    onToggled: shell.system.setWifiEnabled(!checked)
    emptyText: shell.system.wifiBlocked ? "El Wi-Fi está bloqueado"
        : !shell.system.wifiEnabled ? "El Wi-Fi está desactivado"
        : shell.system.wifiNetworks.length === 0 ? "Buscando redes…" : ""
    emptyIcon: "wifi"

    readonly property var current: shell.system.wifiNetworks.find(network => network.connected) ?? null
    readonly property var others: shell.system.wifiNetworks.filter(network => !network.connected)
    // Networks come and go with every scan: the panel only grows with them.
    property int seen: 0
    onOthersChanged: seen = Math.max(seen, others.length)
    contentHeight: (current ? card.height : 0) + (seen > 0 ? heading.height + 50 * seen - 2 : 0)

    // Network whose password is being typed, and the last one that failed.
    property string asking: ""
    property string failed: ""
    // Typing must not be cut short by the island folding.
    onAskingChanged: shell.panelBusy = asking !== ""
    Component.onDestruction: {
        shell.panelBusy = false
        shell.system.wifiScanning = false
    }
    Component.onCompleted: shell.system.wifiScanning = true

    function signalName(network) {
        return ["Señal débil", "Señal media", "Buena señal"][shell.system.wifiLevel(network)]
    }
    function needsPassword(network) {
        return ![WifiSecurityType.Open, WifiSecurityType.Owe].includes(network.security)
    }
    // Company and university networks need a user, a certificate…
    function isEnterprise(network) {
        return [WifiSecurityType.Wpa2Eap, WifiSecurityType.WpaEap, WifiSecurityType.Wpa3SuiteB192,
            WifiSecurityType.DynamicWep, WifiSecurityType.Leap].includes(network.security)
    }

    OptionRow {
        id: card
        readonly property var network: page.current
        width: parent.width
        visible: network !== null
        shell: page.shell
        prominent: true
        inert: true
        icon: "wifi"
        title: network?.name ?? ""
        selected: true
        busy: network?.stateChanging ?? false
        action: "Desconectar"
        caption: busy ? "Desconectando…" : network ? "Conectada · " + page.signalName(network).toLowerCase() : ""
        onActionClicked: network.disconnect()
    }
    SectionLabel {
        id: heading
        shell: page.shell
        y: card.visible ? card.height : 0
        visible: page.others.length > 0
        text: card.visible ? "Otras redes" : "Redes disponibles"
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
        // Keeps the rows, and the text being typed, when the order changes.
        model: ScriptModel { values: page.others }
        delegate: Item {
            id: entry
            required property int index
            required property var modelData
            readonly property var network: modelData
            readonly property bool asked: page.asking === network.name
            width: list.width
            height: row.height + (asked ? 46 : 0)
            Behavior on height { NumberAnimation { duration: Tokens.time.base; easing.type: Easing.OutCubic } }
            clip: true
            // The field opens below the row: keep it in sight.
            onHeightChanged: if (asked) list.positionViewAtIndex(index, ListView.Contain)

            function submit() {
                if (field.text.length < 8)
                    return
                page.failed = ""
                network.connectWithPsk(field.text)
                page.asking = ""
            }

            Connections {
                target: entry.network
                function onConnectionFailed() { page.failed = entry.network.name }
                function onConnectedChanged() { if (entry.network.connected) page.failed = "" }
            }

            OptionRow {
                id: row
                width: parent.width
                shell: page.shell
                icon: "wifi"
                title: entry.network.name
                locked: page.needsPassword(entry.network)
                busy: entry.network.stateChanging
                captionColor: page.failed === entry.network.name ? page.shell.toneFor(Tokens.tone.red) : page.shell.themeOnSurfaceVariant
                caption: entry.network.stateChanging ? "Conectando…"
                    : page.failed === entry.network.name ? "No se pudo conectar"
                    : page.isEnterprise(entry.network) && !entry.network.known ? "Requiere usuario: configúrala en los ajustes"
                    : entry.network.known ? "Guardada"
                    : page.signalName(entry.network)
                onClicked: {
                    if (entry.network.known && page.failed !== entry.network.name || !page.needsPassword(entry.network))
                        entry.network.connect()
                    else if (!page.isEnterprise(entry.network))
                        page.asking = entry.asked ? "" : entry.network.name
                }
            }

            Item {
                visible: entry.asked
                x: 11
                anchors.top: row.bottom
                anchors.topMargin: 4
                width: parent.width - 22
                height: 36

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: join.left
                    anchors.rightMargin: 8
                    height: parent.height
                    radius: height / 2
                    antialiasing: true
                    color: Qt.rgba(1, 1, 1, 0.1)
                    border.width: 1
                    border.color: page.shell.toneFor(Tokens.tone.blue)

                    TextInput {
                        id: field
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        color: page.shell.themeOnSurface
                        selectionColor: page.shell.toneFor(Tokens.tone.blue)
                        font.family: page.shell.uiFont
                        font.pixelSize: Tokens.text.body
                        Accessible.name: "Contraseña de " + entry.network.name
                        onAccepted: entry.submit()
                        Keys.onEscapePressed: page.asking = ""
                        onVisibleChanged: {
                            text = ""
                            if (visible)
                                forceActiveFocus()
                        }

                        Text {
                            textFormat: Text.PlainText
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: field.text === ""
                            text: "Contraseña"
                            color: page.shell.themeOnSurfaceVariant
                            font: field.font
                        }
                    }
                }
                Chip {
                    id: join
                    shell: page.shell
                    anchors.right: parent.right
                    height: parent.height
                    text: "Conectar"
                    accented: field.text.length >= 8
                    opacity: accented ? 1 : 0.6
                    onClicked: entry.submit()
                }
            }
        }
    }
}
