#!/usr/bin/env node
// Tests for the Lid plugin's screen decisions (oniLid/LidPlan.js): every lid case
// without a laptop. Run: node scripts/test-lid.js   (or bun). CI runs it (image.yml, Offline tests).
const fs = require("fs");
const path = require("path");

const file = path.join(__dirname, "..", "system_files/etc/xdg/quickshell/dms-plugins/oniLid/LidPlan.js");
const src = fs.readFileSync(file, "utf8").replace(/^\.pragma library\s*$/m, "");
const { plan, isPanel } = new Function(src + "\nreturn { plan, isPanel };")();

let fails = 0, count = 0;
function eq(name, got, want) {
    count++;
    if (JSON.stringify(got) !== JSON.stringify(want)) {
        fails++;
        console.log("FAIL", name, "\n  got ", JSON.stringify(got), "\n  want", JSON.stringify(want));
    }
}

const panel = (o) => Object.assign({ id: 0, name: "eDP-1", disabled: false, dpmsStatus: true, mirrorOf: "none" }, o);
const ext = (o) => Object.assign({ id: 1, name: "DP-3", disabled: false, dpmsStatus: true, mirrorOf: "none" }, o);
const none = { off: [], disabled: [] };
const pick = (r) => ({ disable: r.disable, off: r.off, on: r.on, reload: r.reload, ours: r.ours });

eq("panel names", ["eDP-1", "eDP-2", "LVDS-1", "DSI-1", "DP-1", "HDMI-A-1"].map(isPanel), [true, true, true, true, false, false]);

// Lid closed, laptop alone: the panel goes dark, and we remember it
eq("closed alone: dark", pick(plan([panel()], true, none, false, false)),
    { disable: [], off: ["eDP-1"], on: [], reload: false, ours: { off: ["eDP-1"], disabled: [] } });
// Already dark (DMS idle did it): nothing to do, nothing to undo later
eq("closed alone, already dark", pick(plan([panel({ dpmsStatus: false })], true, none, false, false)),
    { disable: [], off: [], on: [], reload: false, ours: { off: [], disabled: [] } });
// Opened again: light what we darkened
eq("opened: light", pick(plan([panel({ dpmsStatus: false })], false, { off: ["eDP-1"], disabled: [] }, false, false)),
    { disable: [], off: [], on: ["eDP-1"], reload: false, ours: { off: [], disabled: [] } });
// Opened while DMS's idle timer has every screen off: leave it to DMS (the plugin asks DMS to wake them)
eq("opened, idle off", pick(plan([panel({ dpmsStatus: false })], false, { off: ["eDP-1"], disabled: [] }, false, true)),
    { disable: [], off: [], on: [], reload: false, ours: { off: [], disabled: [] } });
// Open, a screen someone else darkened (a DPMS key): not ours, leave it
eq("open, dark by someone else", pick(plan([panel({ dpmsStatus: false })], false, none, false, false)).on, []);
// After a crash, lid open, dark panel: light it
eq("first look, open, dark", pick(plan([panel({ dpmsStatus: false })], false, none, true, false)).on, ["eDP-1"]);

// Lid closed with another screen: take the panel away
eq("closed docked: disable", pick(plan([panel(), ext()], true, none, false, false)),
    { disable: ["eDP-1"], off: [], on: [], reload: false, ours: { off: [], disabled: ["eDP-1"] } });
// Already taken away: nothing more
eq("closed docked, already disabled", pick(plan([panel({ disabled: true }), ext()], true, { off: [], disabled: ["eDP-1"] }, false, false)).disable, []);
// A reload brought it back while still closed: take it away again
eq("closed docked, reload brought it back", pick(plan([panel(), ext()], true, { off: [], disabled: ["eDP-1"] }, false, false)).disable, ["eDP-1"]);
// Darkened first, then a screen was plugged in: take it away, forget the dark
eq("dark then docked", pick(plan([panel({ dpmsStatus: false }), ext()], true, { off: ["eDP-1"], disabled: [] }, false, false)),
    { disable: ["eDP-1"], off: [], on: [], reload: false, ours: { off: [], disabled: ["eDP-1"] } });
// Other screen is asleep (DMS idle): still there, panel stays away
eq("docked, other asleep", pick(plan([panel(), ext({ dpmsStatus: false })], true, none, false, false)).disable, ["eDP-1"]);
// Opened while docked: bring it back with the person's own rules
eq("opened docked: reload", pick(plan([panel({ disabled: true }), ext()], false, { off: [], disabled: ["eDP-1"] }, false, false)),
    { disable: [], off: [], on: [], reload: true, ours: { off: [], disabled: [] } });
// Other screen unplugged while closed: the panel must come back (then go dark on the next look)
eq("undocked while closed: reload", pick(plan([panel({ disabled: true })], true, { off: [], disabled: ["eDP-1"] }, false, false)).reload, true);
eq("undocked while closed, after reload: dark", pick(plan([panel()], true, none, false, false)).off, ["eDP-1"]);
// After a crash with no other screen: any disabled panel comes back, or there's no screen at all
eq("first look, closed, disabled, alone", pick(plan([panel({ disabled: true })], true, none, true, false)).reload, true);
// The person disabled the panel themself (their monitor rules): never touched
eq("their own disabled panel, open", pick(plan([panel({ disabled: true }), ext()], false, none, false, false)),
    { disable: [], off: [], on: [], reload: false, ours: { off: [], disabled: [] } });
eq("their own disabled panel, closed alone", pick(plan([panel({ disabled: true })], true, none, false, false)).reload, false);

// Screens that don't count as "another screen"
eq("disabled external isn't another screen", pick(plan([panel(), ext({ disabled: true })], true, none, false, false)).off, ["eDP-1"]);
eq("headless isn't another screen", pick(plan([panel(), ext({ name: "HEADLESS-2" })], true, none, false, false)).off, ["eDP-1"]);
eq("a mirror isn't another screen", pick(plan([panel(), ext({ id: 2, name: "DP-4" }), ext({ id: 3, name: "DP-5", mirrorOf: "2" })], true, none, false, false)).disable, ["eDP-1"]);
// A panel another screen mirrors is left alone (turning it off blanks the mirror)
eq("mirrored panel left alone", pick(plan([panel({ id: 0 }), ext({ mirrorOf: "0" })], true, none, false, false)),
    { disable: [], off: [], on: [], reload: false, ours: { off: [], disabled: [] } });

// Two built-in screens (dual-screen laptops)
eq("two panels, closed alone", pick(plan([panel(), panel({ id: 2, name: "eDP-2" })], true, none, false, false)).off, ["eDP-1", "eDP-2"]);
eq("two panels, docked", pick(plan([panel(), panel({ id: 2, name: "eDP-2" }), ext({ id: 3 })], true, none, false, false)).disable, ["eDP-1", "eDP-2"]);

// A desktop (no built-in screen), and bad input: nothing
eq("desktop", pick(plan([ext()], true, none, false, false)), { disable: [], off: [], on: [], reload: false, ours: { off: [], disabled: [] } });
eq("not a list", pick(plan(null, true, none, false, false)).reload, false);
eq("ours missing", pick(plan([panel()], true, undefined, false, false)).off, ["eDP-1"]);
// The input lists are never changed in place
const before = { off: ["eDP-1"], disabled: [] };
plan([panel({ dpmsStatus: false }), ext()], true, before, false, false);
eq("input untouched", before, { off: ["eDP-1"], disabled: [] });

console.log(fails ? `${fails} of ${count} failed` : `test-lid: ${count} passed`);
process.exit(fails ? 1 : 0);
