import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Plugins

// Oni Blue web apps: a DMS daemon plugin. Every web app ("Install as app" in Chrome or
// another Chromium browser) is a menu entry per profile, with the same name and icon.
// This labels each one in DMS's own launcher with the browser and profile it opens:
// a second line "Chrome · Work", and "Gmail · Work" in the name when the same app is in
// more than one profile (grid tiles show the name only). Or it hides them.
//
// It changes nothing in DMS's code and writes no file of its own into DMS. It only calls
// DMS's own per-app functions, the same ones right-click → Edit and Hide use:
//   SessionData.setAppOverride / getAppOverride / clearAppOverride  (appOverrides)
//   SessionData.hideApp / showApp / isAppHidden                     (hiddenApps)
// DMS keeps session.json in memory, so nothing else may edit that file.
//
// The person always wins. The plugin remembers exactly what it set (plugin state,
// ~/.local/state/dms/plugins/oniWebApps_state.json). It never touches a name or a hide
// the person made. When the person edits or resets a name we set, or shows an app we
// hid, it leaves that app alone from then on. "As the browser made them", "Put
// everything back" and switching the plugin off remove only what we set.
//
// Browser and profile names come from the browser picker's scan
// (browser-picker --web-apps-json), so there is one parser for the browsers' files.
PluginComponent {
    id: root

    readonly property string pid: "oniWebApps"
    readonly property string picker: "/usr/libexec/oni-blue/browser-picker"

    // ── Settings (DMS Settings → Plugins → Web apps) ──
    readonly property string mode: ["label", "browser", "hide"].indexOf(pluginData.mode) >= 0 ? pluginData.mode : "label"
    readonly property string nameProfile: ["dupes", "always", "never"].indexOf(pluginData.nameProfile) >= 0 ? pluginData.nameProfile : "dupes"
    readonly property string secondLine: ["both", "profile", "none"].indexOf(pluginData.secondLine) >= 0 ? pluginData.secondLine : "both"
    readonly property var hiddenProfiles: toArray(pluginData.hiddenProfiles)

    onModeChanged: schedule()
    onNameProfileChanged: schedule()
    onSecondLineChanged: schedule()
    onHiddenProfilesChanged: schedule()

    // ── What we know ──
    property var scan: null          // {apps, profiles} from the picker, null until the first scan
    property var owned: ({})         // app id → {override: {name?, comment?} | null, hidden: bool}: only what we set
    property var releasedName: []    // apps whose name the person changed or reset: we never rename them
    property var releasedHide: []    // apps the person showed again: we never hide them
    property bool applying: false

    function toArray(v) {
        return v && typeof v.length === "number" && typeof v !== "string" ? Array.prototype.slice.call(v) : [];
    }

    // ── Finding web apps ──
    // DMS's own list of menu entries, so ids match what the launcher uses.
    function webAppEntries() {
        const all = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const e = all[i];
            const ex = e ? String(e.execString || "") : "";
            if (!e || !e.id || ex.indexOf("--app-id=") < 0)
                continue;
            const app = /--app-id=([^\s"']+)/.exec(ex);
            const prof = /(["']?)--profile-directory=(.*?)\1(?=\s|$)/.exec(ex);
            out.push({
                "id": e.id,
                "name": String(e.name || e.id),
                "appId": app ? app[1] : "",
                "profile": prof ? prof[2] : "Default"
            });
        }
        return out;
    }

    function rescan() {
        Proc.runCommand("oniWebApps.scan", [picker, "--web-apps-json"], (out, code) => {
            if (code !== 0) {
                console.warn("oniWebApps: browser-picker --web-apps-json exit", code);
                return;
            }
            try {
                const data = JSON.parse(out);
                root.scan = {
                    "apps": toArray(data.apps),
                    "profiles": toArray(data.profiles)
                };
            } catch (e) {
                console.warn("oniWebApps: can't read the web app list:", e);
                return;
            }
            // The launcher (oniLauncher) uses this scan instead of running its own
            PluginService.setGlobalVar(pid, "scan", root.scan.apps);
            root.schedule();
        }, 800, 15000, root);
    }

    // ── Working out what each app should look like ──
    function profileKey(a) {
        return (a.browser || "") + "/" + (a.profile || "");
    }

    // Every key counts (name, icon, comment, envVars, extraFlags, launchOnDgpu, and any
    // DMS adds later), so a change of any kind in right-click → Edit makes it the person's.
    function sameOverride(a, b) {
        const norm = o => {
            if (!o || typeof o !== "object")
                return "";
            return Object.keys(o).filter(k => o[k] !== undefined && o[k] !== null && o[k] !== "").sort().map(k => k + "=" + JSON.stringify(o[k])).join("\u0001");
        };
        return norm(a) === norm(b);
    }

    function cleanOverride(o) {
        const out = {};
        if (o && o.name)
            out.name = o.name;
        if (o && o.comment)
            out.comment = o.comment;
        return Object.keys(out).length ? out : null;
    }

    // The apps DMS lists, each joined with its browser and profile from the scan
    function currentApps() {
        const byDesktop = {};
        const byApp = {};
        const scanned = scan ? scan.apps : [];
        for (let i = 0; i < scanned.length; i++) {
            const s = scanned[i];
            byDesktop[String(s.desktop || "").replace(/\.desktop$/, "")] = s;
            byApp[s.appId + "|" + s.profile] = s;
        }
        return webAppEntries().map(e => {
            const s = byDesktop[e.id] || byApp[e.appId + "|" + e.profile] || null;
            return {
                "id": e.id,
                "name": e.name,
                "browser": s ? (s.browser || "") : "",
                "browserName": s ? (s.browserName || "") : "",
                "profile": s ? (s.profile || e.profile) : e.profile,
                "profileName": s ? (s.profileName || s.profile || e.profile) : e.profile
            };
        });
    }

    function schedule() {
        if (!applying)
            applyTimer.restart();
    }

    Timer {
        id: applyTimer
        interval: 300
        onTriggered: root.apply()
    }

    function sessionReady() {
        return SessionData._hasLoaded && !SessionData._parseError;
    }

    function apply() {
        if (!scan || !sessionReady())
            return;
        applying = true;
        try {
            reconcile();
        } catch (e) {
            console.warn("oniWebApps:", e);
        }
        applying = false;
        publish();
    }

    function reconcile() {
        const apps = currentApps();
        const own = Object.assign({}, owned);
        const relName = new Set(releasedName);
        const relHide = new Set(releasedHide);
        const hiddenProf = new Set(hiddenProfiles);
        let changed = false;

        // 1. Did the person take over anything we set? Then it's theirs from now on.
        for (const id in own) {
            const rec = own[id];
            if (rec.override && !sameOverride(SessionData.getAppOverride(id), rec.override)) {
                relName.add(id);
                rec.override = null;
                changed = true;
            }
            if (rec.hidden && !SessionData.isAppHidden(id)) {
                relHide.add(id);
                rec.hidden = false;
                changed = true;
            }
        }

        // 2. Hide or show
        for (const a of apps) {
            const rec = own[a.id] || (own[a.id] = { "override": null, "hidden": false });
            const wantHide = (mode === "hide" || (mode === "label" && hiddenProf.has(profileKey(a)))) && !relHide.has(a.id);
            if (wantHide && !rec.hidden && !SessionData.isAppHidden(a.id)) {
                SessionData.hideApp(a.id);
                rec.hidden = true;
                changed = true;
            } else if (!wantHide && rec.hidden) {
                SessionData.showApp(a.id);
                rec.hidden = false;
                changed = true;
            }
            a.shown = !SessionData.isAppHidden(a.id);
        }

        // 3. Labels. "More than one profile" counts only apps the launcher shows.
        const groups = {};
        for (const a of apps) {
            if (!a.shown)
                continue;
            const k = a.name.trim().toLowerCase();
            (groups[k] = groups[k] || []).push(a);
        }
        for (const a of apps) {
            const rec = own[a.id];
            let want = null;
            if (mode === "label" && a.shown && !relName.has(a.id)) {
                const group = groups[a.name.trim().toLowerCase()] || [a];
                // Two browsers with a profile of the same name: say which browser too
                const clash = group.some(b => b !== a && b.profileName === a.profileName && b.browser !== a.browser);
                const tag = clash && a.browserName ? a.browserName + " " + a.profileName : a.profileName;
                const withProfile = nameProfile === "always" || (nameProfile === "dupes" && group.length > 1);
                want = cleanOverride({
                    "name": withProfile ? a.name + " · " + tag : "",
                    "comment": secondLine === "both" ? (a.browserName ? a.browserName + " · " + a.profileName : a.profileName) : secondLine === "profile" ? a.profileName : ""
                });
            }
            const cur = SessionData.getAppOverride(a.id);
            if (want) {
                if (rec.override) {
                    if (!sameOverride(rec.override, want)) {
                        SessionData.setAppOverride(a.id, want);
                        rec.override = want;
                        changed = true;
                    }
                } else if (!cur) {
                    SessionData.setAppOverride(a.id, want);
                    rec.override = want;
                    changed = true;
                }
                // else: the person's own name. Never touched.
            } else if (rec.override) {
                SessionData.clearAppOverride(a.id);
                rec.override = null;
                changed = true;
            }
        }

        // 4. Web apps that are gone (uninstalled): take back what we set, forget them.
        // Only when the picker's own file scan doesn't find them either.
        const present = new Set(apps.map(a => a.id));
        const onDisk = new Set(scan.apps.map(s => String(s.desktop || "").replace(/\.desktop$/, "")));
        for (const id in own) {
            const rec = own[id];
            if (!present.has(id) && !onDisk.has(id)) {
                undoOne(id, rec);
                delete own[id];
                relName.delete(id);
                relHide.delete(id);
                changed = true;
            } else if (!rec.override && !rec.hidden) {
                delete own[id];
            }
        }
        for (const id of Array.from(relName).concat(Array.from(relHide))) {
            if (!present.has(id) && !onDisk.has(id)) {
                relName.delete(id);
                relHide.delete(id);
                changed = true;
            }
        }

        owned = own;
        releasedName = Array.from(relName);
        releasedHide = Array.from(relHide);
        if (changed)
            saveState();
    }

    // Take back one app's changes, but only while they are still exactly ours
    function undoOne(id, rec) {
        if (rec.override && sameOverride(SessionData.getAppOverride(id), rec.override))
            SessionData.clearAppOverride(id);
        if (rec.hidden && SessionData.isAppHidden(id))
            SessionData.showApp(id);
    }

    // "Put everything back", and switching the plugin off
    function restoreAll() {
        if (!sessionReady())
            return 0;
        applying = true;
        let n = 0;
        for (const id in owned) {
            undoOne(id, owned[id]);
            n++;
        }
        owned = {};
        applying = false;
        saveState();
        publish();
        return n;
    }

    // ── Plugin state ──
    function loadState() {
        const o = PluginService.loadPluginState(pid, "owned", {});
        const own = {};
        if (o && typeof o === "object") {
            for (const id in o) {
                const r = o[id] || {};
                own[id] = {
                    "override": cleanOverride(r.override),
                    "hidden": r.hidden === true
                };
            }
        }
        owned = own;
        releasedName = toArray(PluginService.loadPluginState(pid, "releasedName", []));
        releasedHide = toArray(PluginService.loadPluginState(pid, "releasedHide", []));
    }

    function saveState() {
        PluginService.savePluginState(pid, "owned", owned);
        PluginService.savePluginState(pid, "releasedName", releasedName);
        PluginService.savePluginState(pid, "releasedHide", releasedHide);
    }

    // ── Shared with the settings page ──
    function publish() {
        let labeled = 0;
        let hidden = 0;
        for (const id in owned) {
            if (owned[id].override)
                labeled++;
            if (owned[id].hidden)
                hidden++;
        }
        const yours = new Set(releasedName.concat(releasedHide));
        PluginService.setGlobalVar(pid, "status", {
            "scanned": scan !== null,
            "found": currentApps().length,
            "labeled": labeled,
            "hidden": hidden,
            "yours": yours.size,
            "profiles": scan ? scan.profiles : []
        });
    }

    // ── Keeping up by itself ──
    // A web app installed or removed: DMS reloads its menu entries, we scan again.
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.rescan();
        }
    }

    // The person changed a name or a hide in DMS: notice it now, not on the next scan.
    Connections {
        target: SessionData
        function onAppOverridesChanged() {
            root.schedule();
        }
        function onHiddenAppsChanged() {
            root.schedule();
        }
        function onLoaded() {
            root.schedule();
        }
    }

    // The settings page asks for a fresh scan when it opens, and for "Put everything back"
    Connections {
        target: PluginService
        function onGlobalVarChanged(changedId, varName) {
            if (changedId !== root.pid)
                return;
            if (varName === "refresh")
                root.rescan();
            else if (varName === "restore")
                root.restoreAll();
        }
    }

    // Profile names can change in the browser without any file DMS watches. Only while
    // there are web apps: a new one comes with a menu entry, which scans again anyway.
    Timer {
        interval: 5 * 60 * 1000
        repeat: true
        running: root.scan !== null && root.scan.apps.length > 0
        onTriggered: root.rescan()
    }

    IpcHandler {
        target: "oniWebApps"

        // dms ipc call oniWebApps status
        function status(): string {
            return JSON.stringify({
                "mode": root.mode,
                "owned": root.owned,
                "releasedName": root.releasedName,
                "releasedHide": root.releasedHide,
                "apps": root.currentApps()
            });
        }

        // dms ipc call oniWebApps refresh
        function refresh(): string {
            root.rescan();
            return "ok";
        }
    }

    Component.onCompleted: {
        loadState();
        publish();
        rescan();
    }

    // Switched off in Settings → Plugins (not a shell restart or logout): take back
    // what we set, so the launcher is as the browser made it.
    Component.onDestruction: {
        try {
            if (SettingsData.getPluginSetting(pid, "enabled", true) === false)
                restoreAll();
        } catch (e) {}
    }
}
