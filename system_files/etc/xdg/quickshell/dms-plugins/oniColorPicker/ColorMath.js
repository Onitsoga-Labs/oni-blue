.pragma library

// ColorMath.js: color math for the Oni Blue color picker.
// Plain functions, no QML. A color is {r, g, b} with 0-255 integer channels.
// Written for Oni Blue; the idea comes from colorPickerDms by bernardopg (MIT).

// ── Formats the picker can copy ──
var FORMATS = [
    { id: "hex",   label: "HEX" },
    { id: "rgb",   label: "RGB" },
    { id: "hsl",   label: "HSL" },
    { id: "oklch", label: "OKLCH" },
    { id: "hsv",   label: "HSV" },
    { id: "cmyk",  label: "CMYK" },
    { id: "hypr",  label: "Hyprland" }
];

function formatLabel(id) {
    for (var i = 0; i < FORMATS.length; i++) {
        if (FORMATS[i].id === id)
            return FORMATS[i].label;
    }
    return "HEX";
}

function validFormat(id) {
    for (var i = 0; i < FORMATS.length; i++) {
        if (FORMATS[i].id === id)
            return id;
    }
    return "hex";
}

// ── Small helpers ──
function clamp(v, lo, hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

function fixed(v, digits) {
    // 3 decimals at most, no trailing zeros: 0.150 -> 0.15, 259.0 -> 259
    var s = Number(v).toFixed(digits);
    if (s.indexOf(".") >= 0)
        s = s.replace(/0+$/, "").replace(/\.$/, "");
    return s === "-0" ? "0" : s;
}

function hex2(v) {
    var s = clamp(Math.round(v), 0, 255).toString(16);
    return s.length < 2 ? "0" + s : s;
}

// ── Parsing ──

// "#4f8df5", "4F8DF5", "#48f" -> {r,g,b}; anything else -> null
function fromHex(text) {
    if (text === undefined || text === null)
        return null;
    var raw = String(text).trim().replace(/^#/, "").replace(/^0x/i, "");
    if (/^[0-9a-f]{3}$/i.test(raw))
        raw = raw[0] + raw[0] + raw[1] + raw[1] + raw[2] + raw[2];
    if (/^[0-9a-f]{8}$/i.test(raw))
        raw = raw.substring(0, 6);   // drop alpha
    if (!/^[0-9a-f]{6}$/i.test(raw))
        return null;
    return {
        r: parseInt(raw.substring(0, 2), 16),
        g: parseInt(raw.substring(2, 4), 16),
        b: parseInt(raw.substring(4, 6), 16)
    };
}

function num(s) {
    return parseFloat(String(s).replace("%", ""));
}

// Text the user typed or pasted: hex, rgb(), hsl(), hsv(), oklch(), Hyprland
// rgb(rrggbb) / rgba(rrggbbaa), or a CSS color name. -> {r,g,b} or null
function parse(text) {
    if (text === undefined || text === null)
        return null;
    var s = String(text).trim().toLowerCase();
    if (s === "")
        return null;

    var direct = fromHex(s);
    if (direct)
        return direct;

    var m = s.match(/^rgba?\(\s*([0-9a-f]{6})([0-9a-f]{2})?\s*\)$/);   // Hyprland
    if (m)
        return fromHex(m[1]);

    var parts = function (inner) {
        return inner.split(/[\s,\/]+/).filter(function (p) { return p !== ""; });
    };

    m = s.match(/^rgba?\((.*)\)$/);
    if (m) {
        var p = parts(m[1]);
        if (p.length < 3)
            return null;
        var ch = function (x) { return x.indexOf("%") >= 0 ? num(x) * 2.55 : num(x); };
        var r = ch(p[0]), g = ch(p[1]), b = ch(p[2]);
        if (isNaN(r) || isNaN(g) || isNaN(b))
            return null;
        return { r: clamp(Math.round(r), 0, 255), g: clamp(Math.round(g), 0, 255), b: clamp(Math.round(b), 0, 255) };
    }

    m = s.match(/^hsla?\((.*)\)$/);
    if (m) {
        var q = parts(m[1]);
        if (q.length < 3 || isNaN(num(q[0])) || isNaN(num(q[1])) || isNaN(num(q[2])))
            return null;
        return fromHsl(num(q[0]), num(q[1]), num(q[2]));
    }

    m = s.match(/^hs[vb]a?\((.*)\)$/);
    if (m) {
        var v = parts(m[1]);
        if (v.length < 3 || isNaN(num(v[0])) || isNaN(num(v[1])) || isNaN(num(v[2])))
            return null;
        return fromHsv(num(v[0]), num(v[1]), num(v[2]));
    }

    m = s.match(/^oklch\((.*)\)$/);
    if (m) {
        var o = parts(m[1]);
        if (o.length < 3)
            return null;
        var L = o[0].indexOf("%") >= 0 ? num(o[0]) / 100 : num(o[0]);
        var C = o[1].indexOf("%") >= 0 ? num(o[1]) / 100 * 0.4 : num(o[1]);
        var H = o[2] === "none" ? 0 : num(o[2]);
        if (isNaN(L) || isNaN(C) || isNaN(H))
            return null;
        return fromOklch(L, C, H);
    }

    var named = s.replace(/[\s_-]+/g, "");
    for (var i = 0; i < NAMES.length; i++) {
        var pair = NAMES[i].split("|");
        if (pair[0].toLowerCase().replace(/\s+/g, "") === named)
            return fromHex(pair[1]);
    }
    if (named === "aqua")
        return fromHex("00ffff");
    if (named === "fuchsia")
        return fromHex("ff00ff");
    if (named.indexOf("grey") >= 0)
        return parse(named.replace("grey", "gray"));
    return null;
}

// ── Conversions ──

function toHex(c, lowercase) {
    var s = "#" + hex2(c.r) + hex2(c.g) + hex2(c.b);
    return lowercase ? s : s.toUpperCase();
}

function hueOf(rf, gf, bf, max, d) {
    if (d === 0)
        return 0;
    var h;
    if (max === rf)
        h = ((gf - bf) / d) % 6;
    else if (max === gf)
        h = (bf - rf) / d + 2;
    else
        h = (rf - gf) / d + 4;
    h *= 60;
    return h < 0 ? h + 360 : h;
}

function toHsl(c) {
    var rf = c.r / 255, gf = c.g / 255, bf = c.b / 255;
    var max = Math.max(rf, gf, bf), min = Math.min(rf, gf, bf), d = max - min;
    var l = (max + min) / 2;
    var s = d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1));
    return { h: hueOf(rf, gf, bf, max, d), s: s * 100, l: l * 100 };
}

