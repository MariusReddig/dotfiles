import QtQuick
import Quickshell
import Quickshell.Widgets
import "../config"
import "../state"
import "../services"
import "../utils"
import "../components"
import "tray"

// App launcher with fuzzy search. The list scrolls (wheel or keyboard).
//   ↑ ↓ / PgUp PgDn   move     Enter   launch     Esc   close
// "Wallpapers" is listed like an app and opens the wallpaper picker.
//
// Browsing (empty search) groups entries into a "Suggested" section (your
// most-used apps, via AppUsage) followed by freedesktop-category sections
// (Config.launcherCategories) — so e.g. all LibreOffice components land
// together under "Office" with no per-app bookkeeping. Typing a query drops
// back to a flat, fuzzy-ranked list, nudged by the same usage data.
FocusScope {
    id: root
    focus: true

    readonly property bool ownsIcon: true     // icon sits in the search row, not beside the pill
    readonly property int w: 460
    readonly property int rowH: 46

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight

    property int current: 0

    // Built-in entries that behave like apps.
    readonly property var builtins: [{
        id: "builtin:wallpapers",
        name: "Wallpapers",
        genericName: "Choose a desktop background",
        keywords: ["background", "wallpaper", "awww"],
        categories: ["Settings"],
        glyph: Config.stateIcons.wallpapers,
        run: () => BarState.request("wallpapers")
    }]

    // { flat: [{item, positions}], sections: [{at, title}] } — `at` is an
    // index into `flat` that a section header renders in front of.
    readonly property var results: {
        const q = header.text.trim();
        const items = DesktopEntries.applications.values
            .filter(e => !e.noDisplay && !Config.launcherHidden.includes(e.id))
            .map(e => ({ name: e.name, genericName: e.genericName || e.comment || "",
                         keywords: e.keywords ?? [], id: e.id, entry: e,
                         categories: e.categories ?? [] }))
            .concat(root.builtins);

        if (q !== "") {
            const out = [];
            for (const it of items) {
                const byName = Fuzzy.match(it.name, q);
                let score = byName ? byName.score : -Infinity;
                for (const [field, weight] of [[it.genericName, 0.6], [(it.keywords ?? []).join(" "), 0.5], [it.id ?? "", 0.4]]) {
                    const m = Fuzzy.match(field, q);
                    if (m) score = Math.max(score, m.score * weight);
                }
                if (score === -Infinity) continue;
                score += AppUsage.score(it.id) * Config.launcherUsageWeight;
                out.push({ item: it, score, positions: byName ? byName.positions : [] });
            }
            out.sort((a, b) => b.score - a.score);
            return { flat: out, sections: [] };
        }

        const plain = it => ({ item: it, positions: [] });
        const byName = (a, b) => a.item.name.localeCompare(b.item.name);

        const suggested = Config.launcherSuggestedCount > 0
            ? items
                .map(it => ({ it, s: AppUsage.score(it.id) }))
                .filter(x => x.s > 0)
                .sort((a, b) => b.s - a.s)
                .slice(0, Config.launcherSuggestedCount)
                .map(x => plain(x.it))
            : [];

        const groups = new Map();
        for (const it of items) {
            const cat = Config.launcherCategories.find(c => it.categories.includes(c)) ?? Config.launcherOtherCategory;
            if (!groups.has(cat)) groups.set(cat, []);
            groups.get(cat).push(plain(it));
        }
        for (const g of groups.values()) g.sort(byName);

        const flat = [];
        const sections = [];
        if (suggested.length > 0) {
            sections.push({ at: 0, title: "Suggested" });
            flat.push(...suggested);
        }
        for (const cat of [...Config.launcherCategories, Config.launcherOtherCategory]) {
            const rows = groups.get(cat);
            if (!rows || rows.length === 0) continue;
            sections.push({ at: flat.length, title: cat });
            flat.push(...rows);
        }
        return { flat, sections };
    }

    readonly property var flatItems: root.results.flat

    // flatItems interleaved with header pseudo-rows for the ListView to render.
    readonly property var rows: {
        const sections = root.results.sections;
        if (sections.length === 0)
            return root.flatItems.map((it, i) => ({ header: false, index: i }));
        const out = [];
        let si = 0;
        for (let i = 0; i < root.flatItems.length; i++) {
            while (si < sections.length && sections[si].at === i) {
                out.push({ header: true, title: sections[si].title });
                si++;
            }
            out.push({ header: false, index: i });
        }
        return out;
    }

    // Where `current` (an index into flatItems) actually sits in `rows`.
    readonly property int currentRow: root.rows.findIndex(r => !r.header && r.index === root.current)

    function move(delta) {
        if (flatItems.length === 0) return;
        current = Math.max(0, Math.min(flatItems.length - 1, current + delta));
        list.positionViewAtIndex(currentRow, ListView.Contain);
    }

    function launch(it) {
        if (!it) return;
        AppUsage.record(it.id);
        if (it.run) { it.run(); return; }        // builtin: morphs to its own state
        console.info("pillbar: launching", it.id, "→", it.entry.command);
        try {
            it.entry.execute();
        } catch (err) {
            console.warn("pillbar: execute() failed, falling back:", err);
            Quickshell.execDetached(it.entry.command);
        }
        BarState.close();
    }

    function icon(name) {
        return Quickshell.iconPath(name ?? "", true) || Quickshell.iconPath("application-x-executable", true);
    }

    function grabFocus() { header.grabFocus(); }

    Component.onCompleted: { grabFocus(); Qt.callLater(grabFocus); }
    Connections {
        target: BarState
        function onPhaseChanged() { if (BarState.phase === "open") Qt.callLater(root.grabFocus); }
    }
    Timer { running: true; interval: 80; onTriggered: root.grabFocus() }

    Column {
        id: column
        spacing: 6

        SearchHeader {
            id: header
            fullWidth: root.w
            placeholder: "Search applications…"
            icon: Config.stateIcons.launcher

            onTextChanged: { root.current = 0; list.positionViewAtBeginning(); }
            onKeyPressed: e => {
                switch (e.key) {
                case Qt.Key_Escape: BarState.close(); break;
                case Qt.Key_Down: root.move(1); break;
                case Qt.Key_Up: root.move(-1); break;
                case Qt.Key_PageDown: root.move(Config.launcherRows); break;
                case Qt.Key_PageUp: root.move(-Config.launcherRows); break;
                case Qt.Key_Return:
                case Qt.Key_Enter: root.launch(root.flatItems[root.current]?.item); break;
                case Qt.Key_Tab: break;   // swallow: launcher is not part of the cycle
                default: return;
                }
                e.accepted = true;
            }
        }

        Text {
            visible: root.flatItems.length === 0
            width: root.w
            horizontalAlignment: Text.AlignHCenter
            topPadding: 10
            bottomPadding: 10
            text: "No matches"
            color: Config.subtext
            font.family: Config.font
            font.pixelSize: 13
        }

        Item {
            visible: root.flatItems.length > 0
            width: root.w
            height: list.height

        ListView {
            id: list
            width: root.w
            height: Math.min(list.contentHeight, Config.launcherRows * root.rowH)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.rows
            currentIndex: root.currentRow
            highlightFollowsCurrentItem: false

            // `rows` is a fresh array every time it recomputes — including
            // when DesktopEntries' own list changes underneath us, not just on
            // a search keystroke. Reassigning `model` to a new array resets the
            // view's scroll position to the top regardless of `currentIndex`,
            // so explicitly put it back where the current selection actually is.
            onModelChanged: Qt.callLater(() => list.positionViewAtIndex(root.currentRow, ListView.Contain))

            delegate: Item {
                id: row
                required property var modelData

                readonly property bool isHeader: modelData.header
                readonly property var it: isHeader ? null : root.flatItems[modelData.index].item
                readonly property var positions: isHeader ? [] : root.flatItems[modelData.index].positions

                width: list.width - (scrollbar.visible ? 8 : 0)
                height: isHeader ? 28 : root.rowH

                Text {
                    visible: row.isHeader
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.isHeader ? row.modelData.title : ""
                    color: Config.subtext
                    font.family: Config.font
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.capitalization: Font.AllUppercase
                }

                Rectangle {
                    visible: !row.isHeader
                    anchors.fill: parent
                    radius: 16
                    color: !row.isHeader && row.modelData.index === root.current ? Config.surface : "transparent"

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12

                        Item {
                            width: 28
                            height: 28
                            anchors.verticalCenter: parent.verticalCenter
                            IconImage {
                                anchors.centerIn: parent
                                visible: !row.isHeader && !row.it.glyph
                                implicitSize: 26
                                source: row.isHeader || row.it.glyph ? "" : root.icon(row.it.entry.icon)
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !row.isHeader && !!row.it.glyph
                                text: row.isHeader ? "" : (row.it.glyph ?? "")
                                color: Config.accent
                                font.family: Config.iconFont
                                font.pixelSize: 22
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                textFormat: Text.StyledText
                                text: row.isHeader ? "" : Fuzzy.highlight(row.it.name, row.positions, Config.accent)
                                color: Config.text
                                font.family: Config.font
                                font.pixelSize: 13
                            }
                            Text {
                                visible: text !== ""
                                width: root.w - 90
                                elide: Text.ElideRight
                                text: row.isHeader ? "" : row.it.genericName
                                color: Config.subtext
                                font.family: Config.font
                                font.pixelSize: 11
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.current = row.modelData.index
                        onClicked: root.launch(row.it)
                    }
                }
            }

        }

        // scroll indicator — draggable, and click-to-jump on the track
        Item {
            id: scrollbar
            visible: list.contentHeight > list.height
            anchors.right: parent.right
            anchors.top: parent.top
            width: 10   // wider hit target than the visible thumb
            height: list.height

            Rectangle {
                id: thumb
                anchors.horizontalCenter: parent.horizontalCenter
                width: 4
                radius: 2
                color: scrollArea.pressed ? Config.overlayHi : Config.overlay
                y: list.visibleArea.yPosition * scrollbar.height
                height: Math.max(20, list.visibleArea.heightRatio * scrollbar.height)
            }

            MouseArea {
                id: scrollArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function scrollTo(y) {
                    const usable = scrollbar.height - thumb.height;
                    if (usable <= 0) return;
                    const frac = Math.max(0, Math.min(1, (y - thumb.height / 2) / usable));
                    list.contentY = frac * (list.contentHeight - list.height);
                }
                onPressed: m => scrollTo(m.y)
                onPositionChanged: m => { if (pressed) scrollTo(m.y); }
            }
        }
        }
    }
}
