import Quickshell
import Quickshell.Io
import QtQuick
import "config.js" as ConfigLogic

// The settings: the repository's config.json, the user's own on top
// (~/.config/island-shell/config.json, with only the keys it changes) and what
// is toggled at run time. Both files are hot-reloaded. Overrides live in
// memory: they survive reloads of the files and of the shell, not a restart.
// Editing an overridden key in either file drops its override.
Scope {
    id: store

    // Needed to find `state` again after a shell reload.
    reloadableId: "islandConfig"

    readonly property var values: ConfigLogic.merge(fileValues, JSON.parse(state.overridesJson))
    // Last valid content of the files, one over the other.
    property var fileValues: ConfigLogic.sanitize({})
    property var shared: ({})
    property var own: ({})
    property bool sharedRead: false
    property bool ownRead: false
    readonly property bool fileRead: sharedRead && ownRead
    readonly property string ownPath: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config")
        + "/island-shell/config.json"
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

    // Once both have been read (or are not there), so start-up applies them in
    // one go.
    function adopt() {
        if (!sharedRead || !ownRead)
            return
        fileValues = ConfigLogic.sanitize(ConfigLogic.layer(shared, own))
        reconcile()
    }
    // The file's object, or `previous` if it is not valid JSON.
    function parse(text, path, previous) {
        try {
            return JSON.parse(text)
        } catch (error) {
            console.warn("island: " + path + " is not valid JSON; keeping the last valid settings")
            return previous
        }
    }

    FileView {
        path: Quickshell.shellDir + "/config.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            store.shared = store.parse(text(), path, store.shared)
            store.sharedRead = true
            store.adopt()
        }
        onLoadFailed: {
            store.sharedRead = true
            store.adopt()
        }
    }
    // Not there for most people. If its folder exists, creating it is noticed.
    FileView {
        path: store.ownPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            store.own = store.parse(text(), path, store.own)
            store.ownRead = true
            store.adopt()
        }
        onLoadFailed: {
            store.own = {}
            store.ownRead = true
            store.adopt()
        }
    }
}
