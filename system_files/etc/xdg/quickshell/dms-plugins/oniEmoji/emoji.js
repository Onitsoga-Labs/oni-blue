.pragma library

// Oni Blue emoji: parsing and search. No Qt objects here, so it stays plain JS.
//
// Data (all from Fedora packages, read at first use):
//   emoji-test.txt  (unicode-emoji)          names, groups, order, skin tone variants
//   annotations/*.xml (cldr-emoji-annotation) keywords, like "lol" or "+1" (optional)

var MAX_RESULTS = 150;   // with a search
var MAX_BROWSE = 500;    // without one (DMS shows at most 500 per section)
var MAX_RECENT = 24;     // remembered, newest first
var MAX_PERSONAL = 16;   // recent and most used shown first in "All"

var TONE_NAMES = {
    "light skin tone": 1,
    "medium-light skin tone": 2,
    "medium skin tone": 3,
    "medium-dark skin tone": 4,
    "dark skin tone": 5
};

var TONE_LABELS = ["Default", "Light", "Medium light", "Medium", "Medium dark", "Dark"];

var GROUPS = {
    "Smileys & Emotion": "smileys",
    "People & Body": "people",
    "Animals & Nature": "animals",
    "Food & Drink": "food",
    "Travel & Places": "travel",
    "Activities": "activities",
    "Objects": "objects",
    "Symbols": "symbols",
    "Flags": "flags"
};

var CATEGORIES = [
    { id: "", name: "All", icon: "apps" },
    { id: "recent", name: "Recent", icon: "history" },
    { id: "smileys", name: "Smileys", icon: "mood" },
    { id: "people", name: "People", icon: "waving_hand" },
    { id: "animals", name: "Animals and nature", icon: "pets" },
    { id: "food", name: "Food and drink", icon: "restaurant" },
    { id: "travel", name: "Travel and places", icon: "flight" },
    { id: "activities", name: "Activities", icon: "sports_soccer" },
    { id: "objects", name: "Objects", icon: "lightbulb" },
    { id: "symbols", name: "Symbols", icon: "emoji_symbols" },
    { id: "flags", name: "Flags", icon: "flag" }
];

var GROUP_LABEL = {
    smileys: "Smileys",
    people: "People",
    animals: "Animals and nature",
    food: "Food and drink",
    travel: "Travel and places",
    activities: "Activities",
    objects: "Objects",
    symbols: "Symbols",
    flags: "Flags"
};

// Short words people type that Unicode's names and CLDR's keywords miss or rank low.
// Our own list. Keys are the emoji; values are what to match (spaces, no underscores).
var ALIASES = {
    "😂": ["lol", "joy", "haha"],
    "🤣": ["rofl", "lmao"],
    "😄": ["smile"],
    "😁": ["grin"],
    "😅": ["sweat smile", "phew"],
    "😉": ["wink"],
    "😊": ["blush"],
    "🙂": ["slight smile"],
    "🙃": ["upside down"],
    "😍": ["heart eyes"],
    "🥰": ["in love"],
    "😘": ["kiss"],
    "😎": ["cool", "sunglasses"],
    "🤓": ["nerd"],
    "🤔": ["thinking", "hmm"],
    "🤫": ["shh"],
    "😴": ["sleep", "zzz"],
    "😢": ["cry", "sad"],
    "😭": ["sob"],
    "😠": ["angry"],
    "😡": ["rage"],
    "🤯": ["mind blown"],
    "🥳": ["party"],
    "🫠": ["melt"],
    "💀": ["dead", "skull"],
    "💩": ["poop"],
    "❤️": ["heart", "love", "<3"],
    "💔": ["broken heart", "</3"],
    "👍": ["+1", "thumbsup", "yes"],
    "👎": ["-1", "thumbsdown", "no"],
    "👌": ["ok"],
    "👋": ["wave", "hi", "bye"],
    "👏": ["clap"],
    "🙏": ["pray", "thanks", "please"],
    "💪": ["muscle", "strong"],
    "🤷": ["shrug"],
    "🤦": ["facepalm"],
    "👀": ["eyes", "look"],
    "🎉": ["tada", "congrats"],
    "🔥": ["fire", "lit"],
    "💯": ["100"],
    "✨": ["sparkles"],
    "⭐": ["star"],
    "✅": ["check", "done"],
    "❌": ["x", "cross"],
    "⚠️": ["warning"],
    "🚀": ["rocket", "ship it"],
    "🐛": ["bug"],
    "☕": ["coffee"],
    "🍺": ["beer"],
    "🎂": ["birthday", "cake"],
    "🎁": ["gift"],
    "💡": ["idea"],
    "💰": ["money"],
    "🔒": ["lock"],
    "🔑": ["key"],
    "💻": ["laptop", "computer"],
    "📌": ["pin"],
    "🔗": ["link"],
    "🎵": ["music"],
    "☀️": ["sun"],
    "❄️": ["snow"],
    "🌧️": ["rain"],
    "🇺🇸": ["usa", "america"],
    "🇬🇧": ["uk", "britain"],
    "🇪🇺": ["europe"]
};

