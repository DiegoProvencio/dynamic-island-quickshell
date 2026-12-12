pragma ComponentBehavior: Bound

import Quickshell
import QtQuick

// Where the sound goes.
ControlPage {
    id: page

    title: "Salida de sonido"
    emptyText: shell.system.sinks.length === 0 ? "No hay salidas de sonido" : ""

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: page.shell.system.sinks }
        delegate: OptionRow {
            id: entry
            required property var modelData
            width: list.width
            shell: page.shell
            icon: page.shell.system.sinkIcon(modelData)
            title: page.shell.system.sinkName(modelData)
            selected: page.shell.system.sink === modelData
            onClicked: page.shell.system.chooseSink(entry.modelData)
        }
    }
}
