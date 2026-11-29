pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Tracks how often/recently each launcher entry is actually launched, so the
// launcher can surface a "Suggested" section and nudge search ranking toward
// what you actually run. Persisted the same way Wallpapers.qml persists its
// state — a plain file under XDG_STATE_HOME, no daemon required.
Singleton {
    id: root

    property var stats: ({})   // desktop-entry id -> { count, last (epoch ms) }

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/pillbar"
    readonly property string stateFile: stateDir + "/launcher-usage.json"

    // Frecency-ish score: raw use count, halved roughly every two weeks of disuse.
    function score(id) {
        const s = root.stats[id];
        if (!s) return 0;
        const ageDays = (Date.now() - s.last) / 86400000;
        return s.count / (1 + ageDays / 14);
    }

    function record(id) {
        if (!id) return;
        const prev = root.stats[id];
        const next = Object.assign({}, root.stats);
        next[id] = { count: (prev?.count ?? 0) + 1, last: Date.now() };
        root.stats = next;
        save.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$3"',
            "sh", root.stateDir, JSON.stringify(next), root.stateFile];
        save.running = true;
    }

    Process { id: save }

    Process {
        id: load
        running: true
        command: ["cat", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.stats = JSON.parse(text) || {}; }
                catch (e) { root.stats = {}; }
            }
        }
    }
}
