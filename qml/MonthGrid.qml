pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// A page of the calendar: the month starting on `first` with its name and its
// days, from the first one of the week (shell.weekStart), and today marked.
Item {
    id: sheet
    required property var shell
    required property date first
    property string selected: ""
    property var tints: ({})
    signal picked(string key, int monthOffset)
    readonly property var layout: Logic.monthGrid(first.getFullYear(), first.getMonth(), shell.weekStart)
    // Compared as text, so the cells only look again when the day changes.
    readonly property string today: shell.now.toDateString()
    // Above the first week.
    readonly property int headed: 64
    height: headed + layout.rows * 36

    Text {
        textFormat: Text.PlainText
        x: 6
        height: 32
        width: sheet.shell.agenda.configured ? 142 : implicitWidth
        verticalAlignment: Text.AlignVCenter
        text: {
            const name = sheet.shell.formatDate(sheet.first, "MMMM yyyy")
            return name.charAt(0).toUpperCase() + name.slice(1)
        }
        color: sheet.shell.themeOnSurface
        font.family: sheet.shell.uiFont
        font.pixelSize: sheet.shell.agenda.configured ? Tokens.text.title : Tokens.text.heading
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }
    Repeater {
        model: sheet.shell.weekdayInitials
        delegate: Text {
            textFormat: Text.PlainText
            required property int index
            required property string modelData
            x: index * width
            y: 42
            width: sheet.width / 7
            horizontalAlignment: Text.AlignHCenter
            text: modelData
            color: sheet.shell.themeOnSurfaceVariant
            font.family: sheet.shell.uiFont
            font.pixelSize: Tokens.text.caption
            font.weight: Font.DemiBold
        }
    }
    Repeater {
        model: 42
        delegate: Item {
            id: cell
            required property int index
            readonly property date day: new Date(sheet.first.getFullYear(), sheet.first.getMonth(),
                1 - sheet.layout.leading + index)
            readonly property bool inMonth: day.getMonth() === sheet.first.getMonth()
            readonly property bool today: day.toDateString() === sheet.today
            readonly property string key: Logic.dayKey(day)
            readonly property var marks: Logic.dayMarks(sheet.shell.agenda.index, key, sheet.shell.agenda.calendars)
            // What makes it stand out: a colour of its own (see MarksController),
            // or that of a calendar that does.
            readonly property string tone: sheet.shell.marks.days[key] ?? ""
            readonly property string named: Logic.dayMarks(sheet.shell.agenda.index, key, sheet.shell.agenda.highlighted)[0] ?? ""
            readonly property bool special: tone !== "" || named !== ""
            x: (index % 7) * width
            y: sheet.headed + Math.floor(index / 7) * height
            width: sheet.width / 7
            height: 36
            visible: index < sheet.layout.rows * 7

            // A square, under everything: today is a disc and the day picked a
            // ring, and it can be all three.
            Rectangle {
                anchors.centerIn: parent
                width: 32; height: 30; radius: 9
                antialiasing: true
                visible: cell.special
                color: cell.tone !== "" ? sheet.shell.toneFor(Tokens.tone[cell.tone]) : sheet.tints[cell.named] ?? sheet.shell.themeOnSurface
                opacity: cell.inMonth ? 0.36 : 0.14
            }
            Rectangle {
                anchors.centerIn: parent
                width: 30; height: 30; radius: 15
                antialiasing: true
                visible: cell.today
                color: sheet.shell.toneFor(Tokens.tone.red)
            }
            Rectangle {
                anchors.centerIn: parent
                width: 30; height: 30; radius: 15
                antialiasing: true
                color: sheet.shell.themeOnSurface
                opacity: !pointer.containsMouse ? 0 : pointer.pressed ? 0.16 : 0.09
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
            }
            Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: cell.day.getDate()
                color: cell.today
                    ? (sheet.shell.tideTheme ? "white" : sheet.shell.themeSurfaceLow)
                    : cell.inMonth && !cell.special && cell.day.getDay() % 6 === 0 ? sheet.shell.themeOnSurfaceVariant : sheet.shell.themeOnSurface
                opacity: cell.inMonth || cell.today ? 1 : 0.28
                font.family: sheet.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: cell.today || cell.special ? Font.Bold : Font.Medium
                font.features: { "tnum": 1 }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 30; height: 30; radius: 15
                antialiasing: true
                color: "transparent"
                border.width: 1
                border.color: sheet.shell.themeOnSurface
                visible: sheet.shell.agenda.configured && cell.key === sheet.selected && !cell.today
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                // Clear of the disc and the ring, 30 px of the cell's 36.
                y: parent.height - 2
                spacing: 2
                Repeater {
                    model: cell.marks.length
                    delegate: Rectangle {
                        required property int index
                        width: 3; height: 3; radius: 2
                        color: sheet.tints[cell.marks[index]] ?? sheet.shell.themeOnSurface
                        opacity: cell.inMonth ? 1 : 0.28
                    }
                }
            }
            MouseArea {
                id: pointer
                anchors.fill: parent
                // Without Google a day has nothing to open, but takes a colour.
                readonly property bool opens: sheet.shell.agenda.configured
                acceptedButtons: opens ? Qt.LeftButton | Qt.RightButton : Qt.RightButton
                hoverEnabled: opens
                cursorShape: opens ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: event => {
                    if (event.button === Qt.RightButton) {
                        sheet.shell.marks.turnDay(cell.key)
                        return
                    }
                    sheet.picked(cell.key, cell.day.getFullYear() * 12 + cell.day.getMonth()
                        - (sheet.shell.now.getFullYear() * 12 + sheet.shell.now.getMonth()))
                }
            }
        }
    }
}
