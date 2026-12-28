pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../config"

// Per-monitor DPMS (display on/off) via Hyprland. Deliberately only blanks
// the signal — it never disables a monitor from Hyprland's layout, so
// workspaces pinned to it stay put and re-enabling is instant.
Singleton {
    id: root

    property var list: []   // [{ name, description, x, dpmsOn, focused }]
    readonly property bool available: list.length > 1

    function refresh() { restart(listProc); }

    // The focused monitor is deliberately not switchable from here — blanking
    // the screen you're clicking from would strand the pointer and keyboard.
    function setDpms(name, on) {
        const mon = list.find(m => m.name === name);
        if (mon?.focused) return;
        const action = on ? "on" : "off";
        Hyprland.dispatch(Config.hyprlandLua
            ? `hl.dsp.dpms({ action = "${action}", monitor = "${name}" })`
            : `dpms ${action},${name}`);
        refreshDelay.restart();
    }

    function toggle(name) {
        const mon = list.find(m => m.name === name);
        if (!mon) return;
        setDpms(name, !mon.dpmsOn);
    }

    // ── internals ───────────────────────────────────────────────
    function restart(proc) {
        if (proc.running) proc.again = true;
        else proc.running = true;
    }

    component HyprProc: Process {
        property bool again: false
        onRunningChanged: if (!running && again) { again = false; running = true; }
    }

    HyprProc {
        id: listProc
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const monitors = JSON.parse(text);
                    root.list = monitors.map(m => ({
                        name: m.name,
                        description: m.description || m.name,
                        x: m.x,
                        dpmsOn: !!m.dpmsStatus,
                        focused: !!m.focused
                    })).sort((a, b) => a.x - b.x);
                } catch (e) {
                    console.warn("pillbar: failed to parse hyprctl monitors:", e);
                }
            }
        }
    }

    // Hyprland.dispatch() has no completion signal to hook a refresh to.
    Timer { id: refreshDelay; interval: 250; onTriggered: root.refresh() }

    // Catches DPMS changes made elsewhere (idle lock, a monitor key, the old
    // waybar toggle) without needing a push event from Hyprland.
    Timer { running: true; repeat: true; interval: 5000; onTriggered: root.refresh() }

    Component.onCompleted: refresh()
}
