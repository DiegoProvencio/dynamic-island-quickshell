import QtQuick

ModeView {
    id: view
    modeName: "workspaces"
    // The row stays clickable while it fades out.
    enabled: true

    WorkspaceRow {
        shell: view.shell
        anchors.centerIn: parent
    }
}
