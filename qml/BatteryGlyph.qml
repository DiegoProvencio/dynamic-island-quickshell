import QtQuick

// Small horizontal battery: outlined body, terminal cap and a level fill.
Item {
    id: glyph

    property real level: -1          // 0–100, negative when unknown
    property color fillColor: "#7ee08a"
    property color outlineColor: "white"

    readonly property bool known: level >= 0

    implicitWidth: 24
    implicitHeight: 12

    Rectangle {
        id: body
        x: 0
        width: parent.width - 2.5
        height: parent.height
        radius: height * 0.32
        color: "transparent"
        border.width: 1.2
        border.color: Qt.rgba(glyph.outlineColor.r, glyph.outlineColor.g, glyph.outlineColor.b, 0.42)
        antialiasing: true

        Rectangle {
            x: 2.2
            y: 2.2
            height: parent.height - 4.4
            width: glyph.known
                ? Math.max(height * 0.6, (parent.width - 4.4) * Math.max(0, Math.min(100, glyph.level)) / 100)
                : 0
            radius: Math.max(1, parent.radius - 2)
            color: glyph.fillColor
            antialiasing: true
            Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 320 } }
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: body.width + 0.6
        width: 1.9
        height: parent.height * 0.4
        radius: 1
        color: Qt.rgba(glyph.outlineColor.r, glyph.outlineColor.g, glyph.outlineColor.b, 0.42)
        antialiasing: true
    }
}
