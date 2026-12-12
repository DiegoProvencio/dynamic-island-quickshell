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
        verticalAlignment: Text.AlignVCenter
        text: {
            const name = sheet.shell.formatDate(sheet.first, "MMMM yyyy")
            return name.charAt(0).toUpperCase() + name.slice(1)
        }
        color: sheet.shell.themeOnSurface
        font.family: sheet.shell.uiFont
        font.pixelSize: Tokens.text.heading
        font.weight: Font.DemiBold
    }
    Repeater {
        model: 7
        delegate: Text {
            textFormat: Text.PlainText
            required property int index
            x: index * width
            y: 42
            width: sheet.width / 7
            horizontalAlignment: Text.AlignHCenter
            text: Qt.locale(sheet.shell.language).dayName((index + sheet.shell.weekStart) % 7, Locale.NarrowFormat)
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
            x: (index % 7) * width
            y: sheet.headed + Math.floor(index / 7) * height
            width: sheet.width / 7
            height: 36
            visible: index < sheet.layout.rows * 7

            Rectangle {
                anchors.centerIn: parent
                width: 30; height: 30; radius: 15
                antialiasing: true
                visible: cell.today
                color: sheet.shell.toneFor(Tokens.tone.red)
            }
            Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: cell.day.getDate()
                color: cell.today
                    ? (sheet.shell.tideTheme ? "white" : sheet.shell.themeSurfaceLow)
                    : cell.day.getDay() % 6 === 0 ? sheet.shell.themeOnSurfaceVariant : sheet.shell.themeOnSurface
                opacity: cell.inMonth || cell.today ? 1 : 0.28
                font.family: sheet.shell.uiFont
                font.pixelSize: Tokens.text.body
                font.weight: cell.today ? Font.Bold : Font.Medium
                font.features: { "tnum": 1 }
            }
        }
    }
}
