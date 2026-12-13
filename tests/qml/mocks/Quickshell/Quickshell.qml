pragma Singleton

import QtQuick

QtObject {
    readonly property string shellDir: "/shell"
    function env(name) { return name === "HOME" ? "/home/someone" : "" }
}
