#!/usr/bin/env bun
// Tests for the launcher's pure JS (oniLauncher/Calc.js and Model.js).
// Run: bun scripts/test-launcher.js   (or node). No QML needed.
const fs = require("fs");
const path = require("path");

const dir = path.join(__dirname, "..", "system_files/etc/xdg/quickshell/dms-plugins/oniLauncher");

function load(file, names) {
    const src = fs.readFileSync(path.join(dir, file), "utf8").replace(/^\.pragma library\s*$/m, "");
    return new Function(src + "\nreturn {" + names.join(",") + "};")();
}

const C = load("Calc.js", ["evaluate", "tryMath", "convert", "results", "plain", "pretty", "unit"]);
const M = load("Model.js", ["engine", "customUrlProblem", "searchUrl", "matchTrigger", "tint", "buildRows", "flatten", "move", "needsConfirm", "remember", "isWebApp", "orderChips", "fitChips", "moveChip", "matchPhrase", "androidGroups", "isAndroidId", "chipKeys", "chipInfo"]);

let fails = 0;
let count = 0;
function eq(name, got, want) {
    count++;
    const ok = typeof want === "number" ? Math.abs(got - want) < 1e-9 * Math.max(1, Math.abs(want)) : JSON.stringify(got) === JSON.stringify(want);
    if (!ok) {
        fails++;
        console.log("FAIL", name, "got", JSON.stringify(got), "want", JSON.stringify(want));
    }
}

// Math
const v = s => C.evaluate(s).value;
eq("add", v("1+2"), 3);
eq("precedence", v("2+3*4"), 14);
eq("parens", v("(1299 * 0.85) + 49.99"), 1154.14);
eq("unicode ops", v("6 × 7 ÷ 2 − 1"), 20);
eq("power right assoc", v("2^3^2"), 512);
eq("unary minus vs power", v("-2^2"), -4);
eq("starstar", v("2**10"), 1024);
eq("implicit mult", v("2pi"), 2 * Math.PI);
eq("implicit parens", v("3(4+1)"), 15);
eq("percent add", v("50 + 10%"), 55);
eq("percent sub", v("50 - 10%"), 45);
eq("percent of", v("15% of 86.40"), 12.96);
eq("percent alone", v("25%"), 0.25);
eq("factorial", v("5!"), 120);
eq("sqrt", v("sqrt(2) * 210"), Math.sqrt(2) * 210);
eq("min args", v("min(3, 1, 2)"), 1);
eq("hex", v("0x1F + 7"), 38);
eq("bin", v("0b1010"), 10);
eq("mod", v("17 mod 5"), 2);
eq("log base", v("log(8, 2)"), 3);
eq("log10", v("log(1000)"), 3);
eq("exp notation", v("1.5e3"), 1500);

// Only real math shows up in All
eq("bare number not math", C.tryMath("2048", true), null);
eq("app name not math", C.tryMath("7zip", true), null);
eq("word not math", C.tryMath("firefox", true), null);
eq("1password not math", C.tryMath("1password", true), null);
eq("constant alone not math", C.tryMath("e", true), null);
eq("pi alone not math", C.tryMath("pi", true), null);
eq("2pi is math", Math.round(C.tryMath("2pi", true).value * 100), 628);
eq("pi with = is math", Math.round(C.tryMath("pi", false).value * 100), 314);
eq("trailing equals", C.tryMath("2+2=", true).value, 4);
eq("bare number with =", C.tryMath("42", false).value, 42);
eq("divide by zero hidden", C.tryMath("1/0", true), null);

// Formatting
eq("pretty group", C.pretty(1154.14), "1,154.14");
eq("pretty negative", C.pretty(-1234567.5), "−1,234,567.5");
eq("pretty float noise", C.pretty(0.1 + 0.2), "0.3");
eq("plain", C.plain(0.1 + 0.2), "0.3");
eq("plain big", C.plain(65536), "65536");
eq("pretty other separators", C.pretty(1234.5, ".", ","), "1.234,5");

// Units
const cv = s => C.convert(s);
eq("km to mi", cv("5 km in mi").value, 5000 / 1609.344);
eq("no space", cv("5km to m").value, 5000);
eq("inch keyword", cv("1 in in mm").value, 25.4);
eq("temperature F to C", Math.round(cv("72 °F to °C").value * 10) / 10, 22.2);
eq("temperature short", cv("100 c to f").value, 212);
eq("kelvin", cv("0 C in K").value, 273.15);
eq("data", Math.round(cv("1.5 GB in MiB").value * 100) / 100, 1430.51);
eq("data bits", cv("8 bit to B").value, 1);
eq("mass", Math.round(cv("10 lb in kg").value * 1000) / 1000, 4.536);
eq("speed", Math.round(cv("100 km/h in mph").value * 100) / 100, 62.14);
eq("time", cv("2 h in min").value, 120);
eq("volume", Math.round(cv("1 gal in L").value * 1000) / 1000, 3.785);
eq("area", cv("1 ha in m2").value, 10000);
eq("math amount", cv("(2+3) km in m").value, 5000);
eq("category mismatch", cv("5 km in kg"), null);
eq("not a conversion", cv("open in browser"), null);
eq("unknown unit", cv("5 zorks in mi"), null);

