import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Plugins
import "Model.js" as M

// Oni Blue's launcher (ONI-128): a DMS plugin. One instance for the whole shell.
// It answers `dms ipc call oniLauncher …` (the keys run /usr/bin/oni-launcher, which
// calls this and falls back to DMS's launcher when ours is off or missing), owns the
// window, and keeps the calculator and command history in ~/.local/state.
//
// DMS is not changed. DMS's own launcher Controller does the searching (DmsBridge.qml).
PluginComponent {
    id: root

    readonly property string pid: "oniLauncher"
    readonly property string picker: "/usr/libexec/oni-blue/browser-picker"

    // ── Settings (DMS Settings → Plugins → Oni Launcher) ──
    function str(v, d) {
        return typeof v === "string" ? v.trim() : d;
    }
    function pick(v, list, d) {
        return list.indexOf(v) >= 0 ? v : d;
    }

    readonly property var cfg: ({
            "takeOver": pluginData.takeOver !== false,
            "size": pick(pluginData.size, ["compact", "comfortable", "large"], "comfortable"),
            "appsView": pick(pluginData.appsView, ["grid", "list"], "grid"),
            "preview": pluginData.preview !== false,
            "hints": pluginData.hints !== false,
            "chips": pluginData.chips !== false,
            // Chip order and hidden chips, by key ("webapps", DMS's English
            // category names); the settings page writes them
            "chipOrder": toArray(pluginData.chipOrder),
            "chipHidden": toArray(pluginData.chipHidden),
            "animations": pick(pluginData.animations, ["off", "gentle", "lively"], "gentle"),
            "webAppsOn": pluginData.webAppsOn !== false,
            "runOn": pluginData.runOn !== false,
            "runTrigger": str(pluginData.runTrigger, ">"),
            "runHistory": pluginData.runHistory !== false,
            "calcOn": pluginData.calcOn !== false,
            "calcTrigger": str(pluginData.calcTrigger, "="),
            "calcInAll": pluginData.calcInAll !== false,
            "unitsOn": pluginData.unitsOn !== false,
            "unitsInAll": pluginData.unitsInAll !== false,
            "calcHistory": pluginData.calcHistory !== false,
            // Privacy: web search is off until the person turns it on (owner, 2026-11-29)
            "webOn": pluginData.webOn === true,
            "webTrigger": str(pluginData.webTrigger, "!"),
            "webInAll": pluginData.webInAll !== false,
            "webEngine": pick(pluginData.webEngine, M.engineIds(), "duckduckgo"),
            "webCustomUrl": str(pluginData.webCustomUrl, ""),
            "unloadOnClose": pluginData.unloadOnClose === true
        })

    // ── State ──
    property bool isOpen: false
    property bool mapped: false
    property var targetScreen: null

    LauncherModel {
        id: model
        cfg: root.cfg
        active: root.isOpen
        screen: root.targetScreen
        onDone: root.close()
        onHistoryChanged: root.saveHistory()
    }

    // Tells DMS's modal manager we're up, so other popups and DMS's launcher close
    QtObject {
        id: modalHandle
        readonly property bool shouldBeVisible: root.isOpen
        readonly property bool allowStacking: false
        readonly property bool keepPopoutsOpen: false
        readonly property bool useOverlayLayer: SettingsData.launcherUseOverlayLayer
        readonly property var effectiveScreen: root.targetScreen
    }

    Connections {
        target: ModalManager
        function onCloseAllModalsExcept(excluded) {
            if (excluded !== modalHandle && root.isOpen)
                root.close();
        }
    }

    Loader {
        id: windowLoader
        active: root.mapped || (!root.cfg.unloadOnClose && root._everOpened)
        sourceComponent: LauncherWindow {
            api: model
            cfg: root.cfg
            shown: root.isOpen
            visible: root.mapped
            screen: root.targetScreen
            onCloseRequested: root.close()
        }
    }
    property bool _everOpened: false

    Timer {
        id: unmapTimer
        interval: 140
        onTriggered: {
            if (!root.isOpen)
                root.mapped = false;
        }
    }

    function focusedScreen() {
        return CompositorService.getFocusedScreen() || (Quickshell.screens.length ? Quickshell.screens[0] : null);
    }

    // ── Open and close ──
    function open(query) {
        const scr = focusedScreen();
        if (isOpen && scr === targetScreen) {
            model.open(query || "");
            panelReset();
            return;
        }
        // Moving to another monitor: DMS's modal manager lets go of the old one first
        if (isOpen)
            ModalManager.closeModal(modalHandle);
        unmapTimer.stop();
        targetScreen = scr;
        _everOpened = true;
        mapped = true;
        isOpen = true;
        model.open(query || "");
        ModalManager.openModal(modalHandle);
        panelReset();
    }

    function openMode(kind) {
        const tr = kind === "run" ? cfg.runTrigger : kind === "calc" ? cfg.calcTrigger : kind === "web" ? cfg.webTrigger : "";
        open("");
        // Set the mode itself: a word trigger ("run") typed into the box needs a space to count
        if (kind === "run" || kind === "calc" || kind === "web") {
            model.mode = model.modeFor({ "kind": kind, "trigger": tr || "", "id": kind });
            model.pushQuery();
        }
    }

    function panelReset() {
        Qt.callLater(() => {
            const w = windowLoader.item;
            if (!w)
                return;
            w.panel.reset(model.text);
            w.panel.focusField();
        });
    }

    function close() {
        if (!isOpen)
            return;
        isOpen = false;
        ModalManager.closeModal(modalHandle);
        unmapTimer.restart();
    }

    function toggle(query) {
        if (isOpen)
            close();
        else
            open(query);
    }

    // ── History, kept in ~/.local/state/dms/plugins/oniLauncher_state.json ──
    function toArray(v) {
        return v && typeof v.length === "number" && typeof v !== "string" ? Array.prototype.slice.call(v) : [];
    }

    function loadHistory() {
        model.calcHistory = toArray(PluginService.loadPluginState(pid, "calcHistory", [])).filter(h => h && h.expression);
        model.runHistory = toArray(PluginService.loadPluginState(pid, "runHistory", [])).filter(c => typeof c === "string" && c);
        forgetIfOff();   // switched off while DMS wasn't running
    }

    // Turning a "Remember" switch off forgets what it kept, on disk too (only when
    // something was kept, so nothing is written at start-up)
    readonly property bool runHistoryOn: cfg.runHistory
    readonly property bool calcHistoryOn: cfg.calcHistory
    onRunHistoryOnChanged: forgetIfOff()
    onCalcHistoryOnChanged: forgetIfOff()
    function forgetIfOff() {
        const run = !cfg.runHistory && model.runHistory.length > 0;
        const calc = !cfg.calcHistory && model.calcHistory.length > 0;
        if (run)
            model.runHistory = [];
        if (calc)
            model.calcHistory = [];
        if (run || calc)
            saveHistory();
    }

    function saveHistory() {
        PluginService.savePluginState(pid, "calcHistory", cfg.calcHistory ? model.calcHistory : []);
        PluginService.savePluginState(pid, "runHistory", cfg.runHistory ? model.runHistory : []);
    }

    function clearHistory() {
        model.calcHistory = [];
        model.runHistory = [];
        saveHistory();
    }

    // ── Web apps: browser and profile names from the browser picker's scan ──
    // The Web apps plugin (oniWebApps) runs the same scan and shares it; we scan
    // ourselves only while that plugin is off.
    readonly property string webAppsPlugin: "oniWebApps"

    function useWebApps(apps) {
        const map = {};
        for (const a of toArray(apps)) {
            const id = String(a.desktop || "").replace(/\.desktop$/, "");
            if (id)
                map[id] = {
                    "profileName": a.profileName || a.profile || "",
                    "browserName": a.browserName || ""
                };
        }
        model.webAppInfo = map;
    }

    function scanWebApps() {
        if (PluginService.isPluginLoaded(webAppsPlugin)) {
            const shared = PluginService.getGlobalVar(webAppsPlugin, "scan", null);
            if (shared)
                useWebApps(shared);
            return;
        }
        Proc.runCommand("oniLauncher.webapps", [picker, "--web-apps-json"], (out, code) => {
            if (code !== 0)
                return;
            try {
                useWebApps(JSON.parse(out).apps);
            } catch (e) {
                console.warn("oniLauncher: can't read the web app list:", e);
            }
        }, 1500, 15000, root);
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.scanWebApps();
        }
    }

    // ── The dock button: ours or DMS's ──
    // Only on a click in the settings page or `ujust launcher oni|dms`, never by itself
    // (rules: defaults are seeded once, user changes always win).
    readonly property string widgetId: "oniLauncher"

    function dockState() {
        const docks = SettingsData.dockConfigs || [];
        if (docks.length === 0)
            return "none";
        let ours = 0;
        for (const d of docks) {
            if ((d.widgets || []).some(w => w.widgetId === widgetId && w.enabled !== false) && d.launcherEnabled !== true)
                ours++;
        }
        return ours === docks.length ? "oni" : ours === 0 ? "dms" : "mixed";
    }

    function useOurDock() {
        for (const d of (SettingsData.dockConfigs || [])) {
            const widgets = (d.widgets || []).slice();
            const order = (d.order || []).slice();
            const mine = d.id + "_oni_launcher";
            if (!widgets.some(w => w.widgetId === widgetId)) {
                let at = widgets.findIndex(w => w.widgetId === "dockLauncher");
                if (at < 0)
                    at = Math.max(0, widgets.findIndex(w => w.widgetId === "appsDock"));
                widgets.splice(at, 0, { "id": mine, "widgetId": widgetId, "enabled": true });
                if (order.length > 0) {
                    const launcher = widgets.find(w => w.widgetId === "dockLauncher");
                    let oi = launcher ? order.indexOf(launcher.id) : -1;
                    if (oi < 0)
                        oi = 0;
                    order.splice(oi, 0, mine);
                }
            } else {
                for (let i = 0; i < widgets.length; i++) {
                    if (widgets[i].widgetId === widgetId)
                        widgets[i] = Object.assign({}, widgets[i], { "enabled": true });
                }
            }
            SettingsData.updateDockConfig(d.id, { "widgets": widgets, "order": order, "launcherEnabled": false });
        }
        return dockState();
    }

    function useDmsDock() {
        for (const d of (SettingsData.dockConfigs || [])) {
            const gone = (d.widgets || []).filter(w => w.widgetId === widgetId).map(w => w.id);
            const widgets = (d.widgets || []).filter(w => w.widgetId !== widgetId);
            const order = (d.order || []).filter(id => gone.indexOf(id) < 0);
            SettingsData.updateDockConfig(d.id, { "widgets": widgets, "order": order, "launcherEnabled": true });
        }
        return dockState();
    }

    // The settings page asks through global vars
    Connections {
        target: PluginService
        function onGlobalVarChanged(changedId, varName) {
            if (changedId === root.webAppsPlugin && varName === "scan") {
                root.useWebApps(PluginService.getGlobalVar(changedId, varName, []));
                return;
            }
            if (changedId !== root.pid)
                return;
            const v = PluginService.getGlobalVar(root.pid, varName, null);
            if (v === null)
                return;
            if (varName === "dockRequest") {
                if (v.which === "oni")
                    root.useOurDock();
                else if (v.which === "dms")
                    root.useDmsDock();
                root.publish();
            } else if (varName === "clearHistory") {
                root.clearHistory();
            }
        }
    }

    function publish() {
        PluginService.setGlobalVar(pid, "status", {
            "dock": dockState(),
            "open": isOpen
        });
    }

    Connections {
        target: SettingsData
        function onDockConfigsChanged() {
            root.publish();
        }
    }

    // ── IPC: dms ipc call oniLauncher <function> ──
    // Every answer that means "ours handled it" starts with ONI_LAUNCHER_OK;
    // oni-launcher opens DMS's launcher on anything else.
    IpcHandler {
        target: "oniLauncher"

        function toggle(): string {
            if (!root.cfg.takeOver)
                return "OFF";
            root.toggle("");
            return "ONI_LAUNCHER_OK";
        }

        function open(): string {
            if (!root.cfg.takeOver)
                return "OFF";
            root.open("");
            return "ONI_LAUNCHER_OK";
        }

        function close(): string {
            root.close();
            return "ONI_LAUNCHER_OK";
        }

        // Open with text already typed, like ":" for emoji or ">" for a command
        function toggleQuery(query: string): string {
            if (!root.cfg.takeOver)
                return "OFF";
            root.toggle(query);
            return "ONI_LAUNCHER_OK";
        }

        function openQuery(query: string): string {
            if (!root.cfg.takeOver)
                return "OFF";
            root.open(query);
            return "ONI_LAUNCHER_OK";
        }

        // run, calc or web: works even when that part has no trigger
        function toggleMode(mode: string): string {
            if (!root.cfg.takeOver)
                return "OFF";
            if (mode === "run" && !root.cfg.runOn || mode === "calc" && !root.cfg.calcOn || mode === "web" && !root.cfg.webOn) {
                root.toggle("");
                return "ONI_LAUNCHER_OK";
            }
            if (root.isOpen)
                root.close();
            else
                root.openMode(mode);
            return "ONI_LAUNCHER_OK";
        }

        function status(): string {
            return JSON.stringify({
                "takeOver": root.cfg.takeOver,
                "open": root.isOpen,
                "mode": model.mode ? model.mode.kind + ":" + model.mode.id : "",
                "dock": root.dockState(),
                "webSearch": root.cfg.webOn,
                "webEngine": root.cfg.webEngine
            });
        }

        // dms ipc call oniLauncher dock oni|dms   (ujust launcher oni|dms)
        function dock(which: string): string {
            if (which === "oni")
                return "ONI_LAUNCHER_OK dock " + root.useOurDock();
            if (which === "dms")
                return "ONI_LAUNCHER_OK dock " + root.useDmsDock();
            return "dock: oni or dms";
        }
    }

    Component.onCompleted: {
        loadHistory();
        scanWebApps();
        publish();
    }

    // Switched off in Settings → Plugins: give the dock DMS's launcher button back,
    // so the dock is never left without one. Not on logout or a shell restart.
    Component.onDestruction: {
        try {
            if (SettingsData.getPluginSetting(pid, "enabled", true) === false && dockState() !== "dms")
                useDmsDock();
        } catch (e) {}
    }
}
