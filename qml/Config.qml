import Quickshell
import Quickshell.Io
import QtQuick
import "config.js" as ConfigLogic

// config.json (hot-reloaded) plus the settings toggled at run time. Overrides
// live in memory: they survive reloads of the file and of the shell, not a
// restart. Editing an overridden key in config.json drops its override.
Scope {
    id: store

    // Needed to find `state` again after a shell reload.
    reloadableId: "islandConfig"

    readonly property var values: ConfigLogic.merge(fileValues, JSON.parse(state.overridesJson))
    // Last valid content of config.json.
    property var fileValues: ConfigLogic.sanitize({})
    property bool fileRead: false
    property bool stateReady: false

    function setOverride(key, value) {
        const overrides = JSON.parse(state.overridesJson)
        overrides[key] = value
        state.overridesJson = JSON.stringify(overrides)
    }

    // Compares this reading of the file with the previous one.
    function reconcile() {
        if (!stateReady || !fileRead)
            return
        if (state.fileJson !== "") {
            const previous = JSON.parse(state.fileJson)
            const overrides = JSON.parse(state.overridesJson)
            for (const key in overrides) {
                if (JSON.stringify(previous[key]) !== JSON.stringify(fileValues[key]))
                    delete overrides[key]
            }
            state.overridesJson = JSON.stringify(overrides)
        }
        state.fileJson = JSON.stringify(fileValues)
    }

    // JSON strings, because JavaScript objects do not outlive a reload.
    PersistentProperties {
        id: state
        reloadableId: "islandConfigState"
        property string overridesJson: "{}"
        property string fileJson: ""
        onLoaded: {
            store.stateReady = true
            if (store.fileRead)
                store.reconcile()
            else if (fileJson !== "")
                store.fileValues = JSON.parse(fileJson)
        }
    }

    FileView {
        path: Quickshell.shellDir + "/config.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let parsed
            try {
                parsed = JSON.parse(text())
            } catch (error) {
                console.warn("island: config.json is not valid JSON; keeping the last valid settings")
                return
            }
            store.fileValues = ConfigLogic.sanitize(parsed)
            store.fileRead = true
            store.reconcile()
        }
    }
}
