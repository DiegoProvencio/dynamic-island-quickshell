pragma ComponentBehavior: Bound

import QtQuick
import "tokens.js" as Tokens
import "logic.js" as Logic

// The Google account behind the agenda: its calendars, which of them stand
// out, when they were last brought up to date, and leaving it.
Item {
    id: account

    required property var shell
    required property var tints
    readonly property var agenda: shell.agenda
    // There is a session to leave, even one Google no longer takes.
    readonly property bool signedIn: agenda.connected || agenda.syncedAt > 0

    ListView {
        anchors.top: parent.top
        anchors.bottom: foot.top
        anchors.bottomMargin: 8
        // The plate of a row starts before its text.
        x: -8
        width: parent.width + 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: account.agenda.calendars.length
        delegate: CalendarName {
            required property int index
            width: ListView.view.width
            pickable: true
            shell: account.shell
            calendar: account.agenda.calendars[index] ?? null
            tint: account.tints[calendar?.color] ?? account.shell.themeOnSurface
        }
    }
    Column {
        id: foot
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.space.panel
        width: parent.width
        spacing: 10
        NoteText {
            shell: account.shell
            width: parent.width
            visible: account.agenda.calendars.length > 0
            font.pixelSize: Tokens.text.caption
            wrapMode: Text.Wrap
            text: account.shell.tr("Click a calendar to highlight its days. Right-click a day to give it a colour.")
        }
        NoteText {
            shell: account.shell
            width: parent.width
            font.pixelSize: Tokens.text.caption
            elide: Text.ElideRight
            text: {
                if (account.agenda.task === "sync")
                    return account.shell.tr("Syncing…")
                if (account.agenda.task === "disconnect")
                    return account.shell.tr("Disconnecting…")
                if (account.agenda.syncedAt === 0)
                    return account.shell.tr("Not synced yet")
                const ago = Logic.formatAgo((account.shell.now.getTime() - account.agenda.syncedAt) / 1000, account.shell.tr)
                return ago !== "" ? account.shell.tr("Synced %1", ago) : account.shell.tr("Synced just now")
            }
        }
        Row {
            spacing: 8
            Chip {
                shell: account.shell
                enabled: !account.agenda.busy
                opacity: enabled ? 1 : 0.5
                text: account.agenda.connected ? account.shell.tr("Sync now")
                    : account.signedIn ? account.shell.tr("Sign in") : account.shell.tr("Connect")
                onClicked: account.agenda.connected ? account.agenda.sync() : account.agenda.login()
            }
            Chip {
                shell: account.shell
                visible: account.signedIn
                enabled: account.agenda.task !== "disconnect"
                opacity: enabled ? 1 : 0.5
                text: account.shell.tr("Disconnect")
                onClicked: account.agenda.disconnect()
            }
        }
    }
}
