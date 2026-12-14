import QtQuick

QtObject {
    property string reloadableId: ""
    signal loaded()
    Component.onCompleted: loaded()
}
