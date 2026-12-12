import QtQuick
import "tokens.js" as Tokens

// A page of the control centre: a way back, its title and, if the service can
// be turned off, its switch. The content goes below.
Item {
    id: page

    required property var shell
    property string title: ""
    property bool switchable: false
    property bool checked: false
    // Shown instead of the content when there is none.
    property string emptyText: ""
    default property alias content: body.data

    signal toggled()

    IslandButton {
        id: back
        x: Tokens.space.panel - 8
        y: 16
        icon: "chevronLeft"
        iconSize: 19
        label: "Volver al centro de control"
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
        font.pixelSize: Tokens.text.heading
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
        x: 12
        anchors.top: back.bottom
        anchors.topMargin: 10
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        width: parent.width - 2 * x
        visible: page.emptyText === ""
    }
    Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        visible: page.emptyText !== ""
        text: page.emptyText
        color: page.shell.themeOnSurfaceVariant
        font.family: page.shell.uiFont
        font.pixelSize: Tokens.text.body
        font.weight: Font.Medium
    }
}