function toHsv(c) {
    var rf = c.r / 255, gf = c.g / 255, bf = c.b / 255;
    var max = Math.max(rf, gf, bf), min = Math.min(rf, gf, bf), d = max - min;
    return { h: hueOf(rf, gf, bf, max, d), s: max === 0 ? 0 : d / max * 100, v: max * 100 };
}

function fromHsl(h, s, l) {
    h = ((h % 360) + 360) % 360;
    s = clamp(s, 0, 100) / 100;
    l = clamp(l, 0, 100) / 100;
    var k = function (n) { return (n + h / 30) % 12; };
    var a = s * Math.min(l, 1 - l);
    var f = function (n) { return l - a * Math.max(-1, Math.min(k(n) - 3, 9 - k(n), 1)); };
    return { r: Math.round(f(0) * 255), g: Math.round(f(8) * 255), b: Math.round(f(4) * 255) };
}

function fromHsv(h, s, v) {
    h = ((h % 360) + 360) % 360;
    s = clamp(s, 0, 100) / 100;
    v = clamp(v, 0, 100) / 100;
    var f = function (n) {
        var k = (n + h / 60) % 6;
        return v - v * s * Math.max(0, Math.min(k, 4 - k, 1));
    };
    return { r: Math.round(f(5) * 255), g: Math.round(f(3) * 255), b: Math.round(f(1) * 255) };
}

