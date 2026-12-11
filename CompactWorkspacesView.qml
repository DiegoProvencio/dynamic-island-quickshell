pragma ComponentBehavior: Bound

import QtQuick

ModeView {
    id: view
    modeName: "workspaces"
    // The row stays clickable while it fades out.
    enabled: true
    anchors.fill: parent

    WorkspaceRow {
        shell: view.shell
        anchors.centerIn: parent
    }
}
