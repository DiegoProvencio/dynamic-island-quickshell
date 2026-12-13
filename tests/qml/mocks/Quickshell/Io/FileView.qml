import QtQuick

// A file whose text is `content`, "" for none.
QtObject {
    property string path: ""
    property bool printErrors: true
    property string content: ""
    signal loaded()
    signal loadFailed()

    function text() { return content }
    function reload() {
        if (content === "")
            loadFailed()
        else
            loaded()
    }
}
