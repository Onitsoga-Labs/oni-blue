.pragma library

// Oni Blue launcher: the calculator and unit conversion. Offline, our own code.
// No network, no currency (owner, 2026-11-30: decision 6A).
//
// evaluate("(1299 * 0.85) + 49.99")  -> { value: 1154.135 }
// convert("5 km in mi")              -> { value: 3.10686, from: "km", to: "mi", category: "Length" }
// results(query, opts)               -> the rows the launcher shows, best first
//
// Kept free of QML so it runs under any JS engine (tests: scripts/test-launcher.js).

// ── Numbers ─────────────────────────────────────────────────────────────

function _round(v, sig) {
    if (v === 0 || !isFinite(v))
        return v;
    return Number(v.toPrecision(sig));
}

// Text to copy: plain digits, no grouping, at most 12 significant digits.
function plain(v) {
    if (!isFinite(v))
        return String(v);
    const a = Math.abs(v);
    if (a !== 0 && (a >= 1e15 || a < 1e-9))
        return _round(v, 12).toExponential().replace("e+", "e");
    return String(_round(v, 12));
}

// Text to show: grouped thousands, at most 10 significant digits.
function pretty(v, groupSep, decimalSep) {
    if (!isFinite(v))
        return v > 0 ? "∞" : v < 0 ? "−∞" : "—";
    const gs = groupSep === undefined ? "," : groupSep;
    const ds = decimalSep === undefined ? "." : decimalSep;
    const a = Math.abs(v);
    if (a !== 0 && (a >= 1e15 || a < 1e-6)) {
        const parts = _round(v, 8).toExponential().split("e");
        return parts[0].replace(".", ds) + " × 10^" + parts[1].replace("+", "");
    }
    const s = String(_round(v, 10));
    const neg = s.charAt(0) === "-";
    const body = neg ? s.slice(1) : s;
    const dot = body.indexOf(".");
    let intPart = dot >= 0 ? body.slice(0, dot) : body;
    const frac = dot >= 0 ? body.slice(dot + 1) : "";
    intPart = intPart.replace(/\B(?=(\d{3})+(?!\d))/g, gs);
    return (neg ? "−" : "") + intPart + (frac ? ds + frac : "");
}

// ── Expressions ─────────────────────────────────────────────────────────

const CONSTANTS = {
    "pi": Math.PI,
    "π": Math.PI,
    "e": Math.E,
    "tau": 2 * Math.PI,
    "τ": 2 * Math.PI,
    "phi": (1 + Math.sqrt(5)) / 2,
    "φ": (1 + Math.sqrt(5)) / 2
};

function _fact(n) {
    if (n < 0 || n !== Math.floor(n) || n > 170)
        throw new Error("factorial");
    let r = 1;
    for (let i = 2; i <= n; i++)
        r *= i;
    return r;
}

const FUNCTIONS = {
    "sqrt": [1, 1, Math.sqrt],
    "cbrt": [1, 1, Math.cbrt],
    "abs": [1, 1, Math.abs],
    "ln": [1, 1, Math.log],
    "log": [1, 2, (x, b) => b === undefined ? Math.log10(x) : Math.log(x) / Math.log(b)],
    "log10": [1, 1, Math.log10],
    "log2": [1, 1, Math.log2],
    "exp": [1, 1, Math.exp],
    "sin": [1, 1, Math.sin],
    "cos": [1, 1, Math.cos],
    "tan": [1, 1, Math.tan],
    "asin": [1, 1, Math.asin],
    "acos": [1, 1, Math.acos],
    "atan": [1, 1, Math.atan],
    "sinh": [1, 1, Math.sinh],
    "cosh": [1, 1, Math.cosh],
    "tanh": [1, 1, Math.tanh],
    "round": [1, 2, (x, d) => d === undefined ? Math.round(x) : Math.round(x * Math.pow(10, d)) / Math.pow(10, d)],
    "floor": [1, 1, Math.floor],
    "ceil": [1, 1, Math.ceil],
    "min": [1, 99, Math.min],
    "max": [1, 99, Math.max],
    "pow": [2, 2, Math.pow],
    "hypot": [1, 99, Math.hypot],
    "fact": [1, 1, _fact]
};

