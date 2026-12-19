import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Modals.DLauncherV2 as DmsLauncher

// Every call our launcher makes into DMS goes through this file (ONI-128).
// DMS is never changed: we run DMS's own launcher brain (DLauncherV2/Controller.qml)
// and read its results, so apps, files, settings search, clipboard, power, VPN, QR and
// every DMS launcher plugin work exactly as in DMS's launcher, with DMS's own data
// (frecency, hidden apps, app edits, triggers). Only the look and our extra parts
// (calculator, units, run, web search) are ours.
//
// When DMS updates, check the names used here against DMS's source:
// docs/MAINTAINING.md → Launcher.
Item {
    id: root

    property bool active: false
    signal executed

    readonly property alias controller: ctrl
    readonly property var sections: ctrl.sections
    readonly property var activePluginCategories: ctrl.activePluginCategories
    readonly property string activePluginCategory: ctrl.activePluginCategory
    readonly property bool searching: ctrl.isSearching || ctrl.isFileSearching

    DmsLauncher.Controller {
        id: ctrl
        active: root.active
        viewModeContext: "spotlight"
        onItemExecuted: root.executed()
    }

    // ── Sessions and queries ──
    function open(query, mode) {
        ctrl.openSession(query || "", !!query, mode || "apps", true);
    }

    function setQuery(query) {
        const q = query || "";
        if (q === "") {
            if (ctrl.searchMode !== "apps")
                ctrl.setMode("apps", false, undefined, true);
            if (ctrl.searchQuery !== "")
                ctrl.setSearchQuery("");
            return;
        }
        if (ctrl.searchMode === "apps") {
            if (ctrl.appCategory !== "")
                ctrl.appCategory = "";
            ctrl.setMode("all", false, undefined, true);
        }
        if (ctrl.searchQuery !== q)
            ctrl.setSearchQuery(q);
    }

    function setAppCategory(name) {
        if (ctrl.searchMode !== "apps")
            ctrl.setMode("apps", false, undefined, true);
        ctrl.setAppCategory(name);
    }

    function setPluginCategory(id) {
        ctrl.setActivePluginCategory(id);
    }

    // DMS fills its category cache on the first read; reading it inside a binding
    // would loop, so keep our own copy and refresh it when the apps change.
    property var _cats: []
    function refreshCategories() {
        _cats = AppSearchService.getAllCategories();
    }
    Component.onCompleted: refreshCategories()
    Connections {
        target: AppSearchService
        function onApplicationsChanged() {
            Qt.callLater(root.refreshCategories);
        }
    }
    // DMS's category names follow the language, which loads a moment after start
    Connections {
        target: I18n
        function onTranslationsChanged() {
            Qt.callLater(root.refreshCategories);
        }
    }

    function categories() {
        return _cats;
    }

    function allLabel() {
        return I18n.tr("All");
    }

    // ── Triggers: DMS's launcher plugins and built-ins ──
    // [{ trigger, kind: "dms", id, name, icon }]
    function triggers() {
        const out = [];
        const plugins = PluginService.getAllPluginTriggers() || {};
        for (const t in plugins) {
            if (t)
                out.push({ "trigger": t, "kind": "dms", "id": plugins[t] });
        }
        const builtIn = AppSearchService.getBuiltInLauncherTriggers() || {};
        for (const t in builtIn) {
            if (t)
                out.push({ "trigger": t, "kind": "dms", "id": builtIn[t], "builtIn": true });
        }
        return out;
    }

    function pluginMeta(id) {
        return ctrl.getPluginMetadata(id);
    }

    function viewModeFor(sectionId) {
        return ctrl.getSectionViewMode(sectionId);
    }

    // ── Running things ──
    function execute(item, newInstance) {
        ctrl.executeItem(item, true, !!newInstance);
    }

    function executeAction(item, action) {
        ctrl.executeAction(item, action);
    }

    function paste(item) {
        ctrl.selectedItem = item;
        ctrl.pasteSelected();
    }

    function canPaste(item) {
        if (!item)
            return false;
        if (item.type === "clipboard")
            return true;
        // Only look: DMS's getPluginPasteArgs calls the plugin's getPasteText, and some
        // plugins count that as a use (emoji recents). It runs on Shift+Enter only.
        const inst = item.pluginId ? PluginService.pluginInstances[item.pluginId] : null;
        return !!inst && (typeof inst.getPasteArgs === "function" || typeof inst.getPasteText === "function");
    }

    function pluginActions(item) {
        if (!item || item.type !== "plugin" || !item.pluginId)
            return [];
        const inst = PluginService.pluginInstances[item.pluginId];
        if (!inst || typeof inst.getContextMenuActions !== "function")
            return [];
        const list = inst.getContextMenuActions(item.data);
        return Array.isArray(list) ? list : [];
    }

    function runPluginAction(act) {
        const fn = typeof act === "function" ? act : act && act.action;
        if (typeof fn === "function")
            fn();
        if (act && act.closeLauncher)
            root.executed();
        else
            ctrl.performSearch();
    }

    // ── Apps: pin, hide, edit, uninstall (DMS's own data) ──
    function dockId(screen) {
        const c = SettingsData.dockConfigForAction(screen);
        return c ? c.id : "";
    }

    function appId(item) {
        if (!item || item.type !== "app")
            return "";
        if (item.isCore)
            return item.id || (item.data ? item.data.builtInPluginId : "") || "";
        return item.data ? (item.data.id || item.data.execString || "") : "";
    }

    function pins(screen) {
        const id = dockId(screen);
        return id ? SessionData.getDockPins(id) : [];
    }

    function isPinned(item, screen) {
        const a = appId(item);
        return !!a && pins(screen).indexOf(a) >= 0;
    }

    function togglePin(item, screen) {
        const id = dockId(screen);
        const a = appId(item);
        if (!id || !a || !SettingsData.getDockConfig(id))
            return;
        const list = SessionData.getDockPins(id);
        const pinned = list.indexOf(a) >= 0;
        if (!pinned)
            SettingsData.ensureDockApps(id);
        SessionData.setDockPins(id, pinned ? list.filter(x => x !== a) : list.concat([a]));
    }

    function hideApp(item) {
        const a = appId(item);
        if (!a)
            return;
        SessionData.hideApp(a);
        ctrl.performSearch();
    }

    function isRegularApp(item) {
        return !!item && item.type === "app" && !item.isCore && !!item.data;
    }

    function flatpakId(item) {
        if (!isRegularApp(item))
            return "";
        if (item.flatpakId)
            return item.flatpakId;
        return item.source === "flatpak" ? (item.data.id || "").replace(/\.desktop$/, "") : "";
    }

    function uninstall(item) {
        const f = flatpakId(item);
        if (!f)
            return;
        AppSearchService.requestUninstallFlatpak(appId(item), item.name || f, f);
    }

    function canLaunchOnDgpu(item) {
        return isRegularApp(item) && !!SessionService.nvidiaCommand;
    }

    function categoriesOf(item) {
        return item && item.data ? AppSearchService.getCategoriesForApp(item.data) : [];
    }

    // ── Power, terminal, opening things ──
    // DMS Settings → Launcher → Terminal, else $TERMINAL, else the default terminal
    // (DMS's own fallback, xterm, isn't installed)
    function terminal() {
        return SessionData.resolveTerminal() || "xdg-terminal-exec";
    }

    // "--": an answer like "-5" is text, not a flag for dms
    function copy(text) {
        if (text)
            Quickshell.execDetached([Proc.dmsBin, "cl", "copy", "--", String(text)]);
    }

    // Copy, then paste into the window that had focus (DMS's own paste helper)
    function pasteText(text) {
        if (!text)
            return;
        ClipboardService.pasteAfterCommand([Proc.dmsBin, "cl", "copy", "--", String(text)]);
    }

    // Its own unit: a browser it starts must not run inside DMS's protected one
    function openUrl(url) {
        Quickshell.execDetached(["/usr/libexec/oni-blue/launch", "xdg-open", url]);
    }

    // DMS Settings → Plugins → Oni Launcher (DMS's own page for this plugin)
    function openPluginSettings(pluginId) {
        PopoutService.openSettingsWithTab(SettingsTabs.pluginPrefix + pluginId);
    }

    function toast(text) {
        ToastService.showInfo(text);
    }
}