// Results
const r1 = C.results("5 km in mi", {});
eq("results unit kind", r1[0].kind, "unit");
eq("results unit display", r1[0].display, "3.106855961 mi");
const r2 = C.results("2+2", {});
eq("results calc", [r2[0].kind, r2[0].display, r2[0].copy], ["calc", "4", "4"]);
eq("results none for app", C.results("calendar", {}).length, 0);
eq("results math off", C.results("2+2", { math: false }).length, 0);

// Web search
eq("ddg url", M.searchUrl("duckduckgo", "", "oni blue & co").url, "https://duckduckgo.com/?q=oni%20blue%20%26%20co");
eq("startpage", M.searchUrl("startpage", "", "x").url, "https://www.startpage.com/do/search?q=x");
eq("brave", M.searchUrl("brave", "", "x").url, "https://search.brave.com/search?q=x");
eq("google", M.searchUrl("google", "", "x").url, "https://www.google.com/search?q=x");
eq("unknown engine falls back", M.searchUrl("nope", "", "x").name, "DuckDuckGo");
eq("custom ok", M.searchUrl("custom", "https://search.example.org/?q=%s", "a b"), { name: "search.example.org", url: "https://search.example.org/?q=a%20b" });
eq("custom http refused", !!M.searchUrl("custom", "http://example.com/?q=%s", "x").problem, true);
eq("custom no %s refused", !!M.customUrlProblem("https://example.com/"), true);
eq("custom javascript refused", !!M.customUrlProblem("javascript:alert(1)//%s"), true);
eq("custom empty refused", !!M.customUrlProblem(""), true);
eq("custom ok problem", M.customUrlProblem("https://kagi.com/search?q=%s"), "");

// Triggers
const trig = [{ trigger: ":", kind: "dms", id: "oniEmoji" }, { trigger: "cb", kind: "dms", id: "dms_clipboard_search" }, { trigger: ">", kind: "run", id: "run" }, { trigger: "=", kind: "calc", id: "calc" }];
eq("symbol trigger", M.matchTrigger(":heart", trig), { trigger: ":", kind: "dms", id: "oniEmoji", rest: "heart" });
eq("symbol trigger alone", M.matchTrigger(">", trig).rest, "");
eq("letter trigger needs space", M.matchTrigger("cbonsai", trig), null);
eq("letter trigger with space", M.matchTrigger("cb hello", trig).rest, "hello");
eq("no trigger", M.matchTrigger("firefox", trig), null);

eq("tint", M.tint("Cal<b>end</b>ar", "#fff"), "Cal<b><font color=\"#fff\">end</font></b>ar");

// Rows and moves: a grid section of 10 (4 columns), then a list of 3
const secs = [{ id: "pinned", title: "Pinned", view: "grid", items: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10] }, { id: "files", title: "Files", view: "list", items: ["a", "b", "c"] }];
const rows = M.buildRows(secs, 4);
eq("rows", rows.map(r => r.type + (r.count || "")), ["header", "grid4", "grid4", "grid2", "header", "item1", "item1", "item1"]);
eq("move right", M.move(secs, rows, { s: 0, i: 0 }, "right"), { s: 0, i: 1 });
eq("move down in grid", M.move(secs, rows, { s: 0, i: 1 }, "down"), { s: 0, i: 5 });
eq("move down to short row clamps", M.move(secs, rows, { s: 0, i: 7 }, "down"), { s: 0, i: 9 });
eq("move down out of grid", M.move(secs, rows, { s: 0, i: 9 }, "down"), { s: 1, i: 0 });
eq("move up into grid keeps column 0", M.move(secs, rows, { s: 1, i: 0 }, "up"), { s: 0, i: 8 });
eq("move up at top stays", M.move(secs, rows, { s: 0, i: 2 }, "up"), { s: 0, i: 2 });
eq("left in list stays", M.move(secs, rows, { s: 1, i: 1 }, "left"), { s: 1, i: 1 });
eq("next section", M.move(secs, rows, { s: 0, i: 3 }, "nextSection"), { s: 1, i: 0 });
eq("prev section", M.move(secs, rows, { s: 1, i: 2 }, "prevSection"), { s: 0, i: 0 });
eq("page down", M.move(secs, rows, { s: 0, i: 0 }, "pageDown", 3), { s: 1, i: 0 });
eq("last", M.move(secs, rows, { s: 0, i: 0 }, "last"), { s: 1, i: 2 });
eq("lost selection goes first", M.move(secs, rows, { s: 5, i: 5 }, "down"), { s: 0, i: 0 });

