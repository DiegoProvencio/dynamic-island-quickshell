import QtQuick

// Base of the island's views: shown while `shell.mode` is `modeName`, kept
// visible until it has faded out.
Item {
    id: modeView

    // The EarbudIsland root: state, colours and actions.
    required property var shell
    property string modeName
    readonly property bool activeContent: shell.mode === modeName
    property int fadeDuration: 180

    visible: activeContent || opacity > 0
    enabled: activeContent
    opacity: activeContent ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: modeView.fadeDuration; easing.type: Easing.OutCubic } }
}
