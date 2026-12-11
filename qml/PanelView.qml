import QtQuick

// Host for one large panel. The content keeps its final size while the island
// morphs around it, and only exists while it can be seen.
Item {
    id: view

    property bool active: false
    property Component content

    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: parent.top
    visible: opacity > 0
    enabled: active
    opacity: active ? 1 : 0
    scale: active ? 1 : 0.95
    transformOrigin: Item.Top

    Behavior on opacity { NumberAnimation { duration: view.active ? 260 : 130; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }

    Loader {
        anchors.fill: parent
        active: view.visible
        sourceComponent: view.content
    }
}
