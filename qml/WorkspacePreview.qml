pragma ComponentBehavior: Bound

import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "tokens.js" as Tokens

// The windows of a workspace in small, each in its place, as it
// looked when the overview opened. One capture per window and no more: following them,
// even once a second, keeps the whole island drawing. Until its picture comes,
// or if it does not, a window is a plain pane.
Item {
    id: preview

    required property var shell
    // See Logic.workspaceWindows.
    property var windows: []
    property color ink: shell.themeOnSurface

    clip: true

    Repeater {
        model: preview.windows
        delegate: Rectangle {
            id: pane
            required property var modelData
            readonly property var toplevel: Hyprland.toplevels.values.find(entry => entry.address === modelData.address) ?? null
            x: Math.round(modelData.x * preview.width)
            y: Math.round(modelData.y * preview.height)
            width: Math.max(2, Math.round(modelData.width * preview.width))
            height: Math.max(2, Math.round(modelData.height * preview.height))
            radius: 2
            color: Qt.rgba(preview.ink.r, preview.ink.g, preview.ink.b, 0.14)

            // Drawn larger and scaled down with mipmaps: straight from the
            // window's size its text would be a scatter of dots.
            ScreencopyView {
                width: 4 * pane.width
                height: 4 * pane.height
                scale: 0.25
                transformOrigin: Item.TopLeft
                layer.enabled: hasContent
                layer.smooth: true
                layer.mipmap: true
                captureSource: pane.toplevel?.wayland ?? null
                live: false
                opacity: hasContent ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
            }
        }
    }
}
