import QtQuick

// Host for one large panel. The content only exists while it can be seen.
ModeView {
    id: view

    property Component content

    // Comes forward as it enters, and simply fades on the way out.
    scale: activeContent ? 0.97 + 0.03 * presence : 1
    transformOrigin: Item.Top

    Loader {
        anchors.fill: parent
        active: view.visible
        sourceComponent: view.content
    }
}
