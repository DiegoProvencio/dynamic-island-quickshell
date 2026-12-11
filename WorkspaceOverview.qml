pragma ComponentBehavior: Bound

import QtQuick

// Expanded workspaces view: one tile per workspace with the apps open on it.
// Click a tile to go to that workspace. The focused one wears the compact
// pill's colours (pink while a special workspace is open on top, and then
// clicking it closes the special workspace).
Item {
    id: overview
    // The EarbudIsland root: workspaceIds, workspaceId, workspaceApps, colours.
    required property var shell

    readonly property var ids: shell.workspaceIds

    Grid {
        anchors.centerIn: parent
        columns: overview.shell.overviewColumns
        spacing: 8

        // A count, not the ids array: the array is rebuilt on every switch,
        // and a new model would recreate the tiles under the pointer.
        Repeater {
            model: overview.ids.length
            delegate: Rectangle {
                id: tile
                required property int index
                readonly property int workspace: overview.ids[index] ?? 0
                readonly property bool current: workspace === overview.shell.workspaceId
                readonly property bool special: current && overview.shell.specialOpen
                readonly property var apps: overview.shell.workspaceApps[workspace] || []
                // More than three apps: two names and "+N".
                readonly property int listed: apps.length > 3 ? 2 : apps.length
                readonly property color surfaceInk: overview.shell.themeOnSurface
                readonly property color ink: special ? overview.shell.specialAccentText
                    : current ? overview.shell.waybarActiveText : surfaceInk
                readonly property color softInk: current ? ink : overview.shell.themeOnSurfaceVariant

                width: 84
                height: 92
                radius: 20
                antialiasing: true
                color: special ? overview.shell.specialAccent
                    : current ? overview.shell.waybarActive
                    : Qt.rgba(surfaceInk.r, surfaceInk.g, surfaceInk.b,
                        mouse.pressed ? 0.16 : mouse.containsMouse ? 0.12 : 0.06)
                scale: mouse.pressed ? 0.96 : 1
                Behavior on color { ColorAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 2 } }

                Text {
                    x: 12
                    y: 8
                    textFormat: Text.PlainText
                    text: overview.shell.workspaceLabel(tile.workspace)
                    color: tile.ink
                    font.family: "Noto Sans CJK JP"
                    font.pixelSize: 20
                    font.weight: Font.Bold
                }

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    anchors.bottomMargin: 10
                    spacing: 1

                    Repeater {
                        model: tile.listed
                        delegate: Text {
                            required property int index
                            readonly property var app: tile.apps[index]
                            width: parent.width
                            textFormat: Text.PlainText
                            text: app ? app.name + (app.count > 1 ? " ×" + app.count : "") : ""
                            color: tile.softInk
                            font.family: overview.shell.uiFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }
                    Text {
                        visible: tile.apps.length > tile.listed
                        textFormat: Text.PlainText
                        text: "+" + (tile.apps.length - tile.listed)
                        color: tile.softInk
                        opacity: 0.75
                        font.family: overview.shell.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                    Text {
                        visible: overview.shell.workspaceAppsReady && tile.apps.length === 0
                        textFormat: Text.PlainText
                        text: "Vacío"
                        color: tile.softInk
                        opacity: 0.55
                        font.family: overview.shell.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: overview.shell.overviewPick(tile.workspace)
                }
            }
        }
    }
}
