#!/usr/bin/env node
// Tests for the Notification buttons plugin's app match (oniNotifyFocus/NotifyMatch.js):
// a window is focused after a button click only if it belongs to the app that sent the
// notification. Run: node scripts/test-notify-focus.js. CI runs it (image.yml, Offline tests).
const fs = require("fs");
const path = require("path");

const file = path.join(__dirname, "..", "system_files/etc/xdg/quickshell/dms-plugins/oniNotifyFocus/NotifyMatch.js");
const src = fs.readFileSync(file, "utf8").replace(/^\.pragma library\s*$/m, "");
const { matches } = new Function(src + "\nreturn { matches };")();

let fails = 0, count = 0;
function eq(name, got, want) {
    count++;
    if (got !== want) {
        fails++;
        console.log("FAIL", name, "got", got, "want", want);
    }
}
const w = (cls, init) => ({ class: cls, initialClass: init === undefined ? cls : init });
const n = (app, entry) => ({ app: app, entry: entry });

// Same app
eq("Signal (Electron)", matches(w("signal"), n("Signal", "signal")), true);
eq("Helium web notification", matches(w("helium"), n("Helium", "helium")), true);
eq("Claude (class has a prefix)", matches(w("com.anthropic.Claude"), n("Claude", "")), true);
eq("Flatpak through the portal", matches(w("org.gnome.Calculator"), n("Calculator", "org.gnome.Calculator")), true);
eq("desktop entry with .desktop", matches(w("org.gnome.Nautilus"), n("Files", "org.gnome.Nautilus.desktop")), true);
eq("last part of the entry", matches(w("thunderbird"), n("", "org.mozilla.Thunderbird")), true);
eq("X11 app by initial class", matches(w("", "Steam"), n("Steam", "steam")), true);
eq("case and dashes", matches(w("Microsoft-Teams"), n("microsoft teams", "")), true);

// Another app: never focused
eq("other app", matches(w("discord"), n("Signal", "signal")), false);
eq("browser vs chat", matches(w("helium"), n("Slack", "com.slack.Slack")), false);
eq("empty app name falls back to 'app' in DMS", matches(w("org.example.MyApp"), n("app", "")), false);
eq("vague entry parts", matches(w("com.example.Editor"), n("", "com.example.Viewer")), false);
eq("short names don't count", matches(w("qt"), n("qt", "qt")), false);
eq("no window", matches(null, n("Signal", "signal")), false);
eq("no note", matches(w("signal"), null), false);
eq("empty everything", matches(w("", ""), n("", "")), false);

console.log(fails ? `${fails} of ${count} failed` : `test-notify-focus: ${count} passed`);
process.exit(fails ? 1 : 0);
