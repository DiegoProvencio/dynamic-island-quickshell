pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "tokens.js" as Tokens

// Where the sound goes, with its volume, and where else it could go.
ControlPage {
    id: page

    title: page.shell.tr("Sound output")
    emptyText: shell.system.sinks.length === 0 ? page.shell.tr("No sound outputs") : ""
    emptyIcon: "speaker"

    readonly property var others: shell.system.sinks.filter(sink => sink !== shell.system.sink)
    contentHeight: card.height + (others.length > 0 ? heading.height + 50 * others.length - 2 : 0)

    OptionRow {
        id: card
        readonly property var system: page.shell.system
        width: parent.width
        shell: page.shell
        prominent: true
        inert: true
        icon: system.sinkIcon(system.sink)
        title: system.sinkName(system.sink)
        caption: system.volumeMuted ? page.shell.tr("On mute") : page.shell.tr("In use")
        selected: true
        extra: 51

        LevelSlider {
            shell: page.shell
            width: parent.width
            label: page.shell.tr("Volume")
            value: card.system.volume
            dimmed: card.system.volumeMuted
            icon: dimmed || position <= 0.001 ? "volumeMute" : position < 0.5 ? "volumeLow" : "volumeHigh"
            onMoved: (target) => card.system.setVolume(target)
            onIconClicked: card.system.toggleMute()
        }
    }
    SectionLabel {
        id: heading
        shell: page.shell
        y: card.height
        visible: page.others.length > 0
        text: page.shell.tr("Other outputs")
    }
    ListView {
        id: list
        anchors.top: heading.bottom
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        bottomMargin: Tokens.space.panel - 8
        width: parent.width
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: page.others }
        delegate: OptionRow {
            id: entry
            required property var modelData
            width: list.width
            shell: page.shell
            icon: page.shell.system.sinkIcon(modelData)
            title: page.shell.system.sinkName(modelData)
            onClicked: page.shell.system.chooseSink(entry.modelData)
        }
    }
}
