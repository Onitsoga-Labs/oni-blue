import QtQuick
import Quickshell
import qs.Common
import qs.Services
import "Calc.js" as Calc
import "Model.js" as M

// What the launcher shows and does. The window (LauncherPanel.qml) draws it.
// DMS's results come from DmsBridge (DMS's own launcher Controller); our parts
// (calculator, units, run a command, web search, web-app groups) are added here.
Item {
    id: root

    required property var cfg            // settings, from the daemon
    property var screen: null
    property bool active: false
    property int columns: 8
    property var webAppInfo: ({})        // desktop id → { profileName, browserName }
    property var calcHistory: []         // [{ expression, display, copy }]
    property var runHistory: []          // ["command", ...]

    signal done
    signal editRequested(var app)
    signal historyChanged

    readonly property alias bridge: bridge

    // Our words in the person's language (translations/<lang>.json); DMS's own words
    // through I18n.tr, so the desktop says them one way
    function t(s) {
        return I18n.trFor("oniLauncher", s);
    }

    // ── State ──
    property string text: ""             // what's in the search field
    property var mode: null              // { kind: "dms"|"calc"|"run"|"web", trigger, id, name, icon }
    property string chip: "all"
    property var sections: []
    property var sel: null               // { s, i }
    property int actionIndex: 0          // highlighted action in the preview pane
    property string confirmKey: ""       // power action waiting for a second Enter
    property bool _textChanged: true
    property bool _userMoved: false      // the person picked an item since the text changed

    readonly property var rows: M.buildRows(sections, columns)
    readonly property var current: sel && sections[sel.s] && sections[sel.s].items ? (sections[sel.s].items[sel.i] || null) : null
    readonly property var currentActions: current ? actionsFor(current) : []
    readonly property string query: text.trim()
    readonly property bool home: !mode && query === ""
    readonly property int count: M.countItems(sections)

    DmsBridge {
        id: bridge
        active: root.active
        onExecuted: root.done()
    }

    Connections {
        target: bridge.controller
        function onSearchQueryRequested(q) {
            root.setText(q);
        }
    }

    // DMS's results changed (typing, files and plugins arriving later): redraw
    Connections {
        target: bridge
        function onSectionsChanged() {
            root.schedule();
        }
    }

    onCfgChanged: schedule()
    onWebAppInfoChanged: schedule()

    // ── Opening ──
    function open(initial) {
        mode = null;
        chip = "all";
        text = "";
        confirmKey = "";
        actionIndex = 0;
        sel = null;
        _textChanged = true;
        _userMoved = false;
        const m = M.matchTrigger(initial || "", allTriggers());
        if (m) {
            mode = modeFor(m);
            text = m.rest;
        } else {
            text = initial || "";
        }
        bridge.open(dmsQuery(), text ? "all" : "apps");
        if (!text && !mode)
            bridge.setAppCategory(bridge.allLabel());
        rebuild();
    }

    // ── Typing ──
    // Returns the text the field should show (a trigger typed first becomes a chip).
    function setText(t) {
        let v = t || "";
        let entered = false;
        if (!mode) {
            const m = M.matchTrigger(v, allTriggers());
            if (m) {
                mode = modeFor(m);
                v = m.rest;
                entered = true;
            }
        }
        // "pw " leaves the field empty, but the mode is new: search it anyway
        if (v === text && !entered)
            return v;
        text = v;
        chip = "all";
        confirmKey = "";
        _textChanged = true;
        _userMoved = false;
        pushQuery();
        return v;
    }

    // Backspace in an empty field leaves the mode
    function leaveMode() {
        if (!mode)
            return false;
        mode = null;
        chip = "all";
        _textChanged = true;
        _userMoved = false;
        pushQuery();
        return true;
    }

    function pushQuery() {
        if (mode && mode.kind !== "dms")
            bridge.setQuery("");
        else
            bridge.setQuery(dmsQuery());
        if (!mode && query === "")
            bridge.setAppCategory(bridge.allLabel());
        schedule();
    }

    function dmsQuery() {
        if (mode && mode.kind === "dms")
            return mode.trigger + text;
        if (mode)
            return "";
        return text;
    }

    function ourTriggers() {
        const t = [];
        if (cfg.runOn && cfg.runTrigger)
            t.push({ "trigger": cfg.runTrigger, "kind": "run", "id": "run" });
        if (cfg.calcOn && cfg.calcTrigger)
            t.push({ "trigger": cfg.calcTrigger, "kind": "calc", "id": "calc" });
        if (cfg.webOn && cfg.webTrigger)
            t.push({ "trigger": cfg.webTrigger, "kind": "web", "id": "web" });
        return t;
    }

    function allTriggers() {
        // Ours first: they win over a DMS plugin with the same trigger
        const mine = ourTriggers();
        const taken = {};
        for (const t of mine)
            taken[t.trigger] = true;
        return mine.concat(bridge.triggers().filter(t => !taken[t.trigger]));
    }

    function modeFor(m) {
        if (m.kind === "run")
            return { "kind": "run", "trigger": m.trigger, "id": "run", "name": t("Run"), "icon": "terminal" };
        if (m.kind === "calc")
            return { "kind": "calc", "trigger": m.trigger, "id": "calc", "name": t("Calculator"), "icon": "calculate" };
        if (m.kind === "web")
            return { "kind": "web", "trigger": m.trigger, "id": "web", "name": t("Web search"), "icon": "travel_explore" };
        const meta = bridge.pluginMeta(m.id);
        return { "kind": "dms", "trigger": m.trigger, "id": m.id, "name": meta.name, "icon": meta.icon || "extension" };
    }

    // ── Chips ──
    readonly property var chips: {
        sections;
        if (mode && mode.kind === "dms") {
            const cats = bridge.activePluginCategories || [];
            if (cats.length <= 1)
                return [];
            return cats.map(c => ({ "id": c.id, "label": c.name, "icon": c.icon || "", "active": (bridge.activePluginCategory || "") === c.id }));
        }
        if (mode || !cfg.chips)
            return [];
        if (home) {
            // Chip id: "all", "webapps", "android" or DMS's category name (what DMS
            // filters by); key: the same, with DMS's English category name, for settings
            const all = bridge.allLabel();
            const byKey = {
                "all": { "id": "all", "label": all, "icon": "squares-four", "fallback": "apps" }
            };
            const keys = ["all"];
            const add = (key, id, label) => {
                const info = M.chipInfo(key);
                byKey[key] = { "id": id, "key": key, "label": label, "icon": info.icon, "fallback": info.fallback };
                keys.push(key);
            };
            if (cfg.webAppsOn && Object.keys(webAppInfo).length > 0)
                add("webapps", "webapps", t("Web apps"));
            if (bridge.hasAndroid)
                add("android", "android", "Android");
            for (const c of bridge.categories()) {
                if (c !== all)
                    add(categoryKey(c), c, c);
            }
            return M.orderChips(keys, cfg.chipOrder, cfg.chipHidden).map(k => Object.assign(byKey[k], { "active": byKey[k].id === chip }));
        }
        if (_all.length < 2)
            return [];
        const list = [{ "id": "all", "label": bridge.allLabel(), "icon": "squares-four", "fallback": "apps", "count": M.countItems(_all) }];
        for (const s of _all)
            list.push({ "id": s.id, "label": s.chip || s.title || s.id, "icon": M.sectionIcon(s.id), "fallback": s.icon || "", "count": s.items.length });
        return list.map(c => Object.assign(c, { "active": c.id === chip }));
    }

    // DMS's category name (in the person's language) → its English key
    function categoryKey(name) {
        for (const k of M.chipKeys()) {
            if (I18n.tr(k, M.chipInfo(k).context || undefined) === name)
                return k;
        }
        return name;
    }

    property var _all: []   // the search sections before a chip filters them

    function setChip(id) {
        if (mode && mode.kind === "dms") {
            bridge.setPluginCategory(id);
            return;
        }
        chip = id;
        _textChanged = true;
        _userMoved = false;
        if (home)
            bridge.setAppCategory(id === "all" || id === "webapps" || id === "android" ? bridge.allLabel() : id);
        schedule();
    }

    function chipByNumber(n) {
        const c = chips[n];
        if (c)
            setChip(c.id);
    }

    function nextChip(step) {
        if (chips.length === 0)
            return;
        let i = chips.findIndex(c => c.active);
        i = (i + step + chips.length) % chips.length;
        setChip(chips[i].id);
    }

    // DMS Settings → Launcher → Sort apps alphabetically changes the home list
    Connections {
        target: SettingsData
        function onSortAppsAlphabeticallyChanged() {
            if (root.active && root.home)
                root.bridge.controller.performSearch();
            root.schedule();
        }
    }

    // ── Building the sections ──
    property bool _pending: false
    function schedule() {
        if (_pending)
            return;
        _pending = true;
        Qt.callLater(rebuild);
    }

    function rebuild() {
        _pending = false;
        let out = [];
        if (mode && mode.kind === "calc")
            out = calcSections(true);
        else if (mode && mode.kind === "run")
            out = runSections();
        else if (mode && mode.kind === "web")
            out = webSections(true);
        else if (home)
            out = chip === "webapps" ? webAppSections() : chip === "android" ? androidSections() : homeSections();
        else {
            const ours = mode ? 0 : Math.max(M.matchPhrase(query, t("Launcher settings")), M.matchPhrase(query, "launcher settings"));
            if (!mode)
                out = calcSections(false);
            if (ours === 2)
                out = out.concat(settingsSection());
            out = out.concat(dmsSections());
            if (ours === 1)
                out = out.concat(settingsSection());
            if (!mode)
                out = out.concat(webSections(false));
            _all = out;
            if (chip !== "all" && !mode)
                out = out.filter(s => s.id === chip);
        }
        if (home || mode)
            _all = out;
        out = out.filter(s => s.items && s.items.length > 0);
        restoreSelection(out);
        sections = out;
    }

    function restoreSelection(out) {
        const prevKey = current ? current.key : "";
        let next = null;
        // Results come in batches (files and plugins answer later). Until the person
        // moves, the first result stays selected; after that, their pick is kept.
        if (!_textChanged && _userMoved && prevKey) {
            for (let s = 0; s < out.length && !next; s++) {
                for (let i = 0; i < out[s].items.length; i++) {
                    if (out[s].items[i].key === prevKey) {
                        next = { "s": s, "i": i };
                        break;
                    }
                }
            }
        }
        if (!next && out.length > 0)
            next = { "s": 0, "i": 0 };
        _textChanged = false;
        const nextItem = next ? out[next.s].items[next.i] : null;
        if (!nextItem || nextItem.key !== prevKey) {
            actionIndex = 0;
            confirmKey = "";
        }
        sel = next;
    }

    // DMS item → our entry
    function fromDms(it, view) {
        let icon = "";
        switch (it.iconType) {
        case "material":
            icon = "material:" + (it.icon || "apps");
            break;
        case "unicode":
            icon = "unicode:" + (it.icon || "");
            break;
        case "composite":
            icon = it.iconFull || "";
            break;
        default:
            icon = it.icon || "";
        }
        const primary = Theme.primary.toString();
        const web = M.isWebApp(it);
        const info = web ? webAppInfo[String((it.data && it.data.id) || "").replace(/\.desktop$/, "")] : null;
        const android = M.isAndroidId(M.desktopId(it));
        let badge = it.badgeLabel || "";
        if (!badge && it.source === "flatpak")
            badge = "Flatpak";
        if (web)
            badge = t("Web app");
        if (android)
            badge = "Android";
        return {
            "key": "d:" + it.type + ":" + it.id,
            "kind": "dms",
            "item": it,
            "title": it.name || "",
            "rich": it._hRich ? M.tint(it._hName, primary) : "",
            "subtitle": info && !it.subtitle ? info.profileName : (it.subtitle || ""),
            "richSub": it._hRich ? M.tint(it._hSub, primary) : "",
            "icon": icon,
            "badge": badge,
            "web": web,
            "android": android
        };
    }

    function dmsSections() {
        const src = bridge.sections || [];
        const out = [];
        const splitWeb = cfg.webAppsOn && !mode;
        for (const sec of src) {
            if (!sec.items || sec.items.length === 0)
                continue;
            let view = "list";
            if (sec.id.indexOf("plugin_") === 0 || (mode && mode.kind === "dms"))
                view = bridge.viewModeFor(sec.id) === "grid" ? "grid" : "list";
            const items = sec.items.map(it => fromDms(it));
            if (splitWeb && sec.id === "apps") {
                const apps = items.filter(e => !e.web);
                const web = items.filter(e => e.web);
                if (apps.length)
                    out.push({ "id": "apps", "title": I18n.tr("Apps"), "icon": "grid_view", "view": view, "items": apps });
                if (web.length)
                    out.push({ "id": "webapps", "title": t("Web apps"), "icon": "language", "view": view, "items": web });
                continue;
            }
            out.push({ "id": sec.id, "title": sec.id === "apps" ? I18n.tr("Apps") : (sec.title || ""), "icon": sec.icon || "", "view": view, "items": items });
        }
        return out;
    }

    function appItems() {
        const src = bridge.sections || [];
        let items = [];
        for (const sec of src) {
            if (sec.id === "apps" || sec.id === "favorites")
                items = items.concat(sec.items || []);
        }
        return items;
    }

    function homeSections() {
        const view = cfg.appsView === "list" ? "list" : "grid";
        const items = appItems().map(it => fromDms(it));
        const out = [];
        if (chip === "all") {
            const pins = bridge.pins(screen);
            if (pins.length > 0) {
                const byId = {};
                for (const e of items)
                    byId[bridge.appId(e.item)] = e;
                const pinned = [];
                for (const p of pins) {
                    if (byId[p])
                        pinned.push(Object.assign({}, byId[p], { "key": "pin:" + byId[p].key }));
                }
                if (pinned.length)
                    out.push({ "id": "pinned", "title": I18n.tr("Pinned"), "icon": "push_pin", "extra": t("also in the dock"), "view": view, "items": pinned });
            }
        }
        const alpha = SettingsData.sortAppsAlphabetically;
        out.push({
            "id": "apps",
            "title": chip === "all" ? t("All apps") : chip,
            "icon": chip === "all" ? "apps" : M.chipInfo(categoryKey(chip)).fallback,
            "extra": alpha ? "A–Z" : t("most used first"),
            "view": view,
            "items": items
        });
        return out;
    }

    function webAppSections() {
        const view = cfg.appsView === "list" ? "list" : "grid";
        const groups = {};
        const order = [];
        for (const it of appItems()) {
            if (!M.isWebApp(it))
                continue;
            const e = fromDms(it);
            const info = webAppInfo[String((it.data && it.data.id) || "").replace(/\.desktop$/, "")] || {};
            const g = (info.browserName || "") + "/" + (info.profileName || "");
            if (!groups[g]) {
                groups[g] = { "id": "web:" + g, "title": info.profileName || t("Web apps"), "icon": "language", "extra": info.browserName || "", "view": view, "items": [] };
                order.push(g);
            }
            groups[g].items.push(e);
        }
        return order.map(g => groups[g]);
    }

    // Android: our Android apps app, Android's Settings and the stores on top, then the
    // Android apps A–Z (ONI-175)
    function androidSections() {
        const view = cfg.appsView === "list" ? "list" : "grid";
        const g = M.androidGroups(appItems());
        if (!g)
            return [];
        return [
            { "id": "android", "title": "Android", "icon": "android", "view": view, "items": g.top.map(it => fromDms(it)) },
            { "id": "android-apps", "title": I18n.tr("Apps"), "icon": "apps", "extra": "A–Z", "view": view, "items": g.apps.map(it => fromDms(it)) }
        ];
    }

    // "launcher settings" finds the launcher's own settings page
    function settingsSection() {
        return [{
                "id": "oni-settings",
                "title": t("Launcher"),
                "icon": "tune",
                "view": "list",
                "items": [{ "key": "oni:settings", "kind": "settings", "title": t("Launcher settings"), "subtitle": "DMS " + I18n.tr("Settings") + " → " + I18n.tr("Plugins") + " → " + t("Launcher"), "icon": "material:tune" }]
            }];
    }

    function openSettings() {
        done();
        bridge.openPluginSettings("oniLauncher");
    }

    function calcSections(explicit) {
        const out = [];
        const q = query;
        const opts = {
            "math": cfg.calcOn && (explicit || cfg.calcInAll),
            "units": cfg.unitsOn && (explicit || cfg.unitsInAll),
            "explicit": explicit,
            "groupSep": Qt.locale().groupSeparator,
            "decimalSep": ".",
            "inFormat": t("%1 in %2")      // "100 km/h in mph"
        };
        if (!opts.math && !opts.units)
            return out;
        const res = q ? Calc.results(q, opts) : [];
        if (res.length > 0) {
            out.push({
                "id": "calc",
                "title": "",
                "chip": t("Calculator"),
                "icon": "calculate",
                "view": "hero",
                "items": res.map(r => ({
                            "key": "calc:" + r.kind,
                            "kind": "calc",
                            "title": r.display,
                            "subtitle": r.expression + " =",
                            "icon": "material:" + r.icon,
                            // Categories, listed so the translation check sees them
                            "badge": ({ "Area": t("Area"), "Data": t("Data"), "Length": t("Length"), "Mass": t("Mass"), "Speed": t("Speed"), "Temperature": t("Temperature"), "Time": t("Time"), "Volume": t("Volume") })[r.category] || r.category,
                            "data": r
                        }))
            });
        }
        if (explicit) {
            if (res.length === 0) {
                out.push({ "id": "calc-help", "title": "", "view": "list", "items": [info("calc-help", "calculate", q ? t("Keep typing") : t("Type a sum or a conversion"), t("Like (1299 × 0.85) + 49.99, 15% of 80, sqrt(2), 5 km in mi or 72 °F to °C."))] });
            }
            if (cfg.calcHistory && calcHistory.length > 0) {
                out.push({
                    "id": "calc-history",
                    "title": t("Recent results"),
                    "icon": "history",
                    "extra": t("kept on this computer"),
                    "view": "list",
                    "items": calcHistory.map((h, i) => ({
                                "key": "calch:" + i,
                                "kind": "calc",
                                "title": h.display,
                                "subtitle": h.expression + " =",
                                "icon": "material:history",
                                "data": h
                            }))
                });
            }
        }
        return out;
    }

    function info(key, icon, title, subtitle) {
        return { "key": "info:" + key, "kind": "info", "title": title, "subtitle": subtitle, "icon": "material:" + icon };
    }

    function runSections() {
        const out = [];
        const q = query;
        if (q) {
            out.push({ "id": "run", "title": "", "view": "list", "items": [{ "key": "run:now", "kind": "run", "title": q, "subtitle": t("Run this command"), "icon": "material:terminal", "data": { "command": q } }] });
        } else {
            out.push({ "id": "run-help", "title": "", "view": "list", "items": [info("run-help", "terminal", t("Type a command"), t("Enter runs it. Ctrl+Enter runs it in a terminal window."))] });
        }
        if (cfg.runHistory) {
            const lq = q.toLowerCase();
            const past = runHistory.filter(c => c !== q && (!lq || c.toLowerCase().indexOf(lq) >= 0));
            if (past.length > 0) {
                out.push({
                    "id": "run-history",
                    "title": t("Recent commands"),
                    "icon": "history",
                    "view": "list",
                    "items": past.map(c => ({ "key": "run:" + c, "kind": "run", "title": c, "subtitle": "", "icon": "material:history", "data": { "command": c } }))
                });
            }
        }
        return out;
    }

    function webSections(only) {
        if (!cfg.webOn || (!only && !cfg.webInAll))
            return [];
        const q = query;
        if (!q) {
            return only ? [{ "id": "web", "title": "", "view": "list", "items": [info("web-help", "travel_explore", t("Type what to search for"), t("Nothing is sent until you press Enter."))] }] : [];
        }
        const u = M.searchUrl(cfg.webEngine, cfg.webCustomUrl, q);
        if (u.problem)
            return [{ "id": "web", "title": only ? "" : t("Web"), "icon": "travel_explore", "view": "list", "items": [info("web-problem", "error", t("Your custom search address needs a fix"), t(u.problem) + " DMS " + I18n.tr("Settings") + " → " + I18n.tr("Plugins") + " → " + t("Launcher") + ".")] }];
        return [{
                "id": "web",
                "title": only ? "" : t("Web"),
                "icon": "travel_explore",
                "view": "list",
                "items": [{ "key": "web", "kind": "web", "title": t("Search %1 for “%2”").arg(u.name).arg(q), "subtitle": t("Opens in your browser. Sent only when you press Enter."), "icon": "material:travel_explore", "badge": cfg.webTrigger, "data": u }]
            }];
    }

    // ── Moving ──
    function select(s, i) {
        if (sel && sel.s === s && sel.i === i)
            return;
        sel = { "s": s, "i": i };
        _userMoved = true;
        actionIndex = 0;
        confirmKey = "";
    }

    function move(dir, pageRows) {
        const next = M.move(sections, rows, sel, dir, pageRows);
        if (next)
            select(next.s, next.i);
    }

    function isGrid() {
        return !!(sel && sections[sel.s] && sections[sel.s].view === "grid");
    }

    // ── Actions ──
    // [{ id, label, icon, keys, danger }]; the first one is what Enter does.
    function actionsFor(e) {
        const out = [];
        if (!e)
            return out;
        if (e.kind === "info")
            return out;
        if (e.kind === "settings") {
            out.push({ "id": "settings", "label": I18n.tr("Open"), "icon": "tune", "keys": ["↵"] });
            return out;
        }
        if (e.kind === "calc") {
            out.push({ "id": "copy", "label": t("Copy %1").arg(e.data.copy), "icon": "content_copy", "keys": ["↵"] });
            out.push({ "id": "paste", "label": t("Type it into the app"), "icon": "keyboard", "keys": ["Shift", "↵"] });
            return out;
        }
        if (e.kind === "run") {
            out.push({ "id": "run", "label": t("Run"), "icon": "play_arrow", "keys": ["↵"] });
            out.push({ "id": "terminal", "label": t("Run in a terminal"), "icon": "terminal", "keys": ["Ctrl", "↵"] });
            if (e.key !== "run:now")
                out.push({ "id": "forget", "label": t("Forget this command"), "icon": "delete", "keys": [] });
            return out;
        }
        if (e.kind === "web") {
            out.push({ "id": "web", "label": t("Search %1").arg(e.data.name), "icon": "travel_explore", "keys": ["↵"] });
            out.push({ "id": "copyUrl", "label": t("Copy the address"), "icon": "link", "keys": [] });
            return out;
        }
        const it = e.item;
        if (it.type === "app") {
            out.push({ "id": "open", "label": I18n.tr("Open"), "icon": "open_in_new", "keys": ["↵"] });
            const acts = it.actions || [];
            // The app's own "New Window" action, when it has one, is what Ctrl+Enter runs
            const own = acts.findIndex(a => String(a.name || "").trim().toLowerCase() === "new window");
            if (!it.isCore)
                out.push({ "id": own >= 0 ? "act:" + own : "new", "label": t("New window"), "icon": "add_box", "keys": ["Ctrl", "↵"] });
            for (let i = 0; i < acts.length; i++) {
                if (i !== own || it.isCore)
                    out.push({ "id": "act:" + i, "label": acts[i].name, "icon": acts[i].icon || "play_arrow", "keys": [] });
            }
            if (bridge.canLaunchOnDgpu(it))
                out.push({ "id": "dgpu", "label": t("Open on the graphics card"), "icon": "memory", "keys": [] });
            if (bridge.dockId(screen))
                out.push({ "id": "pin", "label": bridge.isPinned(it, screen) ? t("Unpin from the dock") : t("Pin to the dock"), "icon": bridge.isPinned(it, screen) ? "keep_off" : "push_pin", "keys": ["Ctrl", "D"] });
            if (bridge.isRegularApp(it)) {
                out.push({ "id": "edit", "label": t("Edit name, icon and options"), "icon": "edit", "keys": ["Ctrl", "E"] });
                out.push({ "id": "hide", "label": t("Hide from the launcher"), "icon": "visibility_off", "keys": ["Ctrl", "Del"] });
            }
            if (bridge.flatpakId(it))
                out.push({ "id": "uninstall", "label": t("Uninstall…"), "icon": "delete", "keys": [], "danger": true });
            return out;
        }
        // Everything else from DMS: the item's own primary action and actions
        const prim = it.primaryAction || { "name": I18n.tr("Open"), "icon": "open_in_new", "action": "execute" };
        if (M.needsConfirm(it) && confirmKey === e.key)
            out.push({ "id": "primary", "label": t("Press Enter again: %1").arg(it.name), "icon": "warning", "keys": ["↵"], "danger": true });
        else
            out.push({ "id": "primary", "label": M.powerAction(it) ? it.name : (prim.name || I18n.tr("Open")), "icon": M.powerAction(it) ? (it.iconType === "material" && it.icon ? it.icon : "power_settings_new") : (prim.icon || "open_in_new"), "keys": ["↵"] });
        const acts = (it.actions || []).filter(a => a.action !== prim.action);
        for (let i = 0; i < acts.length; i++) {
            const pasteKey = acts[i].action === "clipboard_paste" || acts[i].action === "clipboard_copy";
            out.push({ "id": "act:" + (it.actions || []).indexOf(acts[i]), "label": acts[i].name, "icon": acts[i].icon || "play_arrow", "keys": pasteKey ? ["Shift", "↵"] : [] });
        }
        const pacts = bridge.pluginActions(it);
        for (let i = 0; i < pacts.length; i++)
            out.push({ "id": "pact:" + i, "label": pacts[i].text || pacts[i].name || "", "icon": pacts[i].icon || "play_arrow", "keys": [] });
        if (it.type !== "clipboard" && bridge.canPaste(it))
            out.push({ "id": "paste", "label": I18n.tr("Paste"), "icon": "content_paste", "keys": ["Shift", "↵"] });
        return out;
    }

    // Enter, Ctrl+Enter, Shift+Enter on the selected item
    function activate(e, ctrl, shift) {
        if (!e)
            return;
        if (actionIndex > 0 && !ctrl && !shift) {
            const a = currentActions[actionIndex];
            if (a)
                return run(e, a.id);
        }
        if (e.kind === "calc")
            return run(e, shift ? "paste" : "copy");
        if (e.kind === "run")
            return run(e, ctrl ? "terminal" : "run");
        if (e.kind === "web")
            return run(e, "web");
        if (e.kind === "info")
            return;
        if (e.kind === "settings")
            return openSettings();
        const it = e.item;
        if (shift) {
            if (bridge.canPaste(it))
                bridge.paste(it);
            return;
        }
        if (it.type === "app") {
            if (!ctrl)
                return run(e, "open");
            const nw = currentActions.find(a => a.icon === "add_box" && a.keys.length === 2);
            return run(e, nw ? nw.id : "new");
        }
        run(e, "primary");
    }

    function run(e, id) {
        const it = e.item;
        if (id === "settings")
            return openSettings();
        if (id === "copy") {
            bridge.copy(e.data.copy);
            rememberCalc(e.data);
            bridge.toast(t("Copied %1").arg(e.data.copy));
            return done();
        }
        if (id === "paste" && e.kind === "calc") {
            rememberCalc(e.data);
            done();
            return bridge.pasteText(e.data.copy);
        }
        if (id === "run" || id === "terminal") {
            const cmd = e.data.command;
            if (id === "terminal")
                // A new line, not "; ": a command ending in & or holding a # still runs and waits
                Quickshell.execDetached([bridge.terminal(), "-e", "sh", "-c", cmd + "\nprintf '\\n%s' \"$1\"; read _", "sh", t("Press Enter to close.")]);
            else
                Quickshell.execDetached(["sh", "-c", cmd]);
            if (cfg.runHistory) {
                runHistory = M.remember(runHistory, cmd, 30);
                historyChanged();
            }
            return done();
        }
        if (id === "forget") {
            runHistory = runHistory.filter(c => c !== e.data.command);
            historyChanged();
            return schedule();
        }
        if (id === "web") {
            bridge.openUrl(e.data.url);
            return done();
        }
        if (id === "copyUrl") {
            bridge.copy(e.data.url);
            return done();
        }
        if (!it)
            return;
        switch (id) {
        case "open":
            return bridge.execute(it, false);
        case "new":
            return bridge.execute(it, true);
        case "dgpu":
            return bridge.executeAction(it, { "action": "launch_dgpu" });
        case "pin":
            bridge.togglePin(it, screen);
            return schedule();
        case "edit":
            return editRequested(it.data);
        case "hide":
            bridge.hideApp(it);
            return schedule();
        case "uninstall":
            bridge.uninstall(it);
            return done();
        case "paste":
            return bridge.paste(it);
        case "primary":
            if (M.needsConfirm(it) && confirmKey !== e.key) {
                confirmKey = e.key;
                actionIndex = 0;
                return;
            }
            confirmKey = "";
            return bridge.execute(it, false);
        }
        if (id.indexOf("act:") === 0) {
            const a = (it.actions || [])[parseInt(id.slice(4))];
            if (a)
                bridge.executeAction(it, a);
            return;
        }
        if (id.indexOf("pact:") === 0) {
            const a = bridge.pluginActions(it)[parseInt(id.slice(5))];
            if (a)
                bridge.runPluginAction(a);
        }
    }

    function shortcut(id) {
        const e = current;
        if (!e || e.kind !== "dms")
            return false;
        if (!currentActions.some(a => a.id === id))
            return false;
        run(e, id);
        return true;
    }

    function cycleAction(step) {
        const n = currentActions.length;
        if (n <= 1)
            return;
        actionIndex = (actionIndex + step + n) % n;
    }

    function rememberCalc(r) {
        if (!cfg.calcHistory || !r || !r.expression)
            return;
        const list = [{ "expression": r.expression, "display": r.display, "copy": r.copy }];
        for (const h of calcHistory) {
            if (h.expression !== r.expression && list.length < 12)
                list.push(h);
        }
        calcHistory = list;
        historyChanged();
    }

    // ── Words for the pill and the footer ──
    readonly property string status: {
        if (mode && mode.kind !== "dms")
            return mode.name;
        if (bridge.searching && count === 0)
            return t("Searching…");
        if (home)
            return count === 1 ? t("1 app") : t("%1 apps").arg(count);
        return count === 1 ? t("1 result") : t("%1 results").arg(count);
    }

    readonly property var hints: {
        const e = current;
        const h = [];
        const acts = currentActions;
        if (acts.length > 0)
            h.push([acts[0].keys.length ? acts[0].keys : ["↵"], shortLabel(acts[0])]);
        for (let i = 1; i < acts.length && h.length < 3; i++) {
            if (acts[i].keys.length > 0)
                h.push([acts[i].keys, shortLabel(acts[i])]);
        }
        if (acts.length > 1)
            h.push([["Tab"], t("More")]);
        if (isGrid())
            h.push([["←", "→", "↑", "↓"], t("Move")]);
        else if (mode)
            h.push([["⌫"], t("Leave %1").arg(mode.name)]);
        else
            h.push([["↑", "↓"], t("Move")]);
        if (chips.length > 1 && h.length < 6)
            h.push([["Ctrl", "1–9"], t("Jump")]);
        return h;
    }

    function shortLabel(a) {
        const l = a.label || "";
        return l.length > 22 ? l.slice(0, 21) + "…" : l;
    }
}