function _tokenize(src) {
    const out = [];
    let i = 0;
    const s = src;
    while (i < s.length) {
        const c = s.charAt(i);
        if (/\s/.test(c)) {
            i++;
            continue;
        }
        let m = /^0x[0-9a-f]+/i.exec(s.slice(i)) || /^0b[01]+/i.exec(s.slice(i)) || /^0o[0-7]+/i.exec(s.slice(i));
        if (m) {
            const t = m[0];
            const base = /^0x/i.test(t) ? 16 : /^0b/i.test(t) ? 2 : 8;
            out.push({ t: "num", v: parseInt(t.slice(2), base), explicit: true });
            i += t.length;
            continue;
        }
        m = /^(\d+(?:\.\d+)?|\.\d+)(?:e[+-]?\d+)?/i.exec(s.slice(i));
        if (m) {
            out.push({ t: "num", v: parseFloat(m[0]) });
            i += m[0].length;
            continue;
        }
        if (s.slice(i, i + 2) === "**") {
            out.push({ t: "op", v: "^" });
            i += 2;
            continue;
        }
        if ("+-*/^%!(),×÷·−–".indexOf(c) >= 0) {
            const map = { "×": "*", "·": "*", "÷": "/", "−": "-", "–": "-" };
            const v = map[c] || c;
            out.push({ t: v === "(" || v === ")" ? v : v === "," ? "," : "op", v: v });
            i++;
            continue;
        }
        m = /^[a-zπτφ][a-z0-9]*/i.exec(s.slice(i));
        if (m) {
            out.push({ t: "id", v: m[0].toLowerCase() });
            i += m[0].length;
            continue;
        }
        throw new Error("char " + c);
    }
    return out;
}

// A small recursive descent parser. -2^2 = -4, 2^3^2 = 512, 2pi and 3(4) multiply,
// "50 + 10%" is 55, "15% of 80" is 12, 5! is 120.
function evaluate(src) {
    const toks = _tokenize(String(src));
    if (toks.length === 0)
        throw new Error("empty");
    let p = 0;
    let usedOperator = false;
    const peek = () => toks[p];
    const next = () => toks[p++];
    const isOp = (v) => peek() && peek().t === "op" && peek().v === v;

    function primary() {
        const tk = next();
        if (!tk)
            throw new Error("end");
        if (tk.t === "num") {
            if (tk.explicit)
                usedOperator = true;
            return { v: tk.v };
        }
        if (tk.t === "(") {
            const r = expr();
            if (!peek() || peek().t !== ")")
                throw new Error("paren");
            next();
            return { v: r.v };
        }
        if (tk.t === "id") {
            if (FUNCTIONS[tk.v] && peek() && peek().t === "(") {
                next();
                const args = [];
                if (peek() && peek().t !== ")") {
                    args.push(expr().v);
                    while (peek() && peek().t === ",") {
                        next();
                        args.push(expr().v);
                    }
                }
                if (!peek() || peek().t !== ")")
                    throw new Error("paren");
                next();
                const f = FUNCTIONS[tk.v];
                if (args.length < f[0] || args.length > f[1])
                    throw new Error("args");
                usedOperator = true;
                return { v: f[2].apply(null, args) };
            }
            // A constant alone ("e", "pi") is not math: typing "e" then Enter opens an app
            if (CONSTANTS[tk.v] !== undefined)
                return { v: CONSTANTS[tk.v] };
            throw new Error("name " + tk.v);
        }
        throw new Error("token");
    }

    function postfix() {
        let r = primary();
        while (peek() && peek().t === "op" && (peek().v === "!" || peek().v === "%")) {
            const op = next().v;
            usedOperator = true;
            if (op === "!")
                r = { v: _fact(r.v) };
            else
                r = { v: r.v / 100, pct: true };
        }
        return r;
    }

    function power() {
        const base = postfix();
        if (isOp("^")) {
            next();
            usedOperator = true;
            const ex = unary();
            return { v: Math.pow(base.v, ex.v) };
        }
        return base;
    }

    function unary() {
        if (isOp("-")) {
            next();
            const r = unary();
            return { v: -r.v, pct: r.pct };
        }
        if (isOp("+")) {
            next();
            return unary();
        }
        return power();
    }

    function startsOperand() {
        const tk = peek();
        return tk && (tk.t === "num" || tk.t === "(" || (tk.t === "id" && tk.v !== "of" && tk.v !== "mod"));
    }

    function term() {
        let left = unary();
        for (;;) {
            if (isOp("*") || isOp("/")) {
                const op = next().v;
                usedOperator = true;
                const right = unary();
                left = { v: op === "*" ? left.v * right.v : left.v / right.v };
            } else if (peek() && peek().t === "id" && peek().v === "mod") {
                next();
                usedOperator = true;
                const right = unary();
                left = { v: ((left.v % right.v) + right.v) % right.v };
            } else if (peek() && peek().t === "id" && peek().v === "of" && left.pct) {
                next();
                const right = unary();
                left = { v: left.v * right.v };
            } else if (startsOperand()) {
                // implicit multiplication: 2pi, 3(4), (1+2)(3+4)
                usedOperator = true;
                const right = unary();
                left = { v: left.v * right.v };
            } else {
                return left;
            }
        }
    }

    function expr() {
        let left = term();
        while (isOp("+") || isOp("-")) {
            const op = next().v;
            usedOperator = true;
            const right = term();
            // 50 + 10% is 55, 50 - 10% is 45
            const rv = right.pct ? left.v * right.v : right.v;
            left = { v: op === "+" ? left.v + rv : left.v - rv };
        }
        return left;
    }

    const r = expr();
    if (p !== toks.length)
        throw new Error("trailing");
    if (typeof r.v !== "number" || isNaN(r.v))
        throw new Error("nan");
    return { value: r.v, usedOperator: usedOperator };
}

