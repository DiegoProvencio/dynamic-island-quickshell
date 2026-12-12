pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// Month calendar, Monday first, with only the weeks the month has (the panel
// grows and shrinks with them). Scroll or use the arrows to change month.
Item {
    id: calendar

    required property var shell

    property int monthOffset: 0
    // The month sliding out and the side the new one comes from (1: right).
    property int previousOffset: 0
    property int direction: 1
    property real slide: 1
    readonly property date month: monthAt(monthOffset)

    function monthAt(offset) {
        return new Date(shell.now.getFullYear(), shell.now.getMonth() + offset, 1)
    }
    function go(offset) {
        if (offset === monthOffset)
            return
        previousOffset = monthOffset
        direction = offset > monthOffset ? 1 : -1
        monthOffset = offset
        slideAnimation.restart()
    }
    NumberAnimation { id: slideAnimation; target: calendar; property: "slide"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }

    function reportRows() {
        shell.calendarRows = Logic.monthGrid(month.getFullYear(), month.getMonth()).rows
    }
    onMonthChanged: reportRows()
    Component.onCompleted: reportRows()

    MouseArea {
        anchors.fill: parent
        property real accumulated: 0
        onWheel: (wheel) => {
            accumulated += wheel.angleDelta.y
            if (Math.abs(accumulated) < 120)
                return
            calendar.go(calendar.monthOffset + (accumulated > 0 ? -1 : 1))
            accumulated = 0
        }
    }

    Item {
        id: header
        x: Tokens.space.panel
        y: 18
        width: parent.width - 2 * x
        height: 32

        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            x: 6
            text: {
                const name = calendar.shell.formatDate(calendar.month, "MMMM yyyy")
                return name.charAt(0).toUpperCase() + name.slice(1)
            }
            color: calendar.shell.themeOnSurface
            font.family: calendar.shell.uiFont
            font.pixelSize: Tokens.text.heading
            font.weight: Font.DemiBold
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Chip {
                shell: calendar.shell
                anchors.verticalCenter: parent.verticalCenter
                height: 26
                text: "Hoy"
                label: "Volver al mes actual"
                opacity: calendar.monthOffset !== 0 ? 1 : 0
                enabled: calendar.monthOffset !== 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
                onClicked: calendar.go(0)
            }
            IslandButton {
                icon: "chevronLeft"; label: "Mes anterior"
                foreground: calendar.shell.themeOnSurface
                onClicked: calendar.go(calendar.monthOffset - 1)
            }
            IslandButton {
                icon: "chevronRight"; label: "Mes siguiente"
                foreground: calendar.shell.themeOnSurface
                onClicked: calendar.go(calendar.monthOffset + 1)
            }
            IslandButton {
                icon: "sliders"; iconSize: 18
                label: "Centro de control"
                foreground: calendar.shell.themeOnSurface
                onClicked: calendar.shell.openPanel("control")
            }
        }
    }

    Row {
        id: weekdays
        x: Tokens.space.panel
        anchors.top: header.bottom
        anchors.topMargin: 10
        width: parent.width - 2 * x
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
                font.pixelSize: Tokens.text.caption
                font.weight: Font.DemiBold
            }
        }
    }

    Item {
        x: Tokens.space.panel
        anchors.top: weekdays.bottom
        anchors.topMargin: 2
        width: weekdays.width
        height: 6 * 36
        clip: calendar.slide < 1
        transform: Rise { shell: calendar.shell; step: 1 }

        MonthGrid {
            shell: calendar.shell
            width: parent.width
            first: calendar.month
            x: calendar.direction * width * (1 - calendar.slide)
            opacity: calendar.slide
        }
        MonthGrid {
            shell: calendar.shell
            width: parent.width
            first: calendar.monthAt(calendar.previousOffset)
            visible: calendar.slide < 1
            x: -calendar.direction * width * calendar.slide
            opacity: 1 - calendar.slide
        }
    }
}
