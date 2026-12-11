pragma ComponentBehavior: Bound

import QtQuick

// Month calendar, Monday first. Scroll or use the arrows to change month;
// click the title to return to today.
Item {
    id: calendar

    required property var shell

    property int monthOffset: 0
    readonly property date firstDay: new Date(shell.now.getFullYear(), shell.now.getMonth() + monthOffset, 1)
    readonly property int leadingDays: (firstDay.getDay() + 6) % 7
    readonly property color accent: shell.toneFor("#ff453a")

    onMonthOffsetChanged: monthFade.restart()
    NumberAnimation { id: monthFade; target: grid; property: "opacity"; from: 0.15; to: 1; duration: 240; easing.type: Easing.OutCubic }

    MouseArea {
        anchors.fill: parent
        property real accumulated: 0
        onWheel: (wheel) => {
            accumulated += wheel.angleDelta.y
            if (Math.abs(accumulated) < 120)
                return
            calendar.monthOffset += accumulated > 0 ? -1 : 1
            accumulated = 0
        }
    }

    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
        height: 32

        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 6
            text: {
                const name = calendar.shell.formatDate(calendar.firstDay, "MMMM yyyy")
                return name.charAt(0).toUpperCase() + name.slice(1)
            }
            color: calendar.shell.themeOnSurface
            font.family: calendar.shell.uiFont
            font.pixelSize: 18
            font.weight: Font.DemiBold
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: calendar.monthOffset = 0
            }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            IslandButton {
                icon: "chevronLeft"; label: "Mes anterior"
                foreground: calendar.shell.themeOnSurface
                onClicked: calendar.monthOffset -= 1
            }
            IslandButton {
                icon: "chevronRight"; label: "Mes siguiente"
                foreground: calendar.shell.themeOnSurface
                onClicked: calendar.monthOffset += 1
            }
            IslandButton {
                icon: "sliders"; label: "Centro de control"
                foreground: calendar.shell.themeOnSurface
                onClicked: calendar.shell.openPanel("control")
            }
        }
    }

    Row {
        id: weekdays
        anchors { left: parent.left; right: parent.right; top: header.bottom; leftMargin: 20; rightMargin: 20; topMargin: 8 }
        height: 20
        Repeater {
            model: ["L", "M", "X", "J", "V", "S", "D"]
            delegate: Text {
                textFormat: Text.PlainText
                required property string modelData
                width: weekdays.width / 7
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: calendar.shell.themeOnSurfaceVariant
                font.family: calendar.shell.uiFont
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }
    }

    Grid {
        id: grid
        anchors { left: parent.left; right: parent.right; top: weekdays.bottom; bottom: parent.bottom; leftMargin: 20; rightMargin: 20; bottomMargin: 14; topMargin: 2 }
        columns: 7

        Repeater {
            model: 42
            delegate: Item {
                id: cell
                required property int index
                readonly property date day: new Date(calendar.firstDay.getFullYear(), calendar.firstDay.getMonth(),
                    1 - calendar.leadingDays + index)
                readonly property bool inMonth: day.getMonth() === calendar.firstDay.getMonth()
                readonly property bool today: day.toDateString() === calendar.shell.now.toDateString()
                width: grid.width / 7
                height: grid.height / 6

                Rectangle {
                    anchors.centerIn: parent
                    width: 30; height: 30; radius: 15
                    antialiasing: true
                    visible: cell.today
                    color: calendar.accent
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: cell.day.getDate()
                    color: cell.today
                        ? (calendar.shell.tideTheme ? "white" : calendar.shell.themeSurfaceLow)
                        : cell.index % 7 >= 5 ? calendar.shell.themeOnSurfaceVariant : calendar.shell.themeOnSurface
                    opacity: cell.inMonth || cell.today ? 1 : 0.28
                    font.family: calendar.shell.uiFont
                    font.pixelSize: 13
                    font.weight: cell.today ? Font.Bold : Font.Medium
                    font.features: { "tnum": 1 }
                }
            }
        }
    }
}
