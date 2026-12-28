import QtQuick
import Quickshell
import "../config"
import "../state"
import "../services"
import "../components"

// System status: time, date and (on laptops) battery.
Row {
    id: root
    spacing: 10

    SystemClock { id: clock; precision: SystemClock.Seconds }

    // Keep the Wi-Fi strength fresh while the status view is open.
    Component.onCompleted: if (root.showNetwork) Network.scan(false)
    Timer { running: root.showNetwork && root.wifi; repeat: true; interval: 5000; onTriggered: Network.scan(false) }

    component Divider: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 16
        color: Config.overlay
    }

    Text {
        id: time
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatTime(clock.date, "HH:mm")
        color: Config.text
        font.family: Config.font
        font.pixelSize: 20
        font.weight: Font.DemiBold
    }

    Text {
        anchors.baseline: time.baseline
        text: Qt.formatTime(clock.date, "ss")
        color: Config.subtext
        font.family: Config.font
        font.pixelSize: 12
    }

    Divider {}

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: clock.date.toLocaleDateString(Qt.locale(), "dddd, d. MMMM")
        color: Config.subtext
        font.family: Config.font
        font.pixelSize: 13
    }

    // A ring icon whose label is a pure hover hint, not a mode of its own:
    // hovering sets BarState's tooltip (drawn by Bar.qml, outside the pill's
    // clip and above every sibling in this Row) rather than expanding layout
    // in place — growing this Row on hover would push the icon out from
    // under the cursor, un-hovering it, which shrinks the Row back,
    // re-hovering it, forever. `tip`/`tipSubtitle` only need to be live while
    // hovered, so the actual BarState writes are `when`-gated Bindings — a
    // plain assignment in onHoveredChanged would freeze them at hover-enter
    // and miss e.g. the theme name changing from a click while still hovered.
    component HoverIcon: RingIcon {
        id: hoverIcon
        property string tip: ""
        property string tipSubtitle: ""
        signal activated
        anchors.verticalCenter: parent.verticalCenter
        scale: hover.hovered ? 1.1 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered) BarState.tooltipAnchor = hoverIcon;
                else if (BarState.tooltipAnchor === hoverIcon) BarState.tooltipAnchor = null;
            }
        }
        Binding { target: BarState; property: "tooltipText"; value: hoverIcon.tip; when: hover.hovered }
        Binding { target: BarState; property: "tooltipSubtext"; value: hoverIcon.tipSubtitle; when: hover.hovered }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: hoverIcon.activated()
        }
    }

    // ── network ──
    readonly property bool showNetwork: Host.has("network")
    readonly property bool wired: Network.primaryType === "ethernet"
    readonly property bool wifi: Network.primaryType === "wifi"

    Divider { visible: root.showNetwork }

    HoverIcon {
        visible: root.showNetwork
        glyph: root.wired ? Config.glyphs.ethernet
             : root.wifi ? Config.glyphs.wifi[Math.max(0, Math.min(4, Math.round(Network.signal / 25)))]
             : Network.wifiEnabled ? Config.glyphs.offline : Config.glyphs.wifiOff
        value: root.wired ? 1 : root.wifi ? Network.signal / 100 : 0
        color: Network.online ? Config.accent : Config.subtext
        tip: Network.online ? Network.primaryName : "Offline"
        tipSubtitle: (root.wired ? "Wired" : root.wifi ? `Wi-Fi · ${Network.signal}%` : "")
                  + (Network.vpnActive ? " · VPN" : "")
    }

    // ── battery ──
    readonly property bool showBattery: Battery.available && Host.has("battery")

    Divider { visible: root.showBattery }

    HoverIcon {
        visible: root.showBattery
        glyph: Battery.charging || (Battery.pluggedIn && !Battery.full)
            ? Config.glyphs.batteryCharging[10] : Config.glyphs.battery[10]
        value: Battery.percent / 100
        color: Battery.low ? Config.urgent : Battery.charging ? Config.accent : Config.text
        tip: Battery.percent + "%"
        tipSubtitle: Battery.statusText
    }

    // ── theme mode ── (clicking cycles dark → light → auto)
    Divider {}

    HoverIcon {
        glyph: ThemeMode.mode === "dark" ? Config.glyphs.themeDark
             : ThemeMode.mode === "light" ? Config.glyphs.themeLight
             : Config.glyphs.themeAuto
        value: 1
        color: Config.accent
        tip: (ThemeMode.mode === "dark" ? "Dark theme"
            : ThemeMode.mode === "light" ? "Light theme" : "Auto theme") + " · click to cycle"
        onActivated: ThemeMode.cycle(Wallpapers.current)
    }

    // ── idle inhibit ── (clicking toggles it)
    Divider {}

    HoverIcon {
        glyph: IdleInhibit.active ? Config.glyphs.idleInhibit : Config.glyphs.idleInhibitOff
        value: IdleInhibit.active ? 1 : 0
        color: IdleInhibit.active ? Config.accent : Config.subtext
        tip: (IdleInhibit.active ? "Staying awake" : "Idle as usual") + " · click to toggle"
        onActivated: IdleInhibit.toggle()
    }
}
