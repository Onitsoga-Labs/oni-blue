// Oni Blue emoji: a DMS launcher plugin. Super+. opens the launcher with ":" typed.
// Search by name or keyword ("heart", "lol", "+1", "flag jp"). Enter types the emoji
// into the app you were in and copies it (or only copies it; see settings).
// Shift+Enter pastes it the DMS way. Right-click (or Tab) gives the other skin tones
// and the other way to send it. Recent and most used come first.
//
// Settings live in DMS's plugin settings; recent and most used in
// ~/.local/state/dms/plugins/oniEmoji_state.json. Nothing is written to this folder.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import "emoji.js" as Emoji

Item {
    id: root

    readonly property string pluginId: "oniEmoji"
    readonly property string emojiFile: "/usr/share/unicode/emoji/emoji-test.txt"
    readonly property string annotationDir: "/usr/share/unicode/cldr/common/annotations/"

    property var pluginService: null
    property string trigger: ":"

    signal itemsChanged

    // Settings
    property string enterAction: "type"   // "type" or "copy"
    property int skinTone: 0              // 0 = none, 1..5 light to dark
    property bool recentFirst: true

    // State
    property var usage: ({ recent: [], uses: {} })
    property string category: ""

    property var db: null

    Component.onCompleted: {
        loadSettings();
        loadUsage();
    }

    Connections {
        target: root.pluginService
        enabled: root.pluginService !== null
        function onPluginDataChanged(changedId) {
            if (changedId === root.pluginId)
                root.loadSettings();
        }
        function onPluginStateChanged(changedId) {
            if (changedId === root.pluginId)
                root.loadUsage();
        }
    }

    function setting(key, fallback) {
        return pluginService ? pluginService.loadPluginData(pluginId, key, fallback) : fallback;
    }

    function loadSettings() {
        trigger = setting("trigger", ":");
        enterAction = setting("enterAction", "type") === "copy" ? "copy" : "type";
        const tone = parseInt(setting("skinTone", "0"));
        skinTone = tone >= 0 && tone <= 5 ? tone : 0;
        recentFirst = setting("recentFirst", true) !== false;
    }

    // Saved lists can come back as a QVariantList; make them plain arrays
    function toArray(v) {
        return v && typeof v.length === "number" && typeof v !== "string" ? Array.prototype.slice.call(v) : [];
    }

    function loadUsage() {
        if (!pluginService)
            return;
        let recent = pluginService.loadPluginState(pluginId, "recent", null);
        const uses = pluginService.loadPluginState(pluginId, "uses", {});
        if (recent === null) {
            // First run: bring over the recent list of the old "emojiPicker" plugin
            const old = pluginService.loadPluginData("emojiPicker", "recent", []);
            recent = toArray(old).map(Emoji.baseKey).slice(0, Emoji.MAX_RECENT);
            pluginService.savePluginState(pluginId, "recent", recent);
        }
        usage = {
            recent: toArray(recent),
            uses: uses && typeof uses === "object" ? uses : {}
        };
    }

    // Read a file once and let it go; the parsed list is all we keep.
    Component {
        id: reader
        FileView {
            blockLoading: true
            printErrors: false
        }
    }

    function readFile(path) {
        const fv = reader.createObject(root, { path: path });
        if (!fv)
            return "";
        const text = fv.text() || "";
        fv.destroy();
        return text;
    }

    // DMS asks for items right after it creates the plugin, so the list is read then,
    // on the first search, not at shell start.
    function ensureLoaded() {
        if (db)
            return;
        const parsed = Emoji.parseTest(readFile(emojiFile));
        // Keywords are optional (cldr-emoji-annotation). English always, plus the
        // user's language when there is a file for it.
        Emoji.addAnnotations(parsed, readFile(annotationDir + "en.xml"));
        const locale = Qt.locale().name || "";
        const lang = locale.split("_")[0];
        if (lang && lang !== "en" && lang !== "C") {
            if (!Emoji.addAnnotations(parsed, readFile(annotationDir + locale + ".xml")))
                Emoji.addAnnotations(parsed, readFile(annotationDir + lang + ".xml"));
        }
        db = parsed;
        if (parsed.list.length === 0)
            console.warn("oniEmoji: no emoji found in", emojiFile);
    }

    // Launcher API

    function getCategories() {
        return Emoji.CATEGORIES;
    }

    function setCategory(categoryId) {
        category = categoryId === "all" ? "" : (categoryId || "");
    }

    function getItems(query) {
        ensureLoaded();
        const hits = Emoji.search(db, query, {
            category: category,
            usage: usage,
            personalFirst: recentFirst
        });
        const typing = enterAction === "type";
        const primary = {
            name: typing ? "Type" : "Copy",
            icon: typing ? "keyboard" : "content_copy",
            action: "execute"
        };
        const items = [];
        for (let i = 0; i < hits.length; i++) {
            const e = hits[i].e;
            const c = Emoji.withTone(e, skinTone);
            items.push({
                id: e.k,
                name: e.n,
                icon: "unicode:" + c,
                comment: hits[i].mine ? "Recent" : Emoji.GROUP_LABEL[e.g],
                action: c,
                emojiKey: e.k,
                categories: ["Emoji"],
                primaryAction: primary,
                // Keep our order: DMS otherwise re-ranks by name and drops keyword matches
                _preScored: 100000 - i
            });
        }
        return items;
    }

    function executeItem(item) {
        if (item && item.action)
            deliver(item, item.action, enterAction);
    }

    function deliver(item, c, mode) {
        remember(item);
        category = ""; // DMS resets it on the next ":", but not for plain launcher searches
        Quickshell.execDetached(["dms", "cl", "copy", c]);
        if (mode === "copy") {
            ToastService.showInfo("Copied " + c);
            return;
        }
        // Type it into the app that had focus, once the launcher has closed
        Quickshell.execDetached(["sh", "-c", "sleep 0.2; exec wtype -- \"$1\"", "wtype", c]);
    }

    // Right-click or Tab: the other way to send it, and the other skin tones
    function getContextMenuActions(item) {
        if (!item || !item.action)
            return [];
        const actions = [];
        if (enterAction === "type")
            actions.push({ icon: "content_copy", text: "Copy only", closeLauncher: true, action: () => deliver(item, item.action, "copy") });
        else
            actions.push({ icon: "keyboard", text: "Type it", closeLauncher: true, action: () => deliver(item, item.action, "type") });
        const e = db ? db.byKey[item.emojiKey] : null;
        if (e && e.t) {
            for (let t = 0; t <= 5; t++) {
                const c = Emoji.withTone(e, t);
                if (c === item.action)
                    continue;
                actions.push({ icon: "back_hand", text: c + "  " + Emoji.TONE_LABELS[t], closeLauncher: true, action: () => deliver(item, c, enterAction) });
            }
        }
        return actions;
    }

    // Shift+Enter: DMS copies this, then pastes into the focused window
    function getPasteText(item) {
        if (!item || !item.action)
            return null;
        remember(item);
        return item.action;
    }

    function remember(item) {
        const k = item.emojiKey || item.id;
        if (!k)
            return;
        usage = Emoji.remember(usage, k);
        if (pluginService) {
            pluginService.savePluginState(pluginId, "recent", usage.recent);
            pluginService.savePluginState(pluginId, "uses", usage.uses);
        }
    }
}
