pragma ComponentBehavior: Bound

import Quickshell.Widgets
import QtQuick
import "tokens.js" as Tokens

// A workspace's screen in small, for the overview: the wallpaper and its
// windows on it. An empty one is only the wallpaper, in shadow.
ClippingRectangle {
    id: screen

    required property var shell
    property int workspace: 0
    property bool current: false
    property bool empty: false
    // The pointer is on its tile.
    property bool lit: false
    property point pointer: Qt.point(-1, -1)
    readonly property var toplevel: preview.toplevel
    readonly property bool papered: shell.wallpaper !== ""

    antialiasing: true
    // Without the wallpaper, darker than its tile.
    color: papered ? "black" : empty && !current ? "transparent" : Qt.rgba(0, 0, 0, current ? 0.55 : 0.2)

    Image {
        anchors.fill: parent
        source: screen.shell.wallpaper
        // The same size as the one kept decoded (see EarbudIsland).
        sourceSize.width: 512
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        mipmap: true
    }
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: !screen.papered || !screen.empty || screen.current ? 0 : screen.lit ? 0.15 : 0.45
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
    }
    WorkspacePreview {
        id: preview
        pointer: screen.lit ? Qt.point(screen.pointer.x - x, screen.pointer.y - y) : Qt.point(-1, -1)
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height * screen.shell.screenRatio)
        height: width / screen.shell.screenRatio
        shell: screen.shell
        windows: screen.shell.workspaceWindows[screen.workspace] ?? []
    }
}