var FE0F = /️/g;

function keyOf(s) {
    return s.replace(FE0F, "");
}

// The id of a skin tone version: the emoji without its tone and without FE0F
function baseKey(s) {
    return keyOf(String(s)).replace(/\uD83C[\uDFFB-\uDFFF]/g, "");
}

function capitalize(s) {
    return s.charAt(0).toUpperCase() + s.slice(1);
}

function words(s) {
    return s.split(/[^0-9a-zÀ-￿+<\/#*-]+/).filter(function (w) {
        return w.length > 0;
    });
}

// Lines look like: 1F44B 1F3FD ; fully-qualified # 👋🏽 E1.0 waving hand: medium skin tone
function parseTest(text) {
    var rows = [];
    var group = "";
    var lines = text.split("\n");
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        if (line.charCodeAt(0) === 35) { // '#'
            if (line.indexOf("# group: ") === 0)
                group = GROUPS[line.slice(9).trim()] || "";
            continue;
        }
        if (!group || line.indexOf("; fully-qualified") < 0)
            continue;
        var hash = line.indexOf("# ");
        if (hash < 0)
            continue;
        var m = line.slice(hash + 2).match(/^(\S+) E\d+\.\d+ (.+)$/);
        if (m)
            rows.push({ c: m[1], n: m[2], g: group });
    }

    var list = [];
    var byName = {};
    var byKey = {};
    var pending = [];
    for (var r = 0; r < rows.length; r++) {
        var row = rows[r];
        var colon = row.n.indexOf(": ");
        if (colon > 0) {
            var parts = row.n.slice(colon + 2).split(", ");
            var tones = [];
            var rest = [];
            for (var p = 0; p < parts.length; p++) {
                if (TONE_NAMES[parts[p]])
                    tones.push(TONE_NAMES[parts[p]]);
                else
                    rest.push(parts[p]);
            }
            if (tones.length > 0) {
                var same = tones.every(function (t) { return t === tones[0]; });
                if (same) // a skin tone version of another emoji: fold it in below
                    pending.push({ base: row.n.slice(0, colon) + (rest.length ? ": " + rest.join(", ") : ""), tone: tones[0], c: row.c, row: row });
                continue; // mixed tones (two people, two tones) are left out
            }
        }
        var e = makeEntry(row, list.length);
        list.push(e);
        byName[row.n] = e;
        byKey[e.k] = e;
    }
    for (var q = 0; q < pending.length; q++) {
        var pv = pending[q];
        var base = byName[pv.base];
        if (base) {
            if (!base.t)
                base.t = ["", "", "", "", "", ""];
            base.t[pv.tone] = pv.c;
        } else if (!byKey[keyOf(pv.c)]) {
            var lone = makeEntry(pv.row, list.length);
            list.push(lone);
            byKey[lone.k] = lone;
        }
    }

    for (var f = 0; f < list.length; f++) {
        if (list[f].g === "flags")
            addKeywords(list[f], regionCode(list[f].c));
    }
    for (var a in ALIASES) {
        var target = byKey[keyOf(a)];
        if (target) {
            target.al = ALIASES[a];
            addKeywords(target, ALIASES[a]);
        }
    }
    return { list: list, byKey: byKey };
}

