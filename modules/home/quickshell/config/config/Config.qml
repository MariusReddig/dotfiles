pragma Singleton
import QtQuick
import Quickshell

// Every tunable lives here.
Singleton {
    // ── geometry ────────────────────────────────────────────────
    readonly property int margin: 8          // gap between screen edge and pill
    readonly property int padding: 8         // inner padding of the pill
    readonly property int dotSize: 14        // size of the "seed" the bar forms out of
    readonly property int maxRadius: 22      // pill radius cap (big views stay rounded-rect)

    // ── timing (ms) ─────────────────────────────────────────────
    readonly property int formMs: 170        // hidden → dot
    readonly property int fadeMs: 120        // content fade when morphing between views
    readonly property int morphMs: 320       // dot ↔ view, view ↔ view resize

    // How long the pill stays visible when not hovered. Hovering pauses it.
    readonly property int visibleMs: 5000

    // Auto-hide per state. 0 = stays until toggled / Esc / click outside.
    readonly property var autoHide: ({
        workspaces: visibleMs,
        status: visibleMs,
        toast: visibleMs,
        calendar: visibleMs,
        media: visibleMs,
        tray: visibleMs,
        notifications: visibleMs,
        launcher: 0,
        wallpapers: 0
    })

    // States that take keyboard focus when opened on purpose.
    readonly property var interactiveModes: ["calendar", "launcher", "wallpapers", "media", "tray", "notifications"]

    // Clicking anywhere outside the pill closes it (when it was opened on purpose;
    // automatic pop-ups — edge reveal, workspace switch, toast — never eat clicks).
    readonly property bool closeOnOutsideClick: true

    // ── behaviour ───────────────────────────────────────────────
    readonly property bool flashWorkspaces: true      // switching workspace shows the workspaces state
    readonly property bool toastOnNotification: true  // pop a toast when the bar is hidden
    readonly property bool scrollCycles: true         // mouse wheel on the pill cycles states
    readonly property int launcherRows: 8             // visible rows; the list scrolls beyond that
    // Desktop-entry ids (the .desktop filename minus the extension) to never
    // show in the launcher — CLI/tooling wrappers and config-only utilities
    // that have a .desktop file but aren't something you'd "launch" from here.
    // Find an id with: basename $(readlink -f ~/.nix-profile/share/applications/*.desktop) .desktop
    readonly property var launcherHidden: [
        "nvim", "vim", "gvim", "qt5ct", "qt6ct"
    ]
    // Browse mode (empty search) groups apps by their first matching freedesktop
    // category below, in this order; anything matching none lands in "Other".
    // LibreOffice's components, for example, all declare "Office" and cluster
    // together automatically — no per-app bookkeeping needed.
    readonly property var launcherCategories: [
        "Office", "Graphics", "AudioVideo", "Video", "Audio", "Network",
        "Development", "Game", "Education", "Science", "System", "Settings", "Utility"
    ]
    readonly property string launcherOtherCategory: "Other"
    // Most-used apps shown in their own section above the categories. 0 disables it.
    readonly property int launcherSuggestedCount: 4
    // How much a frecency score of 1.0 (used ~daily) is worth, in the same units
    // as Fuzzy's match score — lets usage nudge search ranking without
    // overriding an actually-better text match.
    readonly property real launcherUsageWeight: 20
    readonly property int wallpaperRows: 3            // visible grid rows; the grid scrolls beyond that

    // ── top-edge reveal ─────────────────────────────────────────
    readonly property bool revealOnEdge: true
    readonly property string revealMode: "workspaces" // state shown when the mouse hits the top edge
    readonly property int revealDelay: 150            // ms the mouse must rest at the edge
    readonly property int revealEdge: 2               // height of the trigger strip in px
    // Width of the trigger strip, centred on screen — only the area the pill
    // actually occupies, not the full monitor width. Keeps fullscreen windows'
    // own top edge (title bar, window controls near the corners) from
    // accidentally revealing the bar.
    readonly property int revealWidth: 420

    // ── wallpapers ──────────────────
    readonly property string wallpaperDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    // %f is replaced by the image path. Examples:
    //   swww:      ["swww", "img", "%f", "--transition-type", "grow"]
    //   hyprpaper: ["sh", "-c", "hyprctl hyprpaper reload ,\"%f\""]
    readonly property var wallpaperCommand: ["awww", "img", "%f", "--transition-type", "grow"]
    readonly property bool closeOnWallpaperApply: false
    // Re-apply the last chosen wallpaper when pillbar starts, if the daemon isn't
    // already showing it. Query must exit non-zero while the daemon is down.
    readonly property bool restoreWallpaper: true
    readonly property var wallpaperQueryCommand: ["awww", "query"]
    readonly property var wallpaperRestoreCommand: ["awww", "img", "%f", "--transition-type", "none"]

    // Hyprland ≥ 0.54 with the Lua dispatcher needs hl.dsp.* syntax.
    // Set to false on older (hyprlang) builds.
    readonly property bool hyprlandLua: true

    // ── state icons (Nerd Font Material Design glyphs) ──────────
    // Shown on the left of every state that has an entry here.
    // Needs a Nerd Font, e.g. pkgs.nerd-fonts.symbols-only.
    readonly property string iconFont: "Symbols Nerd Font"
    readonly property var stateIcons: ({
        status: String.fromCodePoint(0xF029A),         // md-gauge
        calendar: String.fromCodePoint(0xF0E18),       // md-calendar_month_outline
        launcher: String.fromCodePoint(0xF003B),       // md-apps
        wallpapers: String.fromCodePoint(0xF02EF),     // md-image_multiple_outline
        media: String.fromCodePoint(0xF0387),          // md-music_note
        tray: String.fromCodePoint(0xF1294),           // md-tray
        notifications: String.fromCodePoint(0xF009C),  // md-bell_outline
        toast: String.fromCodePoint(0xF009F)           // md-bell_ring_outline
    })

    // Glyphs for the quick-settings icons in the tray state.
    readonly property var glyphs: ({
        wifi: [0xF092F, 0xF091F, 0xF0922, 0xF0925, 0xF0928].map(c => String.fromCodePoint(c)), // by strength
        wifiOff: String.fromCodePoint(0xF092E),
        ethernet: String.fromCodePoint(0xF0200),
        offline: String.fromCodePoint(0xF0A8E),
        vpn: String.fromCodePoint(0xF099D),
        bt: String.fromCodePoint(0xF00AF),
        btConnected: String.fromCodePoint(0xF00B1),
        btOff: String.fromCodePoint(0xF00B2),
        volHigh: String.fromCodePoint(0xF057E),
        volMid: String.fromCodePoint(0xF0580),
        volLow: String.fromCodePoint(0xF057F),
        volMute: String.fromCodePoint(0xF075F),
        mic: String.fromCodePoint(0xF036C),
        micOff: String.fromCodePoint(0xF036D),
        lock: String.fromCodePoint(0xF033E),
        check: String.fromCodePoint(0xF012C),
        refresh: String.fromCodePoint(0xF0450),
        radar: String.fromCodePoint(0xF0437),
        monitor: String.fromCodePoint(0xF0379), // md-monitor
        brightnessLow: String.fromCodePoint(0xF00DE),
        brightnessMid: String.fromCodePoint(0xF00DF),
        brightnessHigh: String.fromCodePoint(0xF00E0),
        // battery 0–100 % in steps of 10, discharging / charging
        battery: [0xF008E, 0xF007A, 0xF007B, 0xF007C, 0xF007D, 0xF007E, 0xF007F, 0xF0080, 0xF0081, 0xF0082, 0xF0079]
            .map(c => String.fromCodePoint(c)),
        batteryCharging: [0xF089C, 0xF089C, 0xF0086, 0xF0087, 0xF0088, 0xF089D, 0xF0089, 0xF089E, 0xF008A, 0xF008B, 0xF0085]
            .map(c => String.fromCodePoint(c)),
        batteryAlert: String.fromCodePoint(0xF0083),
        plug: String.fromCodePoint(0xF06A5),
        idleInhibit: String.fromCodePoint(0xF0176),    // md-coffee
        idleInhibitOff: String.fromCodePoint(0xF06CA), // md-coffee_outline
        themeDark: String.fromCodePoint(0xF0594),      // md-weather_night
        themeLight: String.fromCodePoint(0xF0599),     // md-weather_sunny
        themeAuto: String.fromCodePoint(0xF00E1)       // md-brightness_auto
    })

    // ── system status ───────────────────────────────────────────
    readonly property int batteryLow: 20        // % — battery turns red below this
    // Backlight control via brightnessctl. Leave the device empty to use the first
    // backlight brightnessctl finds; set e.g. "intel_backlight" to pick one.
    readonly property string backlightDevice: ""

    // ── colours (Catppuccin Mocha) ──────────────────────────────
    readonly property color bg: "#1e1e2e"
    readonly property color border: "#313244"
    readonly property color surface: "#313244"
    readonly property color overlay: "#45475a"
    readonly property color overlayHi: "#585b70"
    readonly property color text: "#cdd6f4"
    readonly property color subtext: "#a6adc8"
    readonly property color accent: "#89b4fa"
    readonly property color urgent: "#f38ba8"

    readonly property string font: "Inter"
}
