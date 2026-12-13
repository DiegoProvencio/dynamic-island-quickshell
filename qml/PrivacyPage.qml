pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens

// What the privacy dots tell of: the microphone in use, with its level and
// its switch, the apps that listen to it, and the screen being shared.
ControlPage {
    id: page

    readonly property var system: shell.system
    readonly property var source: system.source
    readonly property bool heard: system.micApps.length > 0

    title: page.shell.tr("Privacy")
    emptyText: heard || system.screenShared ? "" : page.shell.tr("Nothing uses the microphone or the screen")
    emptyIcon: "mic"
    contentHeight: rows.height

    Column {
        id: rows
        width: parent.width
        spacing: 2

        OptionRow {
            width: parent.width
            shell: page.shell
            visible: page.heard && page.source !== null
            prominent: true
            inert: true
            icon: page.system.micMuted ? "micOff" : "mic"
            title: page.source ? page.source.description || page.source.nickname || page.source.name : ""
            caption: page.system.micMuted ? page.shell.tr("On mute") : page.shell.tr("In use")
            selected: !page.system.micMuted
            action: page.system.micMuted ? page.shell.tr("Unmute") : page.shell.tr("Mute")
            onActionClicked: page.system.toggleMic()
        }
        SectionLabel {
            shell: page.shell
            visible: page.heard
            text: page.shell.tr("Listening")
        }
        Repeater {
            model: page.system.micApps
            delegate: OptionRow {
                required property string modelData
                width: rows.width
                shell: page.shell
                inert: true
                icon: "mic"
                title: modelData
            }
        }
        OptionRow {
            width: parent.width
            shell: page.shell
            visible: page.system.screenShared
            prominent: true
            inert: true
            icon: "screen"
            title: page.shell.tr("Screen being shared")
            caption: page.system.screenCaptureName
        }
    }
}