function toCmyk(c) {
    var rf = c.r / 255, gf = c.g / 255, bf = c.b / 255;
    var k = 1 - Math.max(rf, gf, bf);
    if (k >= 1)
        return { c: 0, m: 0, y: 0, k: 100 };
    return {
        c: (1 - rf - k) / (1 - k) * 100,
        m: (1 - gf - k) / (1 - k) * 100,
        y: (1 - bf - k) / (1 - k) * 100,
        k: k * 100
    };
}

// sRGB <-> OKLab (Björn Ottosson's matrices, public domain)
function toLinear(v) {
    v = v / 255;
    return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
}

function fromLinear(v) {
    var s = v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
    return s * 255;
}

function toOklab(c) {
    var r = toLinear(c.r), g = toLinear(c.g), b = toLinear(c.b);
    var l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    var m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    var s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return {
        L: 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        a: 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        b: 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    };
}

function oklabToLinear(L, a, b) {
    var l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3);
    var m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3);
    var s = Math.pow(L - 0.0894841775 * a - 1.2914855480 * b, 3);
    return [
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    ];
}

function toOklch(c) {
    var lab = toOklab(c);
    var C = Math.sqrt(lab.a * lab.a + lab.b * lab.b);
    var H = Math.atan2(lab.b, lab.a) * 180 / Math.PI;
    if (H < 0)
        H += 360;
    return { L: lab.L, C: C, H: C < 0.0004 ? 0 : H };
}

// OKLCH -> sRGB. Out-of-gamut colors keep their lightness and hue and lose
// chroma until they (nearly) fit; the rest is clipped.
function fromOklch(L, C, H) {
    L = clamp(L, 0, 1);
    var hr = H * Math.PI / 180;
    var lin;
    for (var i = 0; i < 40; i++) {
        lin = oklabToLinear(L, C * Math.cos(hr), C * Math.sin(hr));
        // A hair outside (rounded text) is clipped; further out loses chroma
        if (lin[0] >= -0.02 && lin[0] <= 1.02 && lin[1] >= -0.02 && lin[1] <= 1.02 && lin[2] >= -0.02 && lin[2] <= 1.02)
            break;
        C *= 0.92;
    }
    return {
        r: clamp(Math.round(fromLinear(clamp(lin[0], 0, 1))), 0, 255),
        g: clamp(Math.round(fromLinear(clamp(lin[1], 0, 1))), 0, 255),
        b: clamp(Math.round(fromLinear(clamp(lin[2], 0, 1))), 0, 255)
    };
}

// ── Text in each format ──
function format(c, fmt, lowercaseHex) {
    if (!c)
        return "";
    switch (fmt) {
    case "rgb":
        return "rgb(" + c.r + ", " + c.g + ", " + c.b + ")";
    case "hsl": {
        var hsl = toHsl(c);
        return "hsl(" + Math.round(hsl.h) % 360 + ", " + Math.round(hsl.s) + "%, " + Math.round(hsl.l) + "%)";
    }
    case "hsv": {
        var hsv = toHsv(c);
        return "hsv(" + Math.round(hsv.h) % 360 + ", " + Math.round(hsv.s) + "%, " + Math.round(hsv.v) + "%)";
    }
    case "cmyk": {
        var k = toCmyk(c);
        return "cmyk(" + Math.round(k.c) + "%, " + Math.round(k.m) + "%, " + Math.round(k.y) + "%, " + Math.round(k.k) + "%)";
    }
    case "oklch": {
        var o = toOklch(c);
        return "oklch(" + fixed(o.L * 100, 1) + "% " + fixed(o.C, 3) + " " + fixed(o.H, 1) + ")";
    }
    case "hypr":
        // Hyprland's own color syntax, always lowercase
        return "rgb(" + hex2(c.r) + hex2(c.g) + hex2(c.b) + ")";
    default:
        return toHex(c, lowercaseHex);
    }
}

