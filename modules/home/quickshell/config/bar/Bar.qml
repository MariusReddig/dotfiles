import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../config"
import "../state"
import "../services"
import "../views"

// Full-screen, transparent overlay per monitor. The input mask decides what
// actually receives the mouse:
//   • the pill itself
//   • a thin strip along the top edge (hover → reveal)
//   • the whole screen, but only while a deliberately opened state is up
//     (click anywhere outside the pill → close)
// Everything else passes straight through to the windows below.
PanelWindow {
    id: win

    // Compare by connector name (e.g. "eDP-1"). If Hyprland doesn't report a
    // focused monitor, fall back to the first screen so the pill still shows.
    readonly property string focusedName: Hyprland.focusedMonitor?.name ?? ""
    readonly property bool focusedScreen: focusedName !== ""
        ? focusedName === screen?.name
        : screen === Quickshell.screens[0]

    // The state we are in or heading to — known while the pill is still forming,
    // so keyboard focus is set up before the view needs it.
    readonly property string wanted: BarState.shown ? BarState.target : ""
    readonly property bool wantsKeyboard: focusedScreen && !BarState.automatic
        && Config.interactiveModes.includes(wanted)

    // Any interactive view needs the same acquire/release treatment — not just
    // launcher/wallpapers — otherwise Esc/Tab (Pill.qml) and in-view key handling
    // (MediaView, the NetworkPanel password field, …) only work after a manual
    // click grants OnDemand focus, and keyboard focus then gets stuck on this
    // surface instead of restoring to the previously active window.
    readonly property bool wantsGrab: wantsKeyboard

    readonly property bool catchClicks: Config.closeOnOutsideClick
        && BarState.shown && !BarState.automatic

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore   // invisible bar → reserves no space
    color: "transparent"

    WlrLayershell.namespace: "pillbar"
    WlrLayershell.layer: WlrLayer.Overlay
    // Only ever OnDemand/None here, never Exclusive: this surface is always
    // mapped (it's the permanent invisible overlay), and Hyprland's keyboard-
    // focus restore on release is tied to a layer surface *unmapping* — since
    // this one never does, toggling Exclusive left the seat's real keyboard
    // focus stuck on nothing once released (global keybinds still worked,
    // since those bypass window focus entirely, but typed characters didn't
    // reach any app until you clicked away and back). HyprlandFocusGrab below
    // handles every interactive state properly instead.
    WlrLayershell.keyboardFocus: wantsKeyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: pill
        regions: [
            Region { item: edge },
            Region { item: backdrop }
        ]
    }

    // Hyprland's own focus-grab extension: acquires keyboard focus for every
    // interactive state and — unlike WlrKeyboardFocus.Exclusive on this surface —
    // correctly restores it to the previously active window on release.
    HyprlandFocusGrab {
        id: focusGrab
        windows: [win]
        active: win.wantsGrab
        // A tray item's context menu is its own popup surface — Hyprland hands
        // it keyboard focus the moment it opens, which clears this grab even
        // though the pill itself wasn't dismissed. `hold` (set by TrayView
        // while such a menu is open) tells us this clear is routine, not a
        // real dismissal, so don't close the bar out from under the menu.
        onCleared: if (win.wantsGrab && !BarState.hold) BarState.close()
    }

    // Quickshell's grab drops its underlying Hyprland grab object the moment
    // it clears, and the `active: win.wantsGrab` binding above has no reason
    // to refire — `wantsGrab` never changed, we just chose not to close()
    // above — so without this, keyboard focus is left nowhere once whatever
    // took it (the tray menu) lets go: no window is grabbed, none is
    // demanding focus, and typing anywhere needs a manual click first.
    // Re-pushing the same binding forces one fresh evaluation, which is
    // enough to make the grab ask Hyprland again.
    Connections {
        target: BarState
        function onHoldChanged() {
            if (!BarState.hold && win.wantsGrab) focusGrab.active = Qt.binding(() => win.wantsGrab);
        }
    }

    // Toggled from the status view. Bound per-monitor since each Bar is its
    // own layer-shell surface; harmless to engage from more than one.
    IdleInhibitor {
        window: win
        enabled: IdleInhibit.active
    }

    // ── click outside → close ───────────────────────────────────
    MouseArea {
        id: backdrop
        width: win.catchClicks ? parent.width : 0
        height: win.catchClicks ? parent.height : 0
        acceptedButtons: Qt.AllButtons
        onPressed: BarState.close()
    }

    // ── top edge → reveal ───────────────────────────────────────
    // Centred, and only as wide as the pill area itself — not the full
    // monitor width — so hovering a fullscreen window's own top edge
    // (title bar / corner controls) doesn't pop the bar open.
    Item {
        id: edge
        anchors.horizontalCenter: parent.horizontalCenter
        width: Config.revealOnEdge && !BarState.shown ? Config.revealWidth : 0
        height: Config.revealEdge

        HoverHandler {
            id: edgeHover
            onHoveredChanged: hovered ? revealTimer.restart() : revealTimer.stop()
        }
        Timer {
            id: revealTimer
            interval: Config.revealDelay
            // Hyprland moves monitor focus with the cursor, so the pill forms on
            // the monitor whose edge you touched.
            onTriggered: if (edgeHover.hovered) BarState.reveal()
        }
    }

    Pill {
        id: pill
        active: win.focusedScreen
        anchors.horizontalCenter: parent.horizontalCenter
        // Only the active (focused-monitor) pill drives BarState.hovered. Without
        // onActiveChanged, a pill that loses focus while still physically hovered
        // never fires onHoveredChanged again (the mouse hasn't moved), leaving
        // BarState.hovered stuck true forever — which blocks the idle auto-hide
        // timer (armIdle()'s `!hovered` check) on every state from then on.
        onActiveChanged: BarState.hovered = active && hovered
        onHoveredChanged: if (active) BarState.hovered = hovered
    }

    // ── hover tooltips ──────────────────────────────────────────
    // A sibling of the pill, not a child of whatever row sets it: anything
    // inside the pill is clipped to the pill's own (content-sized) bounds and
    // painted under later siblings in that row, so a tooltip nested in there
    // either gets cut off at the pill's edge or buried under the next icon
    // instead of floating cleanly next to the one that owns it.
    Rectangle {
        id: tooltip
        readonly property bool show: win.focusedScreen && BarState.tooltipAnchor !== null
        readonly property point anchorPos: show
            ? BarState.tooltipAnchor.mapToItem(pill.parent, BarState.tooltipAnchor.width + 6, BarState.tooltipAnchor.height / 2)
            : Qt.point(0, 0)

        visible: show
        z: 10
        x: anchorPos.x
        y: anchorPos.y - height / 2
        radius: 6
        color: Config.surface
        border.color: Config.overlay
        border.width: 1
        width: tipColumn.implicitWidth + 12
        height: tipColumn.implicitHeight + 6

        Column {
            id: tipColumn
            anchors.centerIn: parent
            Text {
                text: BarState.tooltipText
                color: Config.text
                font.family: Config.font
                font.pixelSize: 11
            }
            Text {
                visible: text !== ""
                text: BarState.tooltipSubtext
                color: Config.subtext
                font.family: Config.font
                font.pixelSize: 10
            }
        }
    }
}
