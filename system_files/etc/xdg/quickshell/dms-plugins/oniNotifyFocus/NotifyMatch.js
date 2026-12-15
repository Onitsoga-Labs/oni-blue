.pragma library

// Does a window belong to the app that sent a notification? Pure, so
// scripts/test-notify-focus.js can check it.
//   win:  { class, initialClass } from `hyprctl -j clients`
//   note: { app, entry } from DMS (appName, desktopEntry)

function norm(s) {
    return String(s || "").toLowerCase().replace(/[^a-z0-9]/g, "");
}

// Too short or too common to say which app it is
const VAGUE = ["app", "org", "com", "net", "io", "desktop", "application"];

function names(note) {
    const entry = String((note && note.entry) || "").replace(/\.desktop$/, "");
    return [entry, entry.split(".").pop(), note && note.app]
        .map(norm).filter(n => n.length >= 3 && VAGUE.indexOf(n) < 0);
}

function matches(win, note) {
    if (!win || !note)
        return false;
    const ns = names(note);
    const cs = [win.class, win.initialClass].map(norm).filter(c => c.length >= 3);
    return ns.some(n => cs.some(c => c === n || c.indexOf(n) >= 0 || n.indexOf(c) >= 0));
}
