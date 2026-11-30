pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Dark / light / auto theme mode, independent of which wallpaper is picked.
// "dark"/"light" force that wallust palette regardless of the image; "auto"
// decides per-wallpaper from its mean brightness (imagemagick).
//
// Persisted like Wallpapers' own state, to ~/.local/state/pillbar/theme-mode.
// Applying only *regenerates* wallust's colors.css / qt{5,6}ct files - per
// wallust.toml, already-open GTK/Qt apps won't repaint until relaunched.
Singleton {
    id: root

    property string mode: "auto"        // "dark" | "light" | "auto"
    property string resolvedStyle: "dark"
    property string lastPath: ""

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/pillbar"
    readonly property string stateFile: stateDir + "/theme-mode"
    readonly property var order: ["dark", "light", "auto"]

    function cycle(path) {
        setMode(order[(order.indexOf(mode) + 1) % order.length], path);
    }

    function setMode(newMode, path) {
        mode = newMode;
        save.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$3"', "sh", stateDir, newMode, stateFile];
        save.running = true;
        applyFor(path);
    }

    // Re-theme for a (possibly new) wallpaper under the current mode.
    function applyFor(path) {
        if (!path) return;
        lastPath = path;
        if (mode === "auto") {
            // A plain full-frame average gets skewed by any large bright
            // region (e.g. pale hair/sky on an otherwise dark image) into
            // calling an obviously dark wallpaper "light". Reducing to a
            // handful of colors and picking the most *common* one - the
            // color that actually dominates the image - tracks what a
            // viewer would call dark/light far more reliably.
            brightness.running = false;
            brightness.command = ["magick", path, "-resize", "50x50", "-colors", "5", "-format", "%c", "histogram:info:"];
            brightness.running = true;
        } else {
            commit(mode, path);
        }
    }

    function dominantStyle(histogram) {
        let best = null, bestCount = -1;
        for (const line of histogram.split("\n")) {
            const m = line.match(/^\s*(\d+):\s*\([^)]*\)\s*#([0-9A-Fa-f]{6})/);
            if (!m) continue;
            const count = parseInt(m[1], 10);
            if (count > bestCount) { bestCount = count; best = m[2]; }
        }
        if (!best) return "dark";
        const r = parseInt(best.slice(0, 2), 16) / 255;
        const g = parseInt(best.slice(2, 4), 16) / 255;
        const b = parseInt(best.slice(4, 6), 16) / 255;
        const luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        return luma >= 0.5 ? "light" : "dark";
    }

    function commit(style, path) {
        resolvedStyle = style;
        Quickshell.execDetached(["wallust", "run", "--skip-sequences", "-p", style, path]);
        // Keeps libadwaita's own dark/light signal (icons, non-color chrome)
        // in sync with the palette wallust just generated.
        Quickshell.execDetached([
            "gsettings", "set", "org.gnome.desktop.interface", "color-scheme",
            style === "light" ? "prefer-light" : "prefer-dark"
        ]);
    }

    Process { id: save }

    Process {
        id: brightness
        stdout: StdioCollector {
            onStreamFinished: root.commit(root.dominantStyle(text), root.lastPath)
        }
    }

    Process {
        id: load
        running: true
        command: ["cat", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim();
                if (root.order.includes(m)) root.mode = m;
            }
        }
    }
}
