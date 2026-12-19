import QtQuick
import QtTest
import "../../qml"

// When MarksController writes its file: never before its folder is closed to
// the other users. Quickshell's types are the stand-ins in mocks/.
TestCase {
    id: test
    name: "Marks"

    property var marks: null
    property var file: null
    property var folder: null

    Component {
        id: controller
        MarksController { colors: ["#111111", "#222222"] }
    }

    function init() {
        marks = controller.createObject(test)
        file = marks.children[0]
        folder = marks.children[1]
    }
    function cleanup() { marks.destroy() }

    function test_closes_its_folder() {
        compare(folder.running, true)
        compare(folder.command[folder.command.length - 1], "/home/someone/.local/state/island-shell")
        verify(folder.command[2].includes("umask 077") && folder.command[2].includes("chmod 700"))
        compare(file.path, "/home/someone/.local/state/island-shell/marks.json")
        // With nothing marked there is nothing to write.
        folder.end("")
        compare(file.writes, 0)
    }

    function test_first_write_waits() {
        marks.toggleCalendar("someone@example.org")
        marks.turnDay("2026-12-21")
        compare(marks.calendars.length, 1)
        compare(file.writes, 0)
        folder.end("")
        // Both at once, as they were left.
        compare(file.writes, 1)
        compare(JSON.parse(file.content).calendars[0], "someone@example.org")
        compare(JSON.parse(file.content).days["2026-12-21"], "#111111")
        marks.toggleCalendar("someone@example.org")
        compare(file.writes, 2)
        compare(JSON.parse(file.content).calendars.length, 0)
    }
}
