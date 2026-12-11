pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects

ModeView {
    id: view
    modeName: "details"
    fadeDuration: 220
    anchors.centerIn: parent
    width: parent.width - 52
    height: detailsColumn.height

    Column {
        id: detailsColumn
        width: parent.width
        spacing: 18

        Item {
            width: parent.width
            height: 48

            Rectangle {
                id: expandedChip
                width: 48; height: 48; radius: 24
                anchors.verticalCenter: parent.verticalCenter
                antialiasing: true
                color: Qt.rgba(view.shell.batteryColor().r, view.shell.batteryColor().g, view.shell.batteryColor().b, 0.15)
                border.width: 1
                border.color: Qt.rgba(view.shell.batteryColor().r, view.shell.batteryColor().g, view.shell.batteryColor().b, 0.24)

                Image {
                    id: expandedEarbudIcon
                    anchors.centerIn: parent
                    width: 28; height: 28
                    sourceSize: Qt.size(56, 56)
                    source: Qt.resolvedUrl("../assets/earbuds.svg")
                    fillMode: Image.PreserveAspectFit
                    visible: false
                }
                ColorOverlay {
                    anchors.centerIn: parent
                    width: 28; height: 28
                    source: expandedEarbudIcon
                    color: view.shell.batteryColor()
                    antialiasing: true
                }
            }

            Column {
                anchors.left: expandedChip.right
                anchors.leftMargin: 14
                anchors.right: expandedPercent.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    text: view.shell.deviceName || "Auriculares"
                    color: view.shell.themeOnSurface
                    font.family: view.shell.uiFont
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Row {
                    spacing: 6
                    Rectangle {
                        width: 6; height: 6; radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: view.shell.batteryColor()
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: view.shell.hasDevice ? "Conectado · audio listo" : "Sin auriculares conectados"
                        color: view.shell.themeOnSurfaceVariant
                        font.family: view.shell.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        opacity: 0.85
                    }
                }
            }

            Text {
                textFormat: Text.PlainText
                id: expandedPercent
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: view.shell.battery === "" ? "—" : view.shell.battery + "%"
                color: view.shell.themeOnSurface
                font.family: view.shell.uiFont
                font.pixelSize: 22
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        Column {
            width: parent.width
            spacing: 7

            Item {
                width: parent.width
                height: 14
                Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    text: "Batería"
                    color: view.shell.themeOnSurfaceVariant
                    font.family: view.shell.uiFont
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    text: {
                        const level = Number(view.shell.battery)
                        if (view.shell.battery === "" || !Number.isFinite(level))
                            return "Sin datos"
                        return level >= 80 ? "Carga alta" : level >= 35 ? "Carga media" : level >= 15 ? "Carga baja" : "Cargar pronto"
                    }
                    color: view.shell.batteryColor()
                    font.family: view.shell.uiFont
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }

            Rectangle {
                width: parent.width
                height: 8
                radius: 4
                antialiasing: true
                color: Qt.rgba(view.shell.themeOnSurface.r, view.shell.themeOnSurface.g, view.shell.themeOnSurface.b, 0.10)
                Rectangle {
                    width: view.shell.battery === "" ? 0
                        : Math.max(parent.height, parent.width * Math.max(0, Math.min(100, Number(view.shell.battery) || 0)) / 100)
                    height: parent.height
                    radius: parent.radius
                    antialiasing: true
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.darker(view.shell.batteryColor(), 1.12) }
                        GradientStop { position: 1.0; color: Qt.lighter(view.shell.batteryColor(), 1.1) }
                    }
                    Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