// Math in the All view: only when it really is math (an operator or a function),
// so "2048" or "7zip" stay app searches.
function tryMath(src, requireOperator) {
    const text = String(src || "").trim().replace(/=\s*$/, "");
    if (!text || !/[\dπτφ]|\b(pi|tau|phi|e)\b/i.test(text))
        return null;
    try {
        const r = evaluate(text);
        if (requireOperator && !r.usedOperator)
            return null;
        if (!isFinite(r.value))
            return null;
        return r;
    } catch (e) {
        return null;
    }
}

// ── Units ───────────────────────────────────────────────────────────────

// [category, factor to the base unit, names...]. Base: m, kg, B, m², L, m/s, s.
const UNITS = [
    ["Length", 1, "m", "meter", "meters", "metre", "metres"],
    ["Length", 1000, "km", "kilometer", "kilometers", "kilometre", "kilometres"],
    ["Length", 0.01, "cm", "centimeter", "centimeters"],
    ["Length", 0.001, "mm", "millimeter", "millimeters"],
    ["Length", 1e-6, "µm", "um", "micrometer", "micron"],
    ["Length", 1e-9, "nm", "nanometer"],
    ["Length", 1609.344, "mi", "mile", "miles"],
    ["Length", 0.9144, "yd", "yard", "yards"],
    ["Length", 0.3048, "ft", "foot", "feet", "'"],
    ["Length", 0.0254, "in", "inch", "inches", "\""],
    ["Length", 1852, "nmi", "nautical mile"],
    ["Mass", 1, "kg", "kilogram", "kilograms", "kilo", "kilos"],
    ["Mass", 0.001, "g", "gram", "grams"],
    ["Mass", 1e-6, "mg", "milligram", "milligrams"],
    ["Mass", 1000, "t", "tonne", "tonnes", "ton", "tons"],
    ["Mass", 0.45359237, "lb", "lbs", "pound", "pounds"],
    ["Mass", 0.028349523125, "oz", "ounce", "ounces"],
    ["Mass", 6.35029318, "st", "stone", "stones"],
    ["Data", 1, "B", "byte", "bytes"],
    ["Data", 0.125, "bit", "bits", "b"],
    ["Data", 1e3, "kB", "KB", "kilobyte", "kilobytes"],
    ["Data", 1e6, "MB", "megabyte", "megabytes"],
    ["Data", 1e9, "GB", "gigabyte", "gigabytes"],
    ["Data", 1e12, "TB", "terabyte", "terabytes"],
    ["Data", 1e15, "PB", "petabyte", "petabytes"],
    ["Data", 1024, "KiB", "kibibyte"],
    ["Data", 1048576, "MiB", "mebibyte"],
    ["Data", 1073741824, "GiB", "gibibyte"],
    ["Data", 1099511627776, "TiB", "tebibyte"],
    ["Data", 125, "kbit", "Kbit", "kb"],
    ["Data", 125000, "Mbit", "mbit"],
    ["Data", 125000000, "Gbit", "gbit"],
    ["Area", 1, "m²", "m2", "sqm", "square meter", "square meters"],
    ["Area", 1e6, "km²", "km2", "square kilometer", "square kilometers"],
    ["Area", 1e-4, "cm²", "cm2"],
    ["Area", 10000, "ha", "hectare", "hectares"],
    ["Area", 4046.8564224, "acre", "acres", "ac"],
    ["Area", 0.09290304, "ft²", "ft2", "sqft", "square foot", "square feet"],
    ["Area", 0.00064516, "in²", "in2", "sqin"],
    ["Area", 0.83612736, "yd²", "yd2"],
    ["Area", 2589988.110336, "mi²", "mi2", "square mile", "square miles"],
    ["Volume", 1, "L", "l", "liter", "liters", "litre", "litres"],
    ["Volume", 0.001, "mL", "ml", "milliliter", "milliliters", "cm3", "cm³", "cc"],
    ["Volume", 0.01, "cL", "cl"],
    ["Volume", 0.1, "dL", "dl"],
    ["Volume", 1000, "m³", "m3"],
    ["Volume", 3.785411784, "gal", "gallon", "gallons"],
    ["Volume", 4.54609, "imp gal", "impgal", "uk gallon"],
    ["Volume", 0.946352946, "qt", "quart", "quarts"],
    ["Volume", 0.473176473, "pt", "pint", "pints"],
    ["Volume", 0.2365882365, "cup", "cups"],
    ["Volume", 0.0295735295625, "fl oz", "floz"],
    ["Volume", 0.01478676478125, "tbsp", "tablespoon", "tablespoons"],
    ["Volume", 0.00492892159375, "tsp", "teaspoon", "teaspoons"],
    ["Speed", 1, "m/s", "mps"],
    ["Speed", 1 / 3.6, "km/h", "kmh", "kph"],
    ["Speed", 0.44704, "mph", "mi/h"],
    ["Speed", 0.514444444, "kn", "knot", "knots"],
    ["Speed", 0.3048, "ft/s", "fps"],
    ["Time", 1, "s", "sec", "secs", "second", "seconds"],
    ["Time", 0.001, "ms", "millisecond", "milliseconds"],
    ["Time", 60, "min", "mins", "minute", "minutes"],
    ["Time", 3600, "h", "hr", "hrs", "hour", "hours"],
    ["Time", 86400, "d", "day", "days"],
    ["Time", 604800, "wk", "week", "weeks"],
    ["Time", 31557600, "yr", "year", "years"]
];

