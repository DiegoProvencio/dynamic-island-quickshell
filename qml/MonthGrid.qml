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
    // The cell of the day picked, or -1 if it is not on this page.
    readonly property int pickedCell: {
        if (!shell.agenda.configured || selected === "")
            return -1
        const [year, month, date] = selected.split("-").map(Number)
        // Both at noon: a change of hour does not move the day.
        const start = new Date(first.getFullYear(), first.getMonth(), 1 - layout.leading, 12)
        const cell = Math.round((new Date(year, month - 1, date, 12) - start) / 86400000)
        return cell >= 0 && cell < layout.rows * 7 ? cell : -1
    }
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

            // A square, under everything; around today, that is a disc, a halo.
            // The day picked is a ring, and it can be all three.
            Rectangle {
                anchors.centerIn: parent
                width: cell.today ? 35 : 32; height: cell.today ? 35 : 28; radius: cell.today ? 17.5 : 9
                antialiasing: true
                visible: cell.special
                color: cell.tone !== "" ? sheet.shell.calendarTint(cell.tone) : sheet.tints[cell.named] ?? sheet.shell.themeOnSurface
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
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                // Clear of the disc and the ring, 30 px of the cell's 36.
                y: parent.height - (cell.today ? 2 : 3)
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

    // The day picked: a ring that goes from one to the next. Over today there is
    // none, as its disc is enough, but it leaves from there. On another page it
    // is just there.
    Rectangle {
        id: ring
        property int at: -1
        readonly property int target: sheet.pickedCell
        onTargetChanged: follow()
        Component.onCompleted: follow()
        function follow() {
            glide.stop()
            const to = { x: (target % 7 + 0.5) * sheet.width / 7 - width / 2, y: sheet.headed + Math.floor(target / 7) * 36 + 3 }
            if (target >= 0 && at >= 0) {
                glideX.to = to.x
                glideY.to = to.y
                glide.start()
            } else if (target >= 0) {
                x = to.x
                y = to.y
            }
            at = target
        }
        ParallelAnimation {
            id: glide
            NumberAnimation { id: glideX; target: ring; property: "x"; duration: Tokens.time.pick; easing.type: Easing.OutQuint }
            NumberAnimation { id: glideY; target: ring; property: "y"; duration: Tokens.time.pick; easing.type: Easing.OutQuint }
        }
        width: 30; height: 30; radius: 15
        antialiasing: true
        color: "transparent"
        border.width: 1
        border.color: sheet.shell.themeOnSurface
        readonly property bool onToday: sheet.selected === Logic.dayKey(sheet.shell.now)
        visible: target >= 0 && opacity > 0
        opacity: onToday ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Tokens.time.quick } }
    }
}
