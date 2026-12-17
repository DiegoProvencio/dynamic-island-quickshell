pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import "logic.js" as Logic

// Turns the address of a cover into a file that is safe to show. Any web page
// can choose that address, so an Image never gets one from the web: cover.py
// brings it, within limits, and only its copy is shown. Files go straight
// through; any other kind of address shows nothing.
Scope {
    id: controller

    // The cover of the track on screen, and whether a browser announced it
    // (then it cannot be in the local network).
    required property string url
    required property bool fromBrowser
    // Its neighbours, brought ahead for an instant swipe.
    required property string previousUrl
    required property string nextUrl

    // What to show. While a cover is on its way it is still the last one,
    // which gives way to it directly (see CoverArt), but not for long: the
    // title is already the new one's.
    property string art: ""

    // address → file, for the last ones that came. Fewer than cover.py keeps,
    // so that their files are still there.
    property var files: ({})
    property var order: []
    readonly property int remembered: 20

    // { url, fromBrowser, dropped }: the one being brought, and the next ones.
    property var job: null
    property var queue: []

    // The file to show for an address, "" while there is none.
    function fileFor(address) {
        if (/^file:\//i.test(address))
            return address
        if (address.startsWith("/"))
            return Logic.fileUrl(address)
        return Object.prototype.hasOwnProperty.call(files, address) ? files[address] : ""
    }
    function missing(address) { return /^https?:\/\//i.test(address) && fileFor(address) === "" }

    onUrlChanged: follow()
    onNextUrlChanged: ask(nextUrl, true, false)
    Component.onCompleted: follow()

    function follow() {
        if (missing(url)) {
            patience.restart()
            ask(url, fromBrowser, true)
        } else {
            patience.stop()
            art = fileFor(url)
        }
    }
    Timer {
        id: patience
        interval: 1500
        onTriggered: controller.art = ""
    }

    // The one on screen does not wait for the others.
    function ask(address, browser, first) {
        // One already on its way will do, unless it may go where this one cannot.
        if (!missing(address) || job && job.url === address && !job.dropped && (job.fromBrowser || !browser))
            return
        const others = queue.filter(entry => entry.url !== address)
        const entry = { url: address, fromBrowser: browser, dropped: false }
        if (first && job && !job.dropped) {
            job.dropped = true
            if (job.url !== address)
                others.push({ url: job.url, fromBrowser: job.fromBrowser, dropped: false })
            script.running = false
        }
        queue = first ? [entry, ...others] : [...others, entry]
        Qt.callLater(advance)
    }

    function advance() {
        if (job)
            return
        // Tracks may have gone by since they were asked for.
        const wanted = [url, previousUrl, nextUrl]
        const left = queue.filter(entry => wanted.includes(entry.url) && missing(entry.url))
        job = left.shift() ?? null
        queue = left
        if (!job)
            return
        script.path = ""
        script.command = ["python3", "-I", Quickshell.shellDir + "/scripts/cover.py",
            ...(job.fromBrowser ? ["--public"] : []), job.url]
        script.running = true
    }

    function finish() {
        const done = job
        job = null
        if (done && script.path.startsWith("/"))
            remember(done.url, Logic.fileUrl(script.path))
        // One that was dropped is still in the queue.
        if (done && done.url === url && (!done.dropped || !missing(url))) {
            patience.stop()
            art = fileFor(url)
        }
        advance()
    }

    function remember(address, file) {
        const next = Object.assign({}, files)
        next[address] = file
        order = [...order.filter(known => known !== address), address]
        while (order.length > remembered)
            delete next[order.shift()]
        files = next
    }

    Process {
        id: script
        // What it printed: nothing if there is no cover to show.
        property string path: ""
        stdout: SplitParser { onRead: line => script.path = line }
        // Not from its own signal: there it cannot be started again.
        onRunningChanged: if (!running) Qt.callLater(controller.finish)
    }
}
