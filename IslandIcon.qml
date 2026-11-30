pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// Crisp vector glyphs drawn on a 24×24 grid and scaled to `size`.
// Using Shapes instead of text glyphs keeps the icons centred and sharp
// regardless of the installed fonts.
Item {
    id: icon

    property string name: "play"
    property real size: 18
    property color color: "white"

    readonly property var glyphs: ({
        "play": {
            fill: "M8.2 5.4v13.2c0 .82.9 1.32 1.6.88l10.1-6.6a1.05 1.05 0 0 0 0-1.76L9.8 4.52c-.7-.44-1.6.06-1.6.88z",
            stroke: ""
        },
        "pause": {
            fill: "M7.2 4.8h2.6c.66 0 1.2.54 1.2 1.2v12c0 .66-.54 1.2-1.2 1.2H7.2c-.66 0-1.2-.54-1.2-1.2V6c0-.66.54-1.2 1.2-1.2zM14.2 4.8h2.6c.66 0 1.2.54 1.2 1.2v12c0 .66-.54 1.2-1.2 1.2h-2.6c-.66 0-1.2-.54-1.2-1.2V6c0-.66.54-1.2 1.2-1.2z",
            stroke: ""
        },
        "next": {
            fill: "M4.6 6.6v10.8c0 .86.96 1.36 1.66.87l7.7-5.4a1.06 1.06 0 0 0 0-1.74l-7.7-5.4c-.7-.49-1.66.01-1.66.87zM12.6 6.6v10.8c0 .86.96 1.36 1.66.87l7.7-5.4a1.06 1.06 0 0 0 0-1.74l-7.7-5.4c-.7-.49-1.66.01-1.66.87z",
            stroke: ""
        },
        "previous": {
            fill: "M19.4 6.6v10.8c0 .86-.96 1.36-1.66.87l-7.7-5.4a1.06 1.06 0 0 1 0-1.74l7.7-5.4c.7-.49 1.66.01 1.66.87zM11.4 6.6v10.8c0 .86-.96 1.36-1.66.87l-7.7-5.4a1.06 1.06 0 0 1 0-1.74l7.7-5.4c.7-.49 1.66.01 1.66.87z",
            stroke: ""
        },
        "volumeLow": {
            fill: "M4.5 9.2h2.8l4.1-3.5c.5-.42 1.25-.07 1.25.58v11.44c0 .65-.75 1-1.25.58L7.3 14.8H4.5c-.66 0-1.2-.54-1.2-1.2v-3.2c0-.66.54-1.2 1.2-1.2z",
            stroke: "M16 9.4a3.7 3.7 0 0 1 0 5.2"
        },
        "volumeHigh": {
            fill: "M3.5 9.2h2.8l4.1-3.5c.5-.42 1.25-.07 1.25.58v11.44c0 .65-.75 1-1.25.58L6.3 14.8H3.5c-.66 0-1.2-.54-1.2-1.2v-3.2c0-.66.54-1.2 1.2-1.2z",
            stroke: "M15 9.4a3.7 3.7 0 0 1 0 5.2M17.9 6.6a7.6 7.6 0 0 1 0 10.8"
        },
        "volumeMute": {
            fill: "M3.5 9.2h2.8l4.1-3.5c.5-.42 1.25-.07 1.25.58v11.44c0 .65-.75 1-1.25.58L6.3 14.8H3.5c-.66 0-1.2-.54-1.2-1.2v-3.2c0-.66.54-1.2 1.2-1.2z",
            stroke: "M15.6 9.6l4.8 4.8M20.4 9.6l-4.8 4.8"
        },
        "brightness": {
            fill: "M12 8a4 4 0 1 1 0 8a4 4 0 1 1 0-8z",
            stroke: "M12 2.6v1.8M12 19.6v1.8M2.6 12h1.8M19.6 12h1.8M5.35 5.35l1.27 1.27M17.38 17.38l1.27 1.27M5.35 18.65l1.27-1.27M17.38 6.62l1.27-1.27"
        },
        "bolt": {
            fill: "M13.4 2.5 5.7 13.1c-.3.42 0 1 .52 1H11l-1.05 7.3c-.08.55.62.84.95.4l7.7-10.6c.3-.42 0-1-.52-1H13.1l1.25-7.3c.08-.55-.62-.84-.95-.4z",
            stroke: ""
        },
        "music": {
            fill: "M12 3.6v9.95a3.9 3.9 0 1 0 1.9 3.35V7.6h3.6c.66 0 1.2-.54 1.2-1.2V4.8c0-.66-.54-1.2-1.2-1.2z",
            stroke: ""
        }
    })

    readonly property var glyph: glyphs[name] || glyphs["play"]

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Shape {
        width: 24
        height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: icon.color
            PathSvg { path: icon.glyph.fill }
        }

        ShapePath {
            strokeWidth: icon.glyph.stroke.length > 0 ? 1.9 : -1
            strokeColor: icon.glyph.stroke.length > 0 ? icon.color : "transparent"
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.glyph.stroke.length > 0 ? icon.glyph.stroke : "M0 0" }
        }
    }
}
