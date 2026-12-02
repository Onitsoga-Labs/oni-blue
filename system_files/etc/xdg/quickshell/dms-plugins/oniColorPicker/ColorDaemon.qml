import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Common
import qs.Services
import qs.Modules.Plugins
import "ColorMath.js" as CM

// The heart of the Oni Blue color picker. One instance for the whole shell:
// it answers `dms ipc call oni-color-picker ...`, runs the screen picker,
// copies the color, keeps the recent colors and shows the result card.
// The bar widget and Control Center tile ask this daemon to do the work.
// DMS itself is not changed; this is an ordinary DMS plugin.
PluginComponent {
    id: root

    function t(s) {
        return I18n.trFor("oniColorPicker", s);
    }

    // ── Settings (DMS Settings → Plugins → Color picker) ──
    readonly property string defaultFormat: CM.validFormat(pluginData.format || "hex")
    readonly property bool lowercaseHex: pluginData.lowercaseHex === true
    readonly property bool autoCopy: pluginData.autoCopy !== false
    readonly property bool showCard: pluginData.showCard !== false
    readonly property string cardPosition: pluginData.cardPosition || "top"
    readonly property int cardSeconds: pluginData.cardSeconds > 0 ? pluginData.cardSeconds : 6
    readonly property string backend: pluginData.backend || "auto"
    readonly property int historySize: pluginData.historySize !== undefined && pluginData.historySize !== null ? Math.max(0, pluginData.historySize) : 12

    // ── State ──
    property string current: ""          // "#RRGGBB", the color on show
    property var recent: []              // newest first, "#RRGGBB"
    property bool picking: false
    readonly property var rgb: CM.fromHex(current)

    // ── The result card ──
    property bool cardShown: false       // the card window exists (loaded only while it shows)
    property bool cardOpen: false        // card showing (drives the animations)
    property string cardFormat: "hex"    // format the big line shows
    property bool cardCopied: false      // that text is on the clipboard
    property int copyFlash: 0            // bumps on every copy, for the check mark
    property var targetScreen: null

    Component.onCompleted: {
        const saved = PluginService.loadPluginState(pluginId, "recent", []);
        recent = Array.isArray(saved) ? saved.filter(h => CM.fromHex(h) !== null) : [];
        current = recent.length > 0 ? recent[0] : "";
        cardFormat = defaultFormat;
        publish();
    }

    // Other surfaces read these: the bar widget, the Control Center tile.
    function publish() {
        PluginService.setGlobalVar(pluginId, "current", current);
        PluginService.setGlobalVar(pluginId, "recent", recent);
        PluginService.setGlobalVar(pluginId, "picking", picking);
    }

    // The settings page can clear the list.
    Connections {
        target: PluginService
        function onPluginStateChanged(changedId) {
            if (changedId !== root.pluginId)
                return;
            const saved = PluginService.loadPluginState(root.pluginId, "recent", []);
            const list = Array.isArray(saved) ? saved : [];
            if (JSON.stringify(list) !== JSON.stringify(root.recent)) {
                root.recent = list;
                root.publish();
            }
        }
    }

    onHistorySizeChanged: {
        if (recent.length > historySize)
            saveRecent(recent.slice(0, historySize));
    }

    function saveRecent(list) {
        recent = list;
        PluginService.savePluginState(pluginId, "recent", list);
        publish();
    }

    function remember(hex) {
        if (historySize <= 0)
            return;
        saveRecent([hex].concat(recent.filter(h => h !== hex)).slice(0, historySize));
    }

    function forget(hex) {
        const c = CM.parse(hex);
        if (c)
            saveRecent(recent.filter(h => h !== CM.toHex(c, false)));
    }

    function clearRecent() {
        saveRecent([]);
    }

    // ── Clipboard ──
    function textOf(fmt) {
        return rgb ? CM.format(rgb, CM.validFormat(fmt || defaultFormat), lowercaseHex) : "";
    }

    function copy(fmt) {
        const text = textOf(fmt);
        if (!text)
            return "";
        Quickshell.execDetached([Proc.dmsBin, "cl", "copy", text]);
        cardFormat = CM.validFormat(fmt || defaultFormat);
        cardCopied = true;
        copyFlash++;
        if (cardOpen)
            hideTimer.restart();
        else
            ToastService.showInfo(t("Copied %1").arg(text));
        return text;
    }

    // Make a color the current one. From a pick it follows the settings;
    // from a click (a recent swatch, a shade, typed text) it always copies.
    // fmt: copy in this format instead of the default one.
    function use(color, fromPick, fmt) {
        const c = typeof color === "string" ? CM.parse(color) : color;
        if (!c)
            return false;
        const fmtId = fmt ? CM.validFormat(fmt) : defaultFormat;
        current = CM.toHex(c, false);
        remember(current);
        cardCopied = false;
        cardFormat = fmtId;
        publish();
        if (fromPick && showCard)
            openCard();
        if (!fromPick || autoCopy)
            copy(fmtId);
        else if (fromPick && !showCard)
            ToastService.showInfo(t("Picked %1").arg(textOf(defaultFormat)));
        return true;
    }

    // ── Picking from the screen ──
    // hyprpicker or DMS's own picker; both print the color as hex.
    readonly property string pickScript: [
        'b="$1"; dms="$2"',
        'have() { command -v "$1" >/dev/null 2>&1; }',
        'if [ "$b" = auto ]; then if have hyprpicker; then b=hyprpicker; else b=dms; fi; fi',
        'case "$b" in',
        '  hyprpicker) have hyprpicker || { echo "missing hyprpicker"; exit 127; }; exec hyprpicker --no-fancy --format=hex ;;',
        '  *) have "$dms" || { echo "missing dms"; exit 127; }; exec "$dms" color pick --json ;;',
        'esac'
    ].join("\n")

    function pick() {
        if (picking)
            return false;
        picking = true;
        publish();
        hideCard(true);
        PopoutService.closeControlCenter();
        pickDelay.restart();   // let our surfaces and popouts leave the screen first
        return true;
    }

    Timer {
        id: pickDelay
        interval: Math.max(220, Theme.shortDuration + 120)
        onTriggered: Proc.runCommand("oniColorPicker.pick", ["sh", "-c", root.pickScript, "oni-color-pick", root.backend, Proc.dmsBin], (out, code) => root.pickDone(out || "", code), 0, Proc.noTimeout, root)
    }

    function pickDone(out, code) {
        picking = false;
        publish();
        const m = out.match(/"hex"\s*:\s*"#?([0-9a-fA-F]{6})/) || out.match(/#([0-9a-fA-F]{6})/) || out.match(/\b([0-9a-fA-F]{6})\b/);
        if (m) {
            use("#" + m[1], true);
            return;
        }
        if (code === 127) {
            const tool = out.indexOf("hyprpicker") >= 0 ? "hyprpicker" : "dms";
            ToastService.showError(t("Can't pick a color"), t("%1 isn't installed. Choose another picker in the plugin settings.").arg(tool));
        }
        // Anything else: the pick was cancelled (Esc). Say nothing.
    }

    // ── The card ──
    function focusedScreen() {
        const m = Hyprland.focusedMonitor;
        const name = m ? m.name : "";
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) {
            if (list[i].name === name)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    function openCard() {
        if (!rgb)
            return false;
        unmapTimer.stop();
        targetScreen = focusedScreen();
        cardShown = true;
        cardOpen = true;
        hideTimer.restart();
        return true;
    }

    function hideCard(instant) {
        hideTimer.stop();
        cardOpen = false;
        if (instant) {
            unmapTimer.stop();
            cardShown = false;
        } else {
            unmapTimer.restart();
        }
    }

    Timer {
        id: hideTimer
        interval: root.cardSeconds * 1000
        running: root.cardOpen && !cardLoader.item?.hovered
        onTriggered: root.hideCard(false)
    }

    Timer {
        id: unmapTimer
        interval: 320
        onTriggered: root.cardShown = false
    }

    // The card's window exists only while a card shows
    LazyLoader {
        id: cardLoader
        active: root.cardShown && root.targetScreen !== null

        ColorCard {
            api: root
        }
    }

    // ── IPC: dms ipc call oni-color-picker <function> ──
    IpcHandler {
        target: "oni-color-picker"

        // Pick a color from the screen
        function pick(): string {
            return root.pick() ? "PICKING" : "BUSY";
        }

        // Same as pick, for binds written as "toggle"
        function toggle(): string {
            return root.pick() ? "PICKING" : "BUSY";
        }

        // Show the card for the current color again
        function show(): string {
            return root.openCard() ? "SHOWN" : "NO_COLOR";
        }

        function hide(): string {
            root.hideCard(false);
            return "HIDDEN";
        }

        // Copy the current color: hex, rgb, hsl, oklch, hsv, cmyk or hypr
        function copy(format: string): string {
            return root.copy(format) || "NO_COLOR";
        }

        // Print the current color without copying it
        function value(format: string): string {
            return root.textOf(format) || "NO_COLOR";
        }

        // Use a color you type: "#4f8df5", "rgb(79 141 245)", "tomato"...
        function use(color: string): string {
            return root.use(color, false) ? root.current : "INVALID_COLOR";
        }

        function recent(): string {
            return root.recent.join("\n");
        }
    }
}
