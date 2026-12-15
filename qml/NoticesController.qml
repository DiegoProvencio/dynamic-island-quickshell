import QtQuick
import Quickshell
import "logic.js" as Logic

// Owns the notices: which are up, which wait and when each one goes. It shows
// nothing: that is NoticeWindow's.
Scope {
    id: controller

    // Oldest first. The first ones are up and the others wait for their place.
    property var list: []
    readonly property var shown: list.slice(0, Logic.noticesShown)
    // The pointer is on one of them: none goes meanwhile.
    property bool held: false
    property double heldAt: 0

    property int count: 0
    // What comes up now had been waiting for the place of another.
    property bool refilling: false

    function find(id) { return list.find(notice => notice.id === id) }

    // The same one again only brings its card up to date, and its time starts
    // over. `serial` tells the card.
    function show(icon, title, detail, tone, action, event) {
        count += 1
        refilling = false
        list = Logic.withNotice(list, {
            id: count, serial: count, icon: icon, title: title, detail: detail ?? "", tone: tone,
            action: action ?? "", event: event ?? null, until: 0
        })
        plan()
    }
    function dismiss(id) {
        refilling = true
        list = list.filter(notice => notice.id !== id)
        plan()
    }
    function clear() {
        list = []
        plan()
    }

    // The time of one counts from when it is up. `until` is nobody else's, so
    // it changes in place.
    function plan() {
        expiry.stop()
        if (list.length === 0)
            return
        const now = Date.now()
        for (const notice of shown) {
            if (notice.until === 0)
                notice.until = now + Logic.noticeDuration(notice.title + notice.detail, notice.action !== "")
        }
        if (held)
            return
        expiry.interval = Math.max(1, Math.min(...shown.map(notice => notice.until)) - now)
        expiry.start()
    }
    onHeldChanged: {
        const now = Date.now()
        if (held) {
            heldAt = now
        } else {
            // With the time it had, and never gone as soon as the pointer is.
            for (const notice of shown)
                notice.until = Math.max(notice.until + now - heldAt, now + 2000)
        }
        plan()
    }
    Timer {
        id: expiry
        onTriggered: {
            const now = Date.now()
            controller.refilling = true
            controller.list = controller.list.filter(notice => notice.until === 0 || notice.until > now)
            controller.plan()
        }
    }
}
