import QtQuick
import "tokens.js" as Tokens

// A page of the control centre: a way back, its title and, if the service can
// be turned off, its switch. The content goes below: first a card with what is
// in use, then the rest. The panel is as tall as `contentHeight` asks, up to
// the main page's height.
Item {
    id: page

    required property var shell
    property string title: ""
    property bool switchable: false
    property bool checked: false
    // Shown instead of the content when there is none.
    property string emptyText: ""
    property string emptyIcon: ""
    property real contentHeight: 0
    readonly property real wanted: body.y + (emptyText !== "" ? nothing.height : contentHeight) + Tokens.space.panel
    onWantedChanged: if (!settling.running) report()
    // The card takes the page's height once the main one has gone: before, it
    // would be seen cut through its rows.
    Timer { id: settling; interval: Tokens.time.handover; running: true; onTriggered: page.report() }
    // Not while it slides out; and again if it is called back before it is gone.
    function report() {
        if (shell.controlPage !== "")
            shell.controlPageHeight = wanted
    }
    Connections {
        target: page.shell
        function onControlPageChanged() { if (!settling.running) page.report() }
    }
    default property alias content: body.data

    signal toggled()

    // In the two columns of the rows below: their icons and their names.
    Rectangle {
        anchors.fill: back
        radius: width / 2
        antialiasing: true
        color: Qt.rgba(page.shell.themeOnSurface.r, page.shell.themeOnSurface.g, page.shell.themeOnSurface.b, 0.09)
    }
    IslandButton {
        id: back
        x: Tokens.space.panel + 30 - width / 2
        y: 16
        icon: "chevronLeft"
        iconSize: 17
        label: page.shell.tr("Back to the control centre")
        foreground: page.shell.themeOnSurface
        onClicked: page.shell.controlPage = ""
    }
    Text {
        textFormat: Text.PlainText
        x: Tokens.space.panel + 60
        anchors.verticalCenter: back.verticalCenter
        text: page.title
        color: page.shell.themeOnSurface
        font.family: page.shell.uiFont
        font.pixelSize: Tokens.text.title
        font.weight: Font.DemiBold
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: page.shell.controlPage = ""
        }
    }
    IslandSwitch {
        shell: page.shell
        visible: page.switchable
        anchors.right: parent.right
        anchors.rightMargin: Tokens.space.panel + 11
        anchors.verticalCenter: back.verticalCenter
        label: page.title
        checked: page.checked
        onToggled: page.toggled()
    }

    Item {
        id: body
        x: Tokens.space.panel
        y: 60
        height: parent.height - y
        width: parent.width - 2 * x
        visible: page.emptyText === ""
    }
    OptionRow {
        id: nothing
        x: body.x
        y: body.y
        width: body.width
        shell: page.shell
        visible: page.emptyText !== ""
        prominent: true
        inert: true
        icon: page.emptyIcon
        title: page.emptyText
    }
}