eq("power confirm", M.needsConfirm({ data: { action: "power:reboot" } }), true);
eq("power lock runs", M.needsConfirm({ data: { action: "power:lock" } }), false);
eq("remember", M.remember(["b", "a", "c"], "a", 3), ["a", "b", "c"]);
eq("web app", M.isWebApp({ data: { execString: "helium --profile-directory=Default --app-id=abc" } }), true);

// Chips: order and hidden from settings, "all" always first (ONI-174)
const keys = ["all", "webapps", "android", "Games", "Office"];
eq("chip default order", M.orderChips(keys, [], []), keys);
eq("chip saved order", M.orderChips(keys, ["Office", "webapps"], []), ["all", "Office", "webapps", "android", "Games"]);
eq("chip hidden", M.orderChips(keys, [], ["android", "Games"]), ["all", "webapps", "Office"]);
eq("all can't be hidden or moved", M.orderChips(keys, ["Office", "all"], ["all"]), ["all", "Office", "webapps", "android", "Games"]);
eq("saved chip that's gone", M.orderChips(["all", "Office"], ["android", "Office"], []), ["all", "Office"]);
eq("no all chip", M.orderChips(["webapps"], [], []), ["webapps"]);
eq("move chip up", M.moveChip(["all", "a", "b", "c"], "c", -1), ["all", "a", "c", "b"]);
eq("move chip never above all", M.moveChip(["all", "a", "b"], "a", -1), ["all", "a", "b"]);
eq("move last chip down stays", M.moveChip(["all", "a", "b"], "b", 1), ["all", "a", "b"]);
eq("chip keys", M.chipKeys().slice(0, 2), ["webapps", "android"]);
eq("chip info", M.chipInfo("Media").icon, "music-notes");
eq("chip info unknown", M.chipInfo("Nope").fallback, "folder");

// Chips that fit: widths 60 each, gap 8, More 70 (wider when it shows the active chip)
const w = [60, 60, 60, 60, 60];
eq("all fit", M.fitChips(w, 332, 8, 70, 90, 0), 5);
eq("some fit, rest in More", M.fitChips(w, 300, 8, 70, 90, 0), 3);
eq("active in More: More is wider", M.fitChips(w, 300, 8, 70, 110, 4), 2);
eq("active still shown", M.fitChips(w, 300, 8, 70, 90, 2), 3);
eq("nothing fits", M.fitChips(w, 60, 8, 70, 90, 0), 0);
eq("no chips", M.fitChips([], 100, 8, 70, 90, -1), 0);

// "launcher settings" finds the launcher's settings
eq("phrase full", M.matchPhrase("launcher settings", "Launcher settings"), 2);
eq("phrase start", M.matchPhrase("launch", "Launcher settings"), 2);
eq("phrase second word only", M.matchPhrase("settings", "Launcher settings"), 1);
eq("phrase too short", M.matchPhrase("la", "Launcher settings"), 0);
eq("phrase other word", M.matchPhrase("launcher firefox", "Launcher settings"), 0);
eq("phrase empty", M.matchPhrase("", "Launcher settings"), 0);

// Android apps (ONI-175)
const app = (id, name) => ({ name: name, data: { id: id } });
const items = [app("waydroid.com.whatsapp", "WhatsApp"), app("firefox", "Firefox"), app("waydroid.com.android.vending", "Play Store"), app("oni-blue-android", "Android apps"), app("waydroid.com.android.settings", "Settings"), app("waydroid.de.bahn", "DB Navigator"), app("waydroid.com.whatsapp", "WhatsApp")];
const g = M.androidGroups(items);
eq("android top order", g.top.map(i => i.data.id), ["oni-blue-android", "waydroid.com.android.settings", "waydroid.com.android.vending"]);
eq("android apps A-Z, no dupes", g.apps.map(i => i.name), ["DB Navigator", "WhatsApp"]);
eq("no android", M.androidGroups([app("firefox", "Firefox"), app("oni-blue-android", "Android apps")]), null);
eq("android id", M.isAndroidId("waydroid.org.fdroid.fdroid"), true);
eq("waydroid itself isn't an app", M.isAndroidId("Waydroid"), false);

console.log(fails === 0 ? `ok: ${count} checks passed` : `${fails} of ${count} checks failed`);
process.exit(fails === 0 ? 0 : 1);