// ── Contrast (WCAG 2.x) ──
function luminance(c) {
    return 0.2126 * toLinear(c.r) + 0.7152 * toLinear(c.g) + 0.0722 * toLinear(c.b);
}

function contrast(a, b) {
    var la = luminance(a), lb = luminance(b);
    return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
}

// The text color that reads best on top of c
function inkOn(c) {
    return contrast(c, { r: 255, g: 255, b: 255 }) >= contrast(c, { r: 0, g: 0, b: 0 }) ? "#FFFFFF" : "#000000";
}

// ── Shades: darker to lighter, the color itself in the middle ──
// Steps are even in OKLCH lightness, so they look even to the eye.
var SHADE_LO = 0.18, SHADE_HI = 0.96;

// Where the color itself sits among count shades: the middle, or the end of the side it
// has no room on (black, white, a color past the darkest or lightest step), so no two
// swatches are the same
function shadeAt(c, count) {
    var L = toOklch(c).L;
    return L <= SHADE_LO ? 0 : L >= SHADE_HI ? count - 1 : Math.floor(count / 2);
}

function shades(c, count) {
    count = count || 7;
    var o = toOklch(c);
    var lo = SHADE_LO, hi = SHADE_HI;
    var mid = shadeAt(c, count);
    var out = [];
    for (var i = 0; i < count; i++) {
        if (i === mid) {
            out.push(toHex(c, false));
            continue;
        }
        var L = i < mid ? o.L - (o.L - lo) * (mid - i) / mid : o.L + (hi - o.L) * (i - mid) / (count - 1 - mid);
        out.push(toHex(fromOklch(L, o.C, o.H), false));
    }
    return out;
}

