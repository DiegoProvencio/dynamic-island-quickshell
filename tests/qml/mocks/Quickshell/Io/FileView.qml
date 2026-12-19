import QtQuick

// A file whose text is `content`, "" for none.
QtObject {
    property string path: ""
    property bool printErrors: true
    property bool blockLoading: false
    property string content: ""
    property int writes: 0
    signal loaded()
    signal loadFailed()

    function text() { return content }
    function setText(text) {
        content = text
        writes++
    }
    function reload() {
        if (content === "")
            loadFailed()
        else
            loaded()
    }
}