function makeEntry(row, index) {
    var nl = row.n.toLowerCase();
    var colon = nl.indexOf(": ");
    return {
        sub: colon > 0 ? nl.slice(colon + 2) : "", // "japan" in "flag: japan"
        c: row.c,               // the emoji
        k: keyOf(row.c),        // id: the emoji without FE0F
        n: capitalize(row.n),   // shown name
        nl: nl,
        w: words(nl),           // name words
        g: row.g,               // category id
        i: index,               // Unicode's order
        t: null,                // skin tones 1..5, when it has them
        kw: [],                 // keywords, whole
        kt: [],                 // keyword words not already in the name
        al: null,               // our aliases
        hay: nl                 // name and keywords, for "contains"
    };
}

function addKeywords(e, list) {
    for (var i = 0; i < list.length; i++) {
        var kw = list[i].toLowerCase().trim();
        if (!kw || kw === e.nl || e.kw.indexOf(kw) >= 0)
            continue;
        e.kw.push(kw);
        e.hay += " | " + kw;
        var ws = words(kw);
        for (var j = 0; j < ws.length; j++) {
            if (e.w.indexOf(ws[j]) < 0 && e.kt.indexOf(ws[j]) < 0)
                e.kt.push(ws[j]);
        }
    }
}

// 🇯🇵 is two letters in disguise: "jp". Lets people search flags by country code.
function regionCode(c) {
    var code = "";
    for (var i = 0; i < c.length; i++) {
        var cp = c.codePointAt(i);
        if (cp > 0xffff)
            i++;
        if (cp >= 0x1F1E6 && cp <= 0x1F1FF)
            code += String.fromCharCode(97 + cp - 0x1F1E6);
    }
    return code.length === 2 ? [code] : [];
}

function decode(s) {
    if (s.indexOf("&") < 0)
        return s;
    return s.replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&#39;/g, "'").replace(/&amp;/g, "&");
}

// <annotation cp="👋">bye | hello | wave</annotation>  (the type="tts" lines are names; skipped)
// withNames: the file is in the person's language, so its short names ("tts") are shown
function addAnnotations(db, xml, withNames) {
    if (!xml)
        return 0;
    var re = /<annotation cp="([^"]+)"( type="tts")?>([^<]+)<\/annotation>/g;
    var m;
    var count = 0;
    while ((m = re.exec(xml)) !== null) {
        var e = db.byKey[keyOf(decode(m[1]))];
        if (!e)
            continue;
        if (m[2]) {
            if (withNames) {
                var name = decode(m[3]).trim();
                e.n = capitalize(name);
                addKeywords(e, [name]);
            }
            continue;
        }
        addKeywords(e, decode(m[3]).split("|"));
        count++;
    }
    return count;
}

function wordScore(e, w) {
    var best = 0;
    for (var i = 0; i < e.w.length; i++) {
        var nw = e.w[i];
        if (nw === w)
            return 100;
        if (best < 70 && nw.indexOf(w) === 0)
            best = 70;
    }
    for (var j = 0; j < e.kt.length; j++) {
        var kt = e.kt[j];
        if (kt === w) {
            if (best < 80)
                best = 80;
        } else if (best < 45 && kt.indexOf(w) === 0) {
            best = 45;
        }
    }
    if (best === 0 && w.length >= 2 && e.nl.indexOf(w) >= 0)
        best = 30;
    if (best === 0 && w.length >= 3 && e.hay.indexOf(w) >= 0)
        best = 15;
    return best;
}

function score(e, q, qw) {
    var total = 0;
    for (var i = 0; i < qw.length; i++) {
        var s = wordScore(e, qw[i]);
        if (s === 0)
            return 0;
        total += s;
    }
    if (e.nl === q || e.sub === q) {
        total += 500;
    } else if (e.nl.indexOf(q) === 0) {
        var next = e.nl.charAt(q.length);
        total += (next === " " || next === ":") ? 250 : 120; // "fire engine" beats "firecracker"
    } else if (qw.length > 1 && e.nl.indexOf(q) >= 0) {
        total += 120;
    }
    if (e.al && e.al.indexOf(q) >= 0)
        total += 600;
    else if (e.kw.indexOf(q) >= 0)
        total += 150;
    if (e.nl.length < 30) // shorter names first: "fire" before "fire engine"
        total += 30 - e.nl.length;
    return total;
}

