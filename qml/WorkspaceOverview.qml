pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "tokens.js" as Tokens

// Expanded workspaces view: one tile per workspace with its screen in small
// (see WorkspaceScreen) and the icons of the apps open on it. Click a tile to go
// to that workspace. The focused one wears the compact pill's colours (pink while a special workspace is open on top, and
// then clicking it closes the special workspace); the empty ones recede.
Item {
    id: overview
    // The EarbudIsland root: workspaceIds, workspaceId, workspaceApps, colours.
    required property var shell

    readonly property var ids: shell.workspaceIds
    readonly property var look: shell.overviewTile

    function iconFor(appId) {
        const entry = appId ? DesktopEntries.heuristicLookup(appId) : null
        return Quickshell.iconPath(entry && entry.icon ? entry.icon : appId.toLowerCase(), true)
    }

    Grid {
        anchors.centerIn: parent
        columns: overview.shell.overviewColumns
        spacing: Tokens.overview.gap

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
                readonly property bool empty: overview.shell.workspaceEmpty(workspace)
                // Nothing to show in it, not even the wallpaper: an outline.
                readonly property bool hollow: empty && !current && !(overview.shell.overviewPreviews && overview.shell.wallpaper !== "")
                readonly property bool flying: overview.shell.workspacesFlying
                // One that travellers bring from the pill is not to come in again.
                property bool brought: flying
                onFlyingChanged: if (flying) brought = true
                readonly property real entrance: brought ? 1 : Math.max(0, Math.min(1,
                    (overview.shell.unfold * Tokens.time.unfold - index * Tokens.overview.entrance.stagger)
                    / Math.max(1, Tokens.time.unfold - index * Tokens.overview.entrance.stagger)))
                // More than three apps: two icons and "+N".
                readonly property int listed: apps.length > 3 ? 2 : apps.length
                readonly property color surfaceInk: overview.shell.themeOnSurface
                readonly property color ink: special ? overview.shell.specialAccentText
                    : current ? overview.shell.waybarActiveText : surfaceInk

                width: overview.look.width
                height: overview.look.height
                radius: Tokens.radius.tile
                antialiasing: true
                color: flying ? "transparent" : special ? overview.shell.specialAccent
                    : current ? overview.shell.waybarActive
                    : Qt.rgba(surfaceInk.r, surfaceInk.g, surfaceInk.b,
                        mouse.pressed ? 0.17 : mouse.containsMouse ? 0.13 : overview.shell.workspaceTileAlpha(workspace))
                opacity: entrance
                scale: mouse.pressed ? 0.96 : mouse.containsMouse ? 1.02 : 1
                transform: Translate { y: (1 - tile.entrance) * Tokens.overview.entrance.distance }
                // Only for the pointer: landing from the pill must not fade.
                Behavior on color { enabled: mouse.containsMouse || tile.leaving; ColorAnimation { duration: Tokens.time.quick } }
                property bool leaving: false
                Timer { id: leavingTimer; interval: Tokens.time.quick; onTriggered: tile.leaving = false }
                Behavior on scale { NumberAnimation { duration: Tokens.time.quick; easing.type: Easing.OutCubic } }

                Accessible.role: Accessible.Button
                Accessible.name: empty ? overview.shell.tr("Workspace %1, empty", workspace)
                    : overview.shell.tr("Workspace %1: %2", workspace, apps.map(app => app.name).join(", "))

                // What it shows: its screen and its apps. While it travels it is the
                // traveller that draws this, so nothing is missing when it lands.
                Item {
                    anchors.fill: parent
                    opacity: tile.flying ? 0 : 1

                    Item {
                        id: face
                        anchors.fill: parent
                        Component.onCompleted: overview.shell.placeFace(tile.index, face)
                        Component.onDestruction: overview.shell.placeFace(tile.index, null)

                        Loader {
                            id: screen
                            x: overview.look.inset ?? 0
                            y: x
                            width: parent.width - 2 * x
                            height: parent.height - y - (overview.look.strip ?? 0)
                            active: overview.shell.overviewPreviews
                            sourceComponent: WorkspaceScreen {
                                shell: overview.shell
                                workspace: tile.workspace
                                current: tile.current
                                empty: tile.empty
                                lit: mouse.containsMouse
                                pointer: Qt.point(mouse.mouseX - screen.x, mouse.mouseY - screen.y)
                                radius: Tokens.radius.tile - overview.look.inset
                            }
                        }
                        Row {
                            id: icons
                            readonly property real size: overview.shell.overviewPreviews ? 17 : 21
                            x: overview.shell.overviewPreviews ? tile.width - width - 11 : 10
                            y: overview.shell.overviewPreviews ? overview.look.y - height / 2 : tile.height - height - 11
                            spacing: 2
                            transform: Rise { shell: overview.shell; step: 1 }

                            Repeater {
                                model: tile.listed
                                delegate: Item {
                                    id: app
                                    required property int index
                                    readonly property var entry: tile.apps[index]
                                    readonly property string source: entry ? overview.iconFor(entry.appId) : ""
                                    width: icons.size; height: width

                                    Image {
                                        anchors.fill: parent
                                        source: app.source
                                        sourceSize: Qt.size(48, 48)
                                        asynchronous: true
                                        smooth: true
                                        mipmap: true
                                    }
                                    // No icon: the app's initial.
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: 6
                                        visible: app.source === ""
                                        color: Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, 0.16)
                                        Text {
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: app.entry ? app.entry.name.charAt(0) : ""
                                            color: tile.ink
                                            font.family: overview.shell.uiFont
                                            font.pixelSize: Tokens.text.caption
                                            font.weight: Font.Bold
                                        }
                                    }
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: tile.apps.length > tile.listed
                                leftPadding: 2
                                textFormat: Text.PlainText
                                text: "+" + (tile.apps.length - tile.listed)
                                color: tile.ink
                                font.family: overview.shell.uiFont
                                font.pixelSize: Tokens.text.caption
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b,
                        mouse.containsMouse ? 0.42 : 0.12)
                    opacity: tile.hollow && !tile.flying ? 1 : 0
                    visible: opacity > 0
                    antialiasing: true
                    Behavior on opacity { enabled: !tile.flying; NumberAnimation { duration: Tokens.time.base } }
                    Behavior on border.color { ColorAnimation { duration: Tokens.time.quick } }
                }
                Text {
                    x: Math.max(10, overview.look.x - width / 2)
                    y: overview.look.y - height / 2
                    textFormat: Text.PlainText
                    text: overview.shell.workspaceLabel(tile.workspace)
                    color: tile.ink
                    visible: !tile.flying
                    opacity: tile.current || mouse.containsMouse ? 1 : overview.shell.workspaceInkAlpha(tile.workspace)
                    Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
                    font.family: overview.shell.labelFont
                    font.pixelSize: overview.look.label
                    font.weight: Font.Bold
                }

                // A click on one of its windows goes to it.
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onExited: {
                        tile.leaving = true
                        leavingTimer.restart()
                    }
                    cursorShape: Qt.PointingHandCursor
                    onClicked: overview.shell.overviewPick(tile.workspace, (screen.item as WorkspaceScreen)?.toplevel ?? null)
                }
            }
        }
    }
}
