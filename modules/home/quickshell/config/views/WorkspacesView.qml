import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../config"
import "../state"
import "../services"
import "../utils"
import "../components"
import "tray"

Row {
    id: root
    spacing: 6

    readonly property var workspaces: Hyprland.workspaces.values
        .slice()
        .sort((a, b) => (a.id > 0 ? a.id : 1e9 - a.id) - (b.id > 0 ? b.id : 1e9 - b.id))

    Repeater {
        model: root.workspaces

        delegate: Rectangle {
            id: ws
            required property var modelData
            readonly property bool focused: Hyprland.focusedWorkspace === modelData
            readonly property bool occupied: (modelData.toplevels?.values?.filter(t => t.title !== "wine-sni-bridge").length ?? 0) > 0

            width: focused ? 44 : 24
            height: 24
            radius: 12
            color: focused ? Config.accent
                : modelData.urgent ? Config.urgent
                : occupied ? Config.surface
                : "transparent"
            border.width: focused || occupied ? 0 : 1
            border.color: Config.overlay

            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 150 } }

            Text {
                anchors.centerIn: parent
                text: ws.modelData.id > 0 ? ws.modelData.name : ws.modelData.name.replace("special:", "")
                color: ws.focused ? Config.bg : ws.occupied ? Config.text : Config.subtext
                font.family: Config.font
                font.pixelSize: 12
                font.weight: ws.focused ? Font.Bold : Font.Normal
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const target = ws.modelData.id > 0 ? ws.modelData.id : ws.modelData.name;
                    Hyprland.dispatch(Config.hyprlandLua
                        ? `hl.dsp.focus({ workspace = "${target}" })`
                        : `workspace ${target}`);
                }
            }
        }
    }
}