function usageBoost(k, usage) {
    var b = 0;
    var uses = usage.uses[k] || 0;
    if (uses > 0)
        b += Math.min(uses, 20) * 8;
    var r = usage.recent.indexOf(k);
    if (r >= 0)
        b += (MAX_RECENT - r) * 3;
    return b;
}

// Recent first (newest first), then most used.
function personal(db, usage, limit) {
    var out = [];
    var seen = {};
    var recentPart = Math.min(usage.recent.length, Math.ceil(limit / 2));
    for (var i = 0; i < usage.recent.length && out.length < recentPart; i++) {
        var e = db.byKey[usage.recent[i]];
        if (e && !seen[e.k]) {
            out.push(e);
            seen[e.k] = true;
        }
    }
    var used = Object.keys(usage.uses).sort(function (a, b) {
        return usage.uses[b] - usage.uses[a];
    });
    for (var j = 0; j < used.length && out.length < limit; j++) {
        var u = db.byKey[used[j]];
        if (u && !seen[u.k]) {
            out.push(u);
            seen[u.k] = true;
        }
    }
    for (var r = recentPart; r < usage.recent.length && out.length < limit; r++) {
        var x = db.byKey[usage.recent[r]];
        if (x && !seen[x.k]) {
            out.push(x);
            seen[x.k] = true;
        }
    }
    return out;
}

// Returns [{ e, mine }] in display order.
// opts: { category, usage: { recent: [], uses: {} }, personalFirst }
function search(db, query, opts) {
    var cat = opts.category || "";
    var usage = opts.usage;
    var q = (query || "").toLowerCase().replace(/_/g, " ").replace(/\s+/g, " ").trim();
    var out = [];

    if (cat === "recent") {
        var mine = personal(db, usage, MAX_RECENT * 2);
        for (var m = 0; m < mine.length; m++) {
            if (!q || score(mine[m], q, words(q)) > 0 || mine[m].k === keyOf(q))
                out.push({ e: mine[m], mine: true });
        }
        return out;
    }

    if (!q) {
        var seen = {};
        if (opts.personalFirst && !cat) {
            var p = personal(db, usage, MAX_PERSONAL);
            for (var i = 0; i < p.length; i++) {
                out.push({ e: p[i], mine: true });
                seen[p[i].k] = true;
            }
        }
        for (var j = 0; j < db.list.length && out.length < MAX_BROWSE; j++) {
            var e = db.list[j];
            if ((!cat || e.g === cat) && !seen[e.k])
                out.push({ e: e, mine: false });
        }
        return out;
    }

    // Pasted an emoji? Show its name.
    var direct = db.byKey[keyOf(q)];
    var qw = words(q);
    var hits = [];
    if (direct && (!cat || direct.g === cat))
        hits.push({ e: direct, s: 1e6 });
    if (qw.length > 0) {
        for (var n = 0; n < db.list.length; n++) {
            var x = db.list[n];
            if ((cat && x.g !== cat) || x === direct)
                continue;
            var s = score(x, q, qw);
            if (s > 0)
                hits.push({ e: x, s: s + usageBoost(x.k, usage) });
        }
    }
    hits.sort(function (a, b) {
        return b.s !== a.s ? b.s - a.s : a.e.i - b.e.i;
    });
    for (var h = 0; h < hits.length && h < MAX_RESULTS; h++)
        out.push({ e: hits[h].e, mine: false });
    return out;
}

function withTone(e, tone) {
    return tone > 0 && e.t && e.t[tone] ? e.t[tone] : e.c;
}

function remember(usage, k) {
    var recent = [k].concat(usage.recent.filter(function (x) { return x !== k; })).slice(0, MAX_RECENT);
    var uses = {};
    for (var key in usage.uses)
        uses[key] = usage.uses[key];
    uses[k] = (uses[k] || 0) + 1;
    var keys = Object.keys(uses);
    if (keys.length > 300) { // keep the file small: drop the least used
        keys.sort(function (a, b) { return uses[a] - uses[b]; });
        for (var i = 0; i < keys.length - 300; i++) {
            if (keys[i] !== k)
                delete uses[keys[i]];
        }
    }
    return { recent: recent, uses: uses };
}
