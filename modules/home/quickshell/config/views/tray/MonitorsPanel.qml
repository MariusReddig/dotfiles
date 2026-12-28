import QtQuick
import Quickshell
import "../../config"
import "../../state"
import "../../services"
import "../../components"

// Per-monitor display on/off (DPMS). The monitor currently in use is shown
// but can't be toggled from here — see Monitors.setDpms.
Column {
    id: root
    width: 340
    spacing: 4

    Component.onCompleted: Monitors.refresh()

    Item {
        width: root.width
        height: 30
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: "Displays"
            color: Config.text
            font.family: Config.font
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
    }

    Repeater {
        model: Monitors.list

        delegate: ListRow {
            required property var modelData
            readonly property var mon: modelData
            width: root.width
            glyph: Config.glyphs.monitor
            title: mon.description
            subtitle: mon.focused ? "Current display" : (mon.dpmsOn ? "On" : "Off")
            trailing: mon.dpmsOn ? Config.glyphs.check : ""
            trailingIsGlyph: true
            active: mon.dpmsOn
            dim: mon.focused
            onClicked: Monitors.toggle(mon.name)
        }
    }
}
