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
        },
        "wifi": {
            fill: "M12 17.2a1.7 1.7 0 1 1 0 3.4a1.7 1.7 0 1 1 0-3.4z",
            stroke: "M2.8 9.6a13.4 13.4 0 0 1 18.4 0M6 13.2a8.8 8.8 0 0 1 12 0"
        },
        "bluetooth": {
            fill: "",
            stroke: "M6.8 7.4l10.4 9.2L12 21V3l5.2 4.4L6.8 16.6"
        },
        "moon": {
            fill: "M20.2 14.3A8.6 8.6 0 0 1 9.7 3.8a.7.7 0 0 0-.95-.85A9.6 9.6 0 1 0 21.05 15.25a.7.7 0 0 0-.85-.95z",
            stroke: ""
        },
        "sunset": {
            fill: "M6.6 16a5.4 5.4 0 0 1 10.8 0z",
            stroke: "M2.8 16h18.4M7 20h10M12 4v3M4.6 8.6l1.7 1.7M19.4 8.6l-1.7 1.7"
        },
        "coffee": {
            fill: "M4.5 9h12v6.2a4.3 4.3 0 0 1-4.3 4.3H8.8a4.3 4.3 0 0 1-4.3-4.3z",
            stroke: "M16.5 10.6h1.2a2.6 2.6 0 0 1 0 5.2h-1.3M8 3.2v2.4M12.6 3.2v2.4"
        },
        "mic": {
            fill: "M12 2.8a3.2 3.2 0 0 1 3.2 3.2v5.4a3.2 3.2 0 0 1-6.4 0V6A3.2 3.2 0 0 1 12 2.8z",
            stroke: "M5.6 11.2a6.4 6.4 0 0 0 12.8 0M12 17.8v3.2"
        },
        "micOff": {
            fill: "M12 2.8a3.2 3.2 0 0 1 3.2 3.2v5.4a3.2 3.2 0 0 1-6.4 0V6A3.2 3.2 0 0 1 12 2.8z",
            stroke: "M5.6 11.2a6.4 6.4 0 0 0 12.8 0M12 17.8v3.2M3.6 3.6l16.8 16.8"
        },
        "gauge": {
            fill: "M12 13.4a1.9 1.9 0 1 1 0 3.8a1.9 1.9 0 1 1 0-3.8z",
            stroke: "M5.2 19a9.2 9.2 0 1 1 13.6 0M13 14.2l3.2-4.4"
        },
        "leaf": {
            fill: "M19.8 4.2c.5 9.2-2.6 14.2-8.4 14.2a5.6 5.6 0 0 1-5.6-5.6c0-5.6 5.4-8.2 14-8.6z",
            stroke: "M4.2 20.4c1.4-3.8 4-6.6 7.4-8.4"
        },
        "calendar": {
            fill: "",
            stroke: "M6.4 5h11.2a2.6 2.6 0 0 1 2.6 2.6v9.8a2.6 2.6 0 0 1-2.6 2.6H6.4a2.6 2.6 0 0 1-2.6-2.6V7.6A2.6 2.6 0 0 1 6.4 5zM3.8 10h16.4M8 3v3.4M16 3v3.4"
        },
        "timer": {
            fill: "",
            stroke: "M12 5.6a7.8 7.8 0 1 1 0 15.6a7.8 7.8 0 1 1 0-15.6zM12 9.4v4.2l2.6 1.6M9.6 2.6h4.8"
        },
        "hourglass": {
            fill: "M7.2 4.4h9.6c0 4-2.5 5.5-3.7 7.6c1.2 2.1 3.7 3.6 3.7 7.6H7.2c0-4 2.5-5.5 3.7-7.6c-1.2-2.1-3.7-3.6-3.7-7.6z",
            stroke: "M5.6 3.6h12.8M5.6 20.4h12.8"
        },
        "bell": {
            fill: "M12 3a6 6 0 0 1 6 6v3.6l1.6 3a1 1 0 0 1-.9 1.5H5.3a1 1 0 0 1-.9-1.5l1.6-3V9a6 6 0 0 1 6-6z",
            stroke: "M10 20.4a2.4 2.4 0 0 0 4 0"
        },
        "shuffle": {
            fill: "",
            stroke: "M3.4 7h3.2c4.6 0 6 10 10.6 10h3M3.4 17h3.2c1.6 0 2.8-1.2 3.8-2.8M13.4 9.8C14.4 8.2 15.6 7 17.2 7h3M18 4.4L20.6 7L18 9.6M18 14.4l2.6 2.6l-2.6 2.6"
        },
        "repeat": {
            fill: "",
            stroke: "M4 11.4V10a3.6 3.6 0 0 1 3.6-3.6h12M17 3.6l2.8 2.8L17 9.2M20 12.6V14a3.6 3.6 0 0 1-3.6 3.6h-12M7 20.4l-2.8-2.8L7 14.8"
        },
        "repeatOne": {
            fill: "",
            stroke: "M4 11.4V10a3.6 3.6 0 0 1 3.6-3.6h12M17 3.6l2.8 2.8L17 9.2M20 12.6V14a3.6 3.6 0 0 1-3.6 3.6h-12M7 20.4l-2.8-2.8L7 14.8M11 10.6l1.4-.8v4.6"
        },
        "lyrics": {
            fill: "",
            stroke: "M4 6h16M4 11h10M4 16h13"
        },
        "sliders": {
            fill: "M8.4 5a2.6 2.6 0 1 1 0 5.2a2.6 2.6 0 1 1 0-5.2zM15.6 13.8a2.6 2.6 0 1 1 0 5.2a2.6 2.6 0 1 1 0-5.2z",
            stroke: "M3.4 7.6h3M12 7.6h8.6M3.4 16.4h8.6M19 16.4h1.6"
        },
        "chevronLeft": {
            fill: "",
            stroke: "M14.6 5.8L8.4 12l6.2 6.2"
        },
        "chevronRight": {
            fill: "",
            stroke: "M9.4 5.8l6.2 6.2l-6.2 6.2"
        },
        "check": {
            fill: "",
            stroke: "M5.4 12.6l4.4 4.4l8.8-9.6"
        },
        "lock": {
            fill: "M7.6 10.4h8.8c1 0 1.8.8 1.8 1.8v5.6c0 1-.8 1.8-1.8 1.8H7.6c-1 0-1.8-.8-1.8-1.8v-5.6c0-1 .8-1.8 1.8-1.8z",
            stroke: "M8.6 10.2V8a3.4 3.4 0 0 1 6.8 0v2.2"
        },
        "speaker": {
            fill: "M12 12.6a2.6 2.6 0 1 1 0 5.2a2.6 2.6 0 1 1 0-5.2zM12 6.4a1.3 1.3 0 1 1 0 2.6a1.3 1.3 0 1 1 0-2.6z",
            stroke: "M8.2 3.8h7.6c1 0 1.8.8 1.8 1.8v12.8c0 1-.8 1.8-1.8 1.8H8.2c-1 0-1.8-.8-1.8-1.8V5.6c0-1 .8-1.8 1.8-1.8z"
        },
        "screen": {
            fill: "",
            stroke: "M5.2 5h13.6c.9 0 1.6.7 1.6 1.6v8.2c0 .9-.7 1.6-1.6 1.6H5.2c-.9 0-1.6-.7-1.6-1.6V6.6c0-.9.7-1.6 1.6-1.6zM9 19.6h6"
        },
        "clock": {
            fill: "",
            stroke: "M12 3.8a8.2 8.2 0 1 1 0 16.4a8.2 8.2 0 1 1 0-16.4zM12 7.6v4.6l3 1.8"
        },
        "headphones": {
            fill: "",
            stroke: "M4.6 15.4v-2.9a7.4 7.4 0 0 1 14.8 0v2.9M4.6 14.4h1.5c.8 0 1.4.6 1.4 1.4v2.6c0 .8-.6 1.4-1.4 1.4H6c-.8 0-1.4-.6-1.4-1.4zM19.4 14.4h-1.5c-.8 0-1.4.6-1.4 1.4v2.6c0 .8.6 1.4 1.4 1.4h.1c.8 0 1.4-.6 1.4-1.4z"
        },
        "earbuds": {
            fill: "M6.6 3.4a4 4 0 0 1 1.5 7.7V18a1.7 1.7 0 0 1-3.4 0v-7.1A4 4 0 0 1 6.6 3.4zM17.4 3.4a4 4 0 0 1 1.9 7.5V18a1.7 1.7 0 0 1-3.4 0v-6.9a4 4 0 0 1 1.5-7.7z",
            stroke: ""
        },
        "close": {
            fill: "",
            stroke: "M6.4 6.4l11.2 11.2M17.6 6.4L6.4 17.6"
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
            // Shapes that overlap add up, as the two of next and previous.
            fillRule: ShapePath.WindingFill
            PathSvg { path: icon.glyph.fill.length > 0 ? icon.glyph.fill : "M0 0" }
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