// ── Nearest CSS color name ──
var NAMES = [
    "Alice blue|f0f8ff", "Antique white|faebd7", "Aquamarine|7fffd4", "Azure|f0ffff",
    "Beige|f5f5dc", "Bisque|ffe4c4", "Black|000000", "Blanched almond|ffebcd", "Blue|0000ff",
    "Blue violet|8a2be2", "Brown|a52a2a", "Burlywood|deb887", "Cadet blue|5f9ea0",
    "Chartreuse|7fff00", "Chocolate|d2691e", "Coral|ff7f50", "Cornflower blue|6495ed",
    "Cornsilk|fff8dc", "Crimson|dc143c", "Cyan|00ffff", "Dark blue|00008b", "Dark cyan|008b8b",
    "Dark goldenrod|b8860b", "Dark gray|a9a9a9", "Dark green|006400", "Dark khaki|bdb76b",
    "Dark magenta|8b008b", "Dark olive green|556b2f", "Dark orange|ff8c00", "Dark orchid|9932cc",
    "Dark red|8b0000", "Dark salmon|e9967a", "Dark sea green|8fbc8f", "Dark slate blue|483d8b",
    "Dark slate gray|2f4f4f", "Dark turquoise|00ced1", "Dark violet|9400d3", "Deep pink|ff1493",
    "Deep sky blue|00bfff", "Dim gray|696969", "Dodger blue|1e90ff", "Firebrick|b22222",
    "Floral white|fffaf0", "Forest green|228b22", "Gainsboro|dcdcdc", "Ghost white|f8f8ff",
    "Gold|ffd700", "Goldenrod|daa520", "Gray|808080", "Green|008000", "Green yellow|adff2f",
    "Honeydew|f0fff0", "Hot pink|ff69b4", "Indian red|cd5c5c", "Indigo|4b0082", "Ivory|fffff0",
    "Khaki|f0e68c", "Lavender|e6e6fa", "Lavender blush|fff0f5", "Lawn green|7cfc00",
    "Lemon chiffon|fffacd", "Light blue|add8e6", "Light coral|f08080", "Light cyan|e0ffff",
    "Light goldenrod yellow|fafad2", "Light gray|d3d3d3", "Light green|90ee90", "Light pink|ffb6c1",
    "Light salmon|ffa07a", "Light sea green|20b2aa", "Light sky blue|87cefa",
    "Light slate gray|778899", "Light steel blue|b0c4de", "Light yellow|ffffe0", "Lime|00ff00",
    "Lime green|32cd32", "Linen|faf0e6", "Magenta|ff00ff", "Maroon|800000",
    "Medium aquamarine|66cdaa", "Medium blue|0000cd", "Medium orchid|ba55d3",
    "Medium purple|9370db", "Medium sea green|3cb371", "Medium slate blue|7b68ee",
    "Medium spring green|00fa9a", "Medium turquoise|48d1cc", "Medium violet red|c71585",
    "Midnight blue|191970", "Mint cream|f5fffa", "Misty rose|ffe4e1", "Moccasin|ffe4b5",
    "Navajo white|ffdead", "Navy|000080", "Old lace|fdf5e6", "Olive|808000", "Olive drab|6b8e23",
    "Orange|ffa500", "Orange red|ff4500", "Orchid|da70d6", "Pale goldenrod|eee8aa",
    "Pale green|98fb98", "Pale turquoise|afeeee", "Pale violet red|db7093", "Papaya whip|ffefd5",
    "Peach puff|ffdab9", "Peru|cd853f", "Pink|ffc0cb", "Plum|dda0dd", "Powder blue|b0e0e6",
    "Purple|800080", "Rebecca purple|663399", "Red|ff0000", "Rosy brown|bc8f8f",
    "Royal blue|4169e1", "Saddle brown|8b4513", "Salmon|fa8072", "Sandy brown|f4a460",
    "Sea green|2e8b57", "Seashell|fff5ee", "Sienna|a0522d", "Silver|c0c0c0", "Sky blue|87ceeb",
    "Slate blue|6a5acd", "Slate gray|708090", "Snow|fffafa", "Spring green|00ff7f",
    "Steel blue|4682b4", "Tan|d2b48c", "Teal|008080", "Thistle|d8bfd8", "Tomato|ff6347",
    "Turquoise|40e0d0", "Violet|ee82ee", "Wheat|f5deb3", "White|ffffff", "White smoke|f5f5f5",
    "Yellow|ffff00", "Yellow green|9acd32"
];

var _labs = null;

// "Cornflower blue" when it's a match, "Near cornflower blue" when it's close.
// near: "Near %1" in the person's language (the CSS names stay English).
function nameOf(c, near) {
    if (!c)
        return "";
    if (_labs === null) {
        _labs = [];
        for (var i = 0; i < NAMES.length; i++) {
            var pair = NAMES[i].split("|");
            _labs.push({ name: pair[0], lab: toOklab(fromHex(pair[1])) });
        }
    }
    var lab = toOklab(c);
    // A color with almost no hue only gets a neutral name (black, a gray, white)
    var neutral = Math.sqrt(lab.a * lab.a + lab.b * lab.b) < 0.02;
    var best = null, bestD = 1e9;
    for (var j = 0; j < _labs.length; j++) {
        var o = _labs[j].lab;
        if (neutral && Math.sqrt(o.a * o.a + o.b * o.b) >= 0.02)
            continue;
        // Hue and colorfulness count double, so a dark gray reads as black or gray,
        // not as the nearest dark blue
        var d = Math.sqrt(Math.pow(lab.L - o.L, 2) + 4 * (Math.pow(lab.a - o.a, 2) + Math.pow(lab.b - o.b, 2)));
        if (d < bestD) {
            bestD = d;
            best = _labs[j].name;
        }
    }
    if (bestD < 0.006)
        return best;
    return (near || "Near %1").replace("%1", best.charAt(0).toLowerCase() + best.slice(1));
}
