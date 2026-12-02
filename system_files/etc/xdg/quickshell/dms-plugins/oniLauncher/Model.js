.pragma library

// Oni Blue launcher: the pure parts of the model. No QML here, so it can be tested
// (scripts/test-launcher.js). LauncherModel.qml holds the state and calls these.

// ── Web search ──────────────────────────────────────────────────────────

// Presets the person picks from (owner, 2026-11-30). "%s" is the query.
const ENGINES = [
    { id: "duckduckgo", name: "DuckDuckGo", url: "https://duckduckgo.com/?q=%s" },
    { id: "startpage", name: "Startpage", url: "https://www.startpage.com/do/search?q=%s" },
    { id: "brave", name: "Brave Search", url: "https://search.brave.com/search?q=%s" },
    { id: "google", name: "Google", url: "https://www.google.com/search?q=%s" },
    { id: "custom", name: "Custom", url: "" }
];

// The presets as [{ id, name }], for the settings page
function engines() {
    return ENGINES.map(e => ({ "id": e.id, "name": e.name }));
}

function engineIds() {
    return ENGINES.map(e => e.id);
}

function engine(id) {
    for (let i = 0; i < ENGINES.length; i++) {
        if (ENGINES[i].id === id)
            return ENGINES[i];
    }
    return ENGINES[0];
}

