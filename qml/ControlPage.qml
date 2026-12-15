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
    readonly property real wanted: emptyText !== "" ? 176 : body.y + contentHeight + Tokens.space.panel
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

    IslandButton {
        id: back
        x: Tokens.space.panel - 8
        y: 16
        icon: "chevronLeft"
        iconSize: 19
        label: page.shell.tr("Back to the control centre")
        foreground: page.shell.themeOnSurface
        onClicked: page.shell.controlPage = ""
    }
    Text {
        textFormat: Text.PlainText
        anchors.left: back.right
        anchors.leftMargin: 4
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
        anchors.rightMargin: Tokens.space.panel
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
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 74
        spacing: 10
        visible: page.emptyText !== ""
        IslandIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: page.emptyIcon !== ""
            name: page.emptyIcon
            size: 28
            color: page.shell.themeOnSurfaceVariant
            opacity: 0.7
        }
        Text {
            textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter
            text: page.emptyText
            color: page.shell.themeOnSurfaceVariant
            font.family: page.shell.uiFont
            font.pixelSize: Tokens.text.body
            font.weight: Font.Medium
        }
    }
}