const TEMPS = {
    "°C": ["c", "°c", "celsius", "degc", "deg c", "℃"],
    "°F": ["f", "°f", "fahrenheit", "degf", "deg f", "℉"],
    "K": ["k", "kelvin"]
};

function _units() {
    const exact = {};
    const lower = {};
    for (let i = 0; i < UNITS.length; i++) {
        const u = UNITS[i];
        const rec = { category: u[0], factor: u[1], symbol: u[2] };
        for (let j = 2; j < u.length; j++) {
            exact[u[j]] = rec;
            if (lower[u[j].toLowerCase()] === undefined)
                lower[u[j].toLowerCase()] = rec;
        }
    }
    for (const sym in TEMPS) {
        const rec = { category: "Temperature", symbol: sym };
        exact[sym] = rec;
        for (const n of TEMPS[sym])
            lower[n] = rec;
    }
    return { exact: exact, lower: lower };
}

const _U = _units();

function unit(name) {
    const n = String(name || "").trim().replace(/\.$/, "");
    if (!n)
        return null;
    return _U.exact[n] || _U.lower[n.toLowerCase()] || null;
}

function _toKelvin(v, sym) {
    return sym === "°C" ? v + 273.15 : sym === "°F" ? (v - 32) * 5 / 9 + 273.15 : v;
}