// A custom URL must be https:// and hold %s. Returns "" when it's fine, else why not.
function customUrlProblem(url) {
    const u = String(url || "").trim();
    if (!u)
        return "Type the search address, with %s where the words go.";
    if (!/^https:\/\/[^\s/?#]+\.[^\s/?#]+/i.test(u))
        return "It has to start with https:// and a site name.";
    if (u.indexOf("%s") < 0)
        return "Put %s where the words go, like https://example.com/search?q=%s";
    if (/\s/.test(u))
        return "No spaces in the address.";
    return "";
}

// { name, url } for the query, or { problem } when the custom URL isn't usable.
function searchUrl(engineId, customUrl, query) {
    const e = engine(engineId);
    let template = e.url;
    let name = e.name;
    if (e.id === "custom") {
        const p = customUrlProblem(customUrl);
        if (p)
            return { name: "Custom", problem: p };
        template = String(customUrl).trim();
        const host = /^https:\/\/([^\/?#]+)/i.exec(template);
        name = host ? host[1].replace(/^www\./, "") : "Custom";
    }
    return {
        name: name,
        url: template.split("%s").join(encodeURIComponent(String(query || "").trim()))
    };
}

// ── Triggers ────────────────────────────────────────────────────────────

// A symbol trigger (":", ">", "=") becomes a mode chip as soon as it's typed.
// A letter trigger ("cb", "pw") only when a space follows, so "cbonsai" stays a search.
function matchTrigger(text, triggers) {
    const t = String(text || "");
    let best = null;
    for (let i = 0; i < triggers.length; i++) {
        const tr = triggers[i];
        if (!tr.trigger || !t.startsWith(tr.trigger))
            continue;
        const symbol = !/^[a-z0-9]/i.test(tr.trigger);
        const rest = t.slice(tr.trigger.length);
        if (!symbol && !/^\s/.test(rest))
            continue;
        if (!best || tr.trigger.length > best.trigger.length)
            best = { trigger: tr.trigger, kind: tr.kind, id: tr.id, rest: rest.replace(/^\s+/, "") };
    }
    return best;
}

// ── Highlights ──────────────────────────────────────────────────────────

// DMS marks matches with <b>…</b>; ours are bold in the accent color too.
function tint(rich, color) {
    if (!rich)
        return "";
    return String(rich).split("<b>").join("<b><font color=\"" + color + "\">").split("</b>").join("</font></b>");
}

// ── Web apps ────────────────────────────────────────────────────────────

function isWebApp(dmsItem) {
    const d = dmsItem && dmsItem.data;
    const ex = d ? String(d.execString || d.exec || "") : "";
    return ex.indexOf("--app-id=") >= 0;
}

// ── Android apps (Waydroid) ─────────────────────────────────────────────

function desktopId(dmsItem) {
    const d = dmsItem && dmsItem.data;
    return String((d && d.id) || "").replace(/\.desktop$/, "");
}

// Waydroid adds one menu entry per Android app: waydroid.<package>.desktop
function isAndroidId(id) {
    return String(id || "").indexOf("waydroid.") === 0;
}

// The top of the Android section, in this order: our Android apps app, Android's
// Settings, Waydroid's full Android screen, then the app stores that are there
const ANDROID_TOP = ["oni-blue-android", "waydroid.com.android.settings", "Waydroid", "waydroid.org.fdroid.fdroid", "waydroid.com.aurora.store", "waydroid.com.android.vending"];

// items: DMS app items. { top, apps (A–Z) }, or null when there's no Android app.
function androidGroups(items) {
    const top = [];
    const apps = [];
    const seen = {};
    let any = false;
    for (let i = 0; i < (items || []).length; i++) {
        const id = desktopId(items[i]);
        if (seen[id])
            continue;
        seen[id] = true;
        if (isAndroidId(id))
            any = true;
        if (ANDROID_TOP.indexOf(id) >= 0)
            top.push(items[i]);
        else if (isAndroidId(id))
            apps.push(items[i]);
    }
    if (!any)
        return null;
    top.sort((a, b) => ANDROID_TOP.indexOf(desktopId(a)) - ANDROID_TOP.indexOf(desktopId(b)));
    apps.sort((a, b) => String(a.name || "").localeCompare(String(b.name || "")));
    return { top: top, apps: apps };
}

// ── Chips ───────────────────────────────────────────────────────────────

// Home chips after All, in the default order: key, Phosphor icon, Material icon (no
// Phosphor font), and DMS's translation context for its category name. Category keys
// are DMS's English names (AppSearchService._categoryMap), so a saved order survives a
// language change.
const CHIPS = [
    ["webapps", "globe", "language", ""],
    ["android", "android-logo", "android", ""],
    ["Development", "code", "code", "launcher app category"],
    ["Education", "graduation-cap", "school", "launcher app category"],
    ["Games", "game-controller", "sports_esports", "launcher app category"],
    ["Graphics", "paint-brush", "photo_library", "launcher app category"],
    ["Internet", "globe-simple", "web", ""],
    ["Media", "music-notes", "music_video", "launcher app category for audio and video apps"],
    ["Office", "briefcase", "content_paste", "launcher app category"],
    ["Science", "flask", "science", "launcher app category"],
    ["Settings", "gear-six", "settings", ""],
    ["System", "desktop-tower", "host", ""],
    ["Utilities", "wrench", "build", ""]
];

function chipKeys() {
    return CHIPS.map(c => c[0]);
}

// { icon, fallback, context } for a chip key
function chipInfo(key) {
    for (let i = 0; i < CHIPS.length; i++) {
        if (CHIPS[i][0] === key)
            return { icon: CHIPS[i][1], fallback: CHIPS[i][2], context: CHIPS[i][3] };
    }
    return { icon: "", fallback: "folder", context: "" };
}

// Phosphor icons for the parts while searching (DMS's section ids and ours)
const SECTION_ICONS = {
    all: "squares-four",
    favorites: "push-pin",
    pinned: "push-pin",
    apps: "squares-four",
    webapps: "globe",
    android: "android-logo",
    settings: "gear-six",
    "oni-settings": "gear-six",
    clipboard: "clipboard-text",
    files: "folder",
    fallback: "terminal-window",
    calc: "calculator",
    web: "magnifying-glass"
};

function sectionIcon(id) {
    return SECTION_ICONS[id] || "";
}

// keys: the chips there are now, in the default order. order and hidden: the person's
// picks from the settings page. "All" always comes first and can't be hidden; a chip
// the saved order doesn't know yet goes at the end.
function orderChips(keys, order, hidden) {
    const have = (keys || []).filter(k => k !== "all");
    const hide = hidden || [];
    const out = [];
    const saved = order || [];
    for (let i = 0; i < saved.length; i++) {
        if (have.indexOf(saved[i]) >= 0 && out.indexOf(saved[i]) < 0)
            out.push(saved[i]);
    }
    for (let i = 0; i < have.length; i++) {
        if (out.indexOf(have[i]) < 0)
            out.push(have[i]);
    }
    const first = (keys || []).indexOf("all") >= 0 ? ["all"] : [];
    return first.concat(out.filter(k => hide.indexOf(k) < 0));
}

// How many chips show whole in one row; the rest go in the More chip.
// widths: each chip's width, in order. more: the More chip's width; moreActive: its
// width when it shows the active chip's name (the active chip is in More).
function fitChips(widths, room, gap, more, moreActive, active) {
    let total = 0;
    for (let i = 0; i < widths.length; i++)
        total += widths[i] + (i > 0 ? gap : 0);
    if (total <= room)
        return widths.length;
    const fit = reserve => {
        let used = reserve;
        let n = 0;
        while (n < widths.length && used + gap + widths[n] <= room) {
            used += gap + widths[n];
            n++;
        }
        return n;
    };
    const n = fit(more);
    return active >= n ? fit(moreActive) : n;
}

// Move a chip one step in the settings list ("all" stays first)
function moveChip(order, key, step) {
    const out = (order || []).slice();
    const i = out.indexOf(key);
    const j = i + step;
    if (i < 0 || j < 0 || j >= out.length || out[i] === "all" || out[j] === "all")
        return out;
    out[i] = out[j];
    out[j] = key;
    return out;
}

// ── Finding the launcher's own settings ─────────────────────────────────

// Every word typed starts a word of the phrase: "launcher sett" finds "Launcher
// settings". 0: no match; 1: a match; 2: one of them starts the phrase's first word too
// ("launch"), so it goes first; "settings" alone stays after DMS's own settings.
function matchPhrase(query, phrase) {
    const q = String(query || "").toLowerCase().split(/\s+/).filter(w => w);
    if (q.join("").length < 3)
        return 0;
    const words = String(phrase || "").toLowerCase().split(/\s+/);
    if (!q.every(w => words.some(p => p.indexOf(w) === 0)))
        return 0;
    return q.some(w => words[0].indexOf(w) === 0) ? 2 : 1;
}

// ── Rows and keyboard moves ─────────────────────────────────────────────

// sections: [{ id, view: "grid"|"list", items: [...] }]
// Rows for the list view: a header row per titled section, then grid rows of
// `columns` items or one row per list item.
function buildRows(sections, columns) {
    const rows = [];
    const cols = Math.max(1, columns | 0);
    for (let s = 0; s < sections.length; s++) {
        const sec = sections[s];
        if (!sec.items || sec.items.length === 0)
            continue;
        if (sec.title)
            rows.push({ type: "header", s: s });
        if (sec.view === "grid") {
            for (let i = 0; i < sec.items.length; i += cols)
                rows.push({ type: "grid", s: s, start: i, count: Math.min(cols, sec.items.length - i) });
        } else if (sec.view === "hero") {
            for (let i = 0; i < sec.items.length; i++)
                rows.push({ type: "hero", s: s, start: i, count: 1 });
        } else {
            for (let i = 0; i < sec.items.length; i++)
                rows.push({ type: "item", s: s, start: i, count: 1 });
        }
    }
    return rows;
}

// Flat order of every selectable item: [{ s, i }]
function flatten(sections) {
    const out = [];
    for (let s = 0; s < sections.length; s++) {
        const n = sections[s].items ? sections[s].items.length : 0;
        for (let i = 0; i < n; i++)
            out.push({ s: s, i: i });
    }
    return out;
}

function rowOf(rows, s, i) {
    for (let r = 0; r < rows.length; r++) {
        const row = rows[r];
        if (row.type !== "header" && row.s === s && i >= row.start && i < row.start + row.count)
            return r;
    }
    return -1;
}

// Move the selection. dir: "up" | "down" | "left" | "right" | "next" | "prev" |
// "nextSection" | "prevSection" | "pageDown" | "pageUp" | "first" | "last".
// sel and the result are { s, i }.
function move(sections, rows, sel, dir, pageRows) {
    const flat = flatten(sections);
    if (flat.length === 0)
        return null;
    let idx = -1;
    for (let k = 0; k < flat.length; k++) {
        if (sel && flat[k].s === sel.s && flat[k].i === sel.i) {
            idx = k;
            break;
        }
    }
    if (idx < 0)
        return flat[0];
    const cur = flat[idx];
    const grid = sections[cur.s].view === "grid";
    const clampIdx = k => flat[Math.max(0, Math.min(flat.length - 1, k))];

    switch (dir) {
    case "first":
        return flat[0];
    case "last":
        return flat[flat.length - 1];
    case "next":
        return clampIdx(idx + 1);
    case "prev":
        return clampIdx(idx - 1);
    case "left":
        return grid ? clampIdx(idx - 1) : cur;
    case "right":
        return grid ? clampIdx(idx + 1) : cur;
    case "nextSection":
    case "prevSection":
        {
            const step = dir === "nextSection" ? 1 : -1;
            for (let s = cur.s + step; s >= 0 && s < sections.length; s += step) {
                if (sections[s].items && sections[s].items.length > 0)
                    return { s: s, i: 0 };
            }
            return dir === "prevSection" ? { s: cur.s, i: 0 } : cur;
        }
    case "up":
    case "down":
    case "pageUp":
    case "pageDown":
        {
            const r = rowOf(rows, cur.s, cur.i);
            if (r < 0)
                return cur;
            const col = cur.i - rows[r].start;
            const steps = dir === "pageUp" || dir === "pageDown" ? Math.max(1, pageRows || 5) : 1;
            const delta = dir === "up" || dir === "pageUp" ? -1 : 1;
            let target = r;
            let moved = 0;
            while (moved < steps) {
                let t = target + delta;
                while (t >= 0 && t < rows.length && rows[t].type === "header")
                    t += delta;
                if (t < 0 || t >= rows.length)
                    break;
                target = t;
                moved++;
            }
            if (target === r)
                return cur;
            const row = rows[target];
            return { s: row.s, i: row.start + Math.min(col, row.count - 1) };
        }
    }
    return cur;
}

// ── Counts for the status text ──────────────────────────────────────────

function countItems(sections) {
    let n = 0;
    for (let s = 0; s < sections.length; s++)
        n += sections[s].items ? sections[s].items.length : 0;
    return n;
}

// ── Power: ask once ─────────────────────────────────────────────────────

// Log out, restart and shut down ask for a second Enter (owner, decision 7A).
// Lock, suspend and hibernate run at once.
const CONFIRM_POWER = ["logout", "reboot", "softreboot", "poweroff", "firmwaresetup"];

function powerAction(dmsItem) {
    const a = dmsItem && dmsItem.data ? String(dmsItem.data.action || "") : "";
    return a.indexOf("power:") === 0 ? a.slice(6) : "";
}

function needsConfirm(dmsItem) {
    return CONFIRM_POWER.indexOf(powerAction(dmsItem)) >= 0;
}

// ── Run a command ───────────────────────────────────────────────────────

function remember(list, value, max) {
    const v = String(value || "").trim();
    const out = [v];
    const src = list || [];
    for (let i = 0; i < src.length && out.length < max; i++) {
        if (src[i] !== v)
            out.push(src[i]);
    }
    return v ? out : src.slice(0, max);
}
