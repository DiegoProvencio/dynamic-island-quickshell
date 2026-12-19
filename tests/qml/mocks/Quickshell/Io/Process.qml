import QtQuick

// Runs nothing: a test reads `command` and says how it ends with `end`.
QtObject {
    property list<string> command: []
    property bool running: false
    property SplitParser stdout: null
    property int starts: 0
    signal exited(int exitCode, int exitStatus)
    onRunningChanged: if (running) starts++

    function end(line) {
        if (line !== "")
            stdout.read(line)
        running = false
        exited(0, 0)
    }
}