function _fromKelvin(k, sym) {
    return sym === "°C" ? k - 273.15 : sym === "°F" ? (k - 273.15) * 9 / 5 + 32 : k;
}

// "5 km in mi", "72f to c", "1.5 GB as MiB", "3 ft 2 in"... (only the first form)
function convert(src) {
    const text = String(src || "").trim();
    // Try every " in " / " to " split: "1 in in mm" has two
    const sep = /\s+(?:in|to|as|into|=|->|→)(?=\s)/gi;
    let m;
    while ((m = sep.exec(text)) !== null) {
        const r = _convertParts(text.slice(0, m.index), text.slice(m.index + m[0].length));
        if (r)
            return r;
    }
    return null;
}

function _convertParts(leftText, toText) {
    const to = unit(toText);
    if (!to)
        return null;
    // The left side: a number (or math), then a unit
    const left = /^(.*?[\d)πτφ.])\s*([A-Za-zµ°℃℉'"][^()]*?)$/.exec(leftText.trim());
    if (!left)
        return null;
    const from = unit(left[2]);
    if (!from || from.category !== to.category)
        return null;
    let amount;
    try {
        amount = evaluate(left[1]).value;
    } catch (e) {
        return null;
    }
    let value;
    if (from.category === "Temperature")
        value = _fromKelvin(_toKelvin(amount, from.symbol), to.symbol);
    else
        value = amount * from.factor / to.factor;
    if (!isFinite(value))
        return null;
    return {
        value: value,
        amount: amount,
        from: from.symbol,
        to: to.symbol,
        category: from.category
    };
}

// ── What the launcher shows ─────────────────────────────────────────────

const CATEGORY_ICONS = {
    "Length": "straighten",
    "Mass": "scale",
    "Temperature": "device_thermostat",
    "Data": "sd_storage",
    "Area": "square_foot",
    "Volume": "water_drop",
    "Speed": "speed",
    "Time": "schedule"
};

// opts: { math: bool, units: bool, explicit: bool (the "=" trigger), groupSep, decimalSep }
function results(query, opts) {
    const o = opts || {};
    const q = String(query || "").trim();
    if (!q)
        return [];
    const out = [];
    if (o.units !== false) {
        const c = convert(q);
        if (c) {
            out.push({
                kind: "unit",
                category: c.category,
                icon: CATEGORY_ICONS[c.category] || "swap_horiz",
                expression: (o.inFormat || "%1 in %2").replace("%1", pretty(c.amount, o.groupSep, o.decimalSep) + " " + c.from).replace("%2", c.to),
                display: pretty(c.value, o.groupSep, o.decimalSep) + " " + c.to,
                copy: plain(c.value),
                value: c.value
            });
            return out;
        }
    }
    if (o.math !== false) {
        const r = tryMath(q, !o.explicit);
        if (r) {
            out.push({
                kind: "calc",
                category: "Calculator",
                icon: "calculate",
                expression: q.replace(/=\s*$/, "").trim(),
                display: pretty(r.value, o.groupSep, o.decimalSep),
                copy: plain(r.value),
                value: r.value
            });
        }
    }
    return out;
}
