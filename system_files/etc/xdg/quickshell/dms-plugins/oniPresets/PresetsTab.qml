import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash

// Presets: a dash tab (also "Presets" in the launcher). Keys, touchpad gestures and
// scrolling like Windows, Mac or GNOME, each on its own, or back to Oni Blue's
// defaults. Every change runs /usr/libexec/oni-blue/presets, which goes through DMS's
// own ways in (dms keybinds, DMS's settings IPC, the Gestures plugin's IPC). DMS itself
// is not changed. Picking a style only changes a draft, shown as a preview; nothing
// changes until the person presses Save (owner, 2026-11-30). Leaving the tab drops it.
// Text: English is the source; translations/<lang>.json, or DMS's own words.
DashTabComponent {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    readonly property string helper: "/usr/libexec/oni-blue/presets"
    readonly property var styleIds: ["windows", "mac", "gnome", "default"]

    property var st: null
    property bool failed: false
    property var queue: []
    property string message: ""
    property bool messageBad: false
    property var kept: []
    property string updateResult: ""
    property bool checking: false
    property bool saving: false

    // What's in use now (from the helper), and what's picked but not saved yet
    readonly property var cur: st ? st.state : ({
            keys: "default",
            gestures: "default",
            scroll: "default",
            cmdCopy: false,
            swapAltWin: false,
            buttonsLeft: false
        })
    property var draft: null
    readonly property var view: draft || cur
    readonly property bool dirty: draft !== null && (draft.all === true || !sameChoice(draft, cur))
    readonly property bool busy: proc.running || queue.length > 0
    readonly property bool gesturesOn: PluginService.isPluginLoaded("oniGestures")

    implicitHeight: Math.max(DashMetrics.tabMinHeight, column.implicitHeight + Theme.spacingL * 2 + (saveBar.shown ? saveBar.height + Theme.spacingL : 0))

    function t(s) {
        return I18n.trFor("oniPresets", s);
    }

    onLiveChanged: {
        if (live) {
            refresh();
        } else {
            // Leaving the tab drops what wasn't saved
            draft = null;
            message = "";
        }
    }
    Component.onCompleted: refresh()

    function refresh() {
        run(["status", "--json"], "status");
    }

    // One command at a time, in order
    function run(args, kind) {
        queue = queue.concat([{
                args: args,
                kind: kind
            }]);
        next();
    }

    function next() {
        if (proc.running || queue.length === 0)
            return;
        const job = queue[0];
        queue = queue.slice(1);
        proc.kind = job.kind;
        proc.command = [helper].concat(job.args);
        proc.running = true;
    }

    // ── The draft: picks are a preview until Save ──

    // "Use ⌘ in apps" and "⌘ next to the space bar" only count with Mac keys
    function cmdOf(c) {
        return c.keys === "mac" && c.cmdCopy === true;
    }

    // Read live from DMS's keyboardOptions. Leaving Mac keys turns it off.
    function swapOf(c) {
        return c.keys === "mac" && c.swapAltWin === true;
    }

    function sameChoice(a, b) {
        return a.keys === b.keys && a.gestures === b.gestures && a.scroll === b.scroll && cmdOf(a) === cmdOf(b) && swapOf(a) === swapOf(b) && !!a.buttonsLeft === !!b.buttonsLeft;
    }

    function choiceOf(c) {
        return {
            keys: c.keys,
            gestures: c.gestures,
            scroll: c.scroll,
            cmdCopy: cmdOf(c),
            swapAltWin: c.swapAltWin === true,
            buttonsLeft: c.buttonsLeft === true,
            all: c.all === true
        };
    }

    // part: keys, gestures, scroll, cmd, swap or buttons
    function pick(part, value) {
        const d = choiceOf(view);
        if (part === "cmd") {
            d.cmdCopy = value;
        } else if (part === "swap") {
            d.swapAltWin = value;
        } else if (part === "buttons") {
            d.buttonsLeft = value;
        } else {
            // Window buttons follow the keys: on the left with Mac, else on the right.
            // The switch below still flips them before Save.
            if (part === "keys" && d.keys !== value)
                d.buttonsLeft = value === "mac";
            // Picking the style in use again after newer presets came: Save applies them
            if (draft === null && cur[part] === value && updateResult === "updated")
                d.all = true;
            if (part === "keys" && d.keys !== value)
                d.cmdCopy = value === "mac" && cur.keys === "mac" ? cur.cmdCopy : false;
            d[part] = value;
        }
        message = "";
        draft = (!d.all && sameChoice(d, cur)) ? null : d;
    }

    // "Back to Oni Blue's defaults": a draft too, and Save sets every part again
    function pickDefaults() {
        message = "";
        draft = {
            keys: "default",
            gestures: "default",
            scroll: "default",
            cmdCopy: false,
            swapAltWin: false,
            buttonsLeft: false,
            all: true
        };
    }

    function cancel() {
        draft = null;
        message = "";
    }

    // One `presets apply` with every part that changed
    function save() {
        if (!dirty || busy)
            return;
        const d = draft, all = d.all === true;
        const args = ["apply"];
        for (const part of ["keys", "gestures", "scroll"])
            if (all || d[part] !== cur[part])
                args.push("--" + part, d[part]);
        if (all || cmdOf(d) !== cmdOf(cur))
            args.push("--cmd-copy", cmdOf(d) ? "on" : "off");
        // Only when it changes: the person may have set it in DMS Settings → Keyboard
        if (swapOf(d) !== swapOf(cur))
            args.push("--swap-alt-win", swapOf(d) ? "on" : "off");
        if (!!d.buttonsLeft !== !!cur.buttonsLeft)
            args.push("--buttons", d.buttonsLeft ? "left" : "right");
        message = "";
        saving = true;
        run(args, "apply");
        run(["status", "--json"], "status");
    }

    // What Save will change, in words
    function changes() {
        if (!draft)
            return "";
        const all = draft.all === true, out = [];
        if (all || draft.keys !== cur.keys)
            out.push(t("Keyboard shortcuts") + ": " + styleName(draft.keys));
        if (all || draft.gestures !== cur.gestures)
            out.push(t("Touchpad gestures") + ": " + styleName(draft.gestures));
        if (all || draft.scroll !== cur.scroll)
            out.push(t("Scrolling") + ": " + styleName(draft.scroll));
        if (cmdOf(draft) !== cmdOf(cur))
            out.push(t("Use ⌘ in apps, like a Mac") + ": " + (cmdOf(draft) ? t("On") : t("Off")));
        if (swapOf(draft) !== swapOf(cur))
            out.push(t("Put ⌘ next to the space bar") + ": " + (swapOf(draft) ? t("On") : t("Off")));
        if (!!draft.buttonsLeft !== !!cur.buttonsLeft)
            out.push(t("Window buttons") + ": " + (draft.buttonsLeft ? t("On the left") : t("On the right")));
        return out.join("  ·  ");
    }

    function handle(kind, text, code) {
        let res = null;
        try {
            res = JSON.parse(text);
        } catch (e) {
            res = null;
        }
        if (kind === "status") {
            if (res) {
                st = res;
                failed = false;
            } else {
                failed = true;
            }
            return;
        }
        if (kind === "update") {
            checking = false;
            updateResult = res ? res.result : "failed";
            if (updateResult === "updated")
                refresh();
            return;
        }
        // apply: what's in use now comes back with the answer, so the draft can go
        saving = false;
        if (res && res.state && st)
            st = Object.assign({}, st, {
                state: res.state
            });
        draft = null;
        if (!res) {
            message = t("Something went wrong. Try again.");
            messageBad = true;
            return;
        }
        kept = res.kept || [];
        if (res.keys === "custom_lines") {
            message = t("Your shortcuts file has Lua lines of your own, which DMS would remove, so shortcuts were not changed. Change them in DMS Settings → Keybinds.");
            messageBad = true;
        } else if (res.gestures === "plugin_off") {
            message = t("Turn on Gestures in DMS Settings → Plugins first.");
            messageBad = true;
        } else if (!res.ok) {
            message = t("Something went wrong. Try again.");
            messageBad = true;
        } else {
            message = t("Saved. It works now.");
            messageBad = false;
        }
    }

    Process {
        id: proc
        property string kind: ""
        property string out: ""
        stdout: StdioCollector {
            onStreamFinished: proc.out = text
        }
        onExited: code => {
            root.handle(kind, out, code);
            out = "";
            root.next();
        }
    }

    // ── Words ──

    function styleName(id) {
        return id === "windows" ? t("Windows") : id === "mac" ? t("Mac") : id === "gnome" ? t("GNOME") : t("Default");
    }

    function actionName(id) {
        const names = {
            "launcher": t("Launcher"),
            "overview": t("Overview of desktops and windows"),
            "switchNext": t("Next app"),
            "switchPrev": t("Previous app"),
            "closeWindow": t("Close window"),
            "lock": t("Lock"),
            "taskManager": t("Task manager"),
            "emoji": t("Emoji"),
            "screenshotArea": t("Screenshot of an area"),
            "screenshotFull": t("Screenshot of the whole screen"),
            "screenshotWindow": t("Screenshot of a window"),
            "notifications": t("Notifications"),
            "quickSettings": t("Quick settings"),
            "clipboard": t("Clipboard history"),
            "settings": t("Settings"),
            "files": t("Files"),
            "terminal": t("Terminal"),
            "run": t("Run a command"),
            "powerMenu": t("Power menu"),
            "showDesktop": t("Show the desktop (again: back)"),
            "desktopPrev": t("Previous desktop"),
            "desktopNext": t("Next desktop"),
            "fullscreen": t("Full screen"),
            "maximize": t("Maximize"),
            "wallpaper": t("Wallpapers"),
            "nextLayout": t("Next keyboard layout"),
            "moveDesktopPrev": t("Move window to the previous desktop"),
            "moveDesktopNext": t("Move window to the next desktop"),
            "zoomIn": t("Zoom in"),
            "zoomOut": t("Zoom out"),
            "zoomReset": t("Zoom back to normal"),
            "zoomToggle": t("Zoom on or off"),
            "shortcuts": t("Show keyboard shortcuts"),
            "displayMode": t("Display mode"),
            "browserPicker": t("Browser profile picker"),
            "colorPicker": t("Color picker"),
            "float": t("Float window"),
            "toggleSplit": t("Toggle split direction"),
            "snapLeft": t("Snap window left"),
            "snapRight": t("Snap window right"),
            "restore": t("Restore window size"),
            "monitorLeft": t("Move window to the left monitor"),
            "monitorRight": t("Move window to the right monitor"),
            "calculator": t("Calculator"),
            "mediaStop": t("Stop playing"),
            "kbdLightUp": t("Keyboard light brighter"),
            "kbdLightDown": t("Keyboard light dimmer"),
            "none": t("Nothing")
        };
        const m = /^(desktop|moveToDesktop)(\d)$/.exec(id);
        if (m)
            return (m[1] === "desktop" ? t("Desktop %1") : t("Move window to desktop %1")).arg(m[2]);
        return names[id] || id;
    }

    readonly property var gestureKeys: ["swipe3h", "swipe3up", "swipe3down", "swipe4h", "swipe4up", "swipe4down", "pinchIn", "pinchOut"]

    function gestureName(k) {
        const names = {
            "swipe3h": t("Three fingers left or right"),
            "swipe3up": t("Three fingers up"),
            "swipe3down": t("Three fingers down"),
            "swipe4h": t("Four fingers left or right"),
            "swipe4up": t("Four fingers up"),
            "swipe4down": t("Four fingers down"),
            "pinchIn": t("Pinch in with thumb and three fingers"),
            "pinchOut": t("Spread out with thumb and three fingers")
        };
        return names[k] || k;
    }

    function gestureValue(v) {
        const names = {
            "desktops": t("Switch desktops"),
            "switchApps": t("Switch apps"),
            "overview": t("Overview of desktops and windows"),
            "closeOverview": t("Close the overview"),
            "launcher": t("All apps"),
            "desktop": t("Show an empty desktop"),
            "fullscreen": t("Full screen"),
            "off": t("Off")
        };
        return names[v] || v;
    }

    // "SUPER + SHIFT + 3" as keycaps, with the Super key named as each style knows it:
    // ⌘ (and ⌥ ⇧) for Mac, Win for Windows, Super for GNOME and Oni Blue's own
    function keyParts(key, style) {
        const mac = style === "mac";
        const sup = mac ? "⌘" : style === "windows" ? "Win" : "Super";
        const parts = String(key).split("+").map(p => p.trim());
        if (parts.length === 2 && parts[0] === "SUPER" && /^Super_[LR]$/.test(parts[1]))
            return [t("Tap %1").arg(sup)];
        // Hyprland's key names (any case) as printed on the key
        const words = {
            "super": sup,
            "ctrl": mac ? "⌃" : "Ctrl",
            "control": mac ? "⌃" : "Ctrl",
            "alt": mac ? "⌥" : "Alt",
            "shift": mac ? "⇧" : "Shift",
            "tab": "Tab",
            "space": "Space",
            "escape": "Esc",
            "return": mac ? "↩" : "Enter",
            "backspace": mac ? "⌫" : "Backspace",
            "delete": mac ? "⌦" : "Delete",
            "print": "Print Screen",
            "page_up": "Page Up",
            "page_down": "Page Down",
            "home": "Home",
            "end": "End",
            "up": "↑",
            "down": "↓",
            "left": "←",
            "right": "→",
            "semicolon": ";",
            "bracketleft": "[",
            "bracketright": "]",
            "equal": "=",
            "minus": "-",
            "grave": "`",
            "slash": "/",
            "backslash": "\\",
            "comma": ",",
            "period": ".",
            "apostrophe": "'"
        };
        return parts.map(p => {
            const w = words[p.toLowerCase()];
            if (w)
                return w;
            const x = p.replace(/^XF86/, "");
            return x.length === 1 ? x.toUpperCase() : x;
        });
    }

    function styleData(id) {
        return (st && st.styles && st.styles[id]) ? st.styles[id] : null;
    }

    function gesturesOf(id) {
        const d = st ? Object.assign({}, st.defaults.gestures) : {};
        const s = styleData(id);
        if (s && s.gestures)
            Object.assign(d, s.gestures);
        return d;
    }

    function scrollOf(id) {
        const d = st ? Object.assign({}, st.defaults.scroll) : {
            touchpad: false,
            mouse: false
        };
        const s = styleData(id);
        if (s && s.scroll)
            Object.assign(d, s.scroll);
        return d;
    }

    // ── Icons: Phosphor Duotone (soft fill at 0.2, then the outline), the same way as
    // the installer and the browser picker. Code points: phosphor-icons/web v2.1.2,
    // src/duotone/style.css (:before = fill, :after = outline). Without the font, DMS's
    // Material icon stands in.

    FontLoader {
        id: duoFont
        source: "file:///usr/share/fonts/phosphor/Phosphor-Duotone.ttf"
    }
    readonly property bool hasDuo: duoFont.status === FontLoader.Ready
    readonly property var duo: ({
            "app-window": ["", "", "web_asset"],
            "apple-logo": ["", "", "laptop_mac"],
            "arrow-counter-clockwise": ["", "", "restart_alt"],
            "arrow-down": ["", "", "south"],
            "arrow-up": ["", "", "north"],
            "arrows-in-simple": ["", "", "pinch"],
            "arrows-out-simple": ["", "", "open_in_full"],
            "check-circle": ["", "", "check_circle"],
            "cloud-arrow-down": ["", "", "cloud_download"],
            "command": ["", "", "keyboard_command_key"],
            "footprints": ["", "", "footprint"],
            "hand-pointing": ["", "", "touch_app"],
            "hand-swipe-right": ["", "", "swipe"],
            "keyboard": ["", "", "keyboard"],
            "pencil-simple": ["\ue3b4", "\ue3b5", "edit"],
            "mouse-scroll": ["", "", "mouse"],
            "shield-check": ["", "", "shield"],
            "sliders-horizontal": ["", "", "tune"],
            "sparkle": ["", "", "auto_awesome"],
            "warning-circle": ["", "", "error"],
            "windows-logo": ["", "", "window"]
        })
    readonly property var styleIcons: ({
            "windows": "windows-logo",
            "mac": "apple-logo",
            "gnome": "footprints",
            "default": "sparkle"
        })
    readonly property var gestureIcons: ({
            "swipe3h": "hand-swipe-right",
            "swipe4h": "hand-swipe-right",
            "swipe3up": "arrow-up",
            "swipe4up": "arrow-up",
            "swipe3down": "arrow-down",
            "swipe4down": "arrow-down",
            "pinchIn": "arrows-in-simple",
            "pinchOut": "arrows-out-simple"
        })

    component Icon: Item {
        id: ic
        property string name: ""
        property color color: Theme.primary
        property int size: 20
        readonly property var glyphs: root.duo[name] || null
        width: size
        height: size
        implicitWidth: size
        implicitHeight: size
        Text {
            anchors.centerIn: parent
            visible: root.hasDuo
            text: ic.glyphs ? ic.glyphs[0] : ""
            font.family: duoFont.name
            font.pixelSize: ic.size
            color: ic.color
            opacity: 0.2
        }
        Text {
            anchors.centerIn: parent
            visible: root.hasDuo
            text: ic.glyphs ? ic.glyphs[1] : ""
            font.family: duoFont.name
            font.pixelSize: ic.size
            color: ic.color
        }
        DIcon {
            anchors.centerIn: parent
            visible: !root.hasDuo && ic.glyphs !== null
            name: ic.glyphs ? ic.glyphs[2] : ""
            size: ic.size
            color: ic.color
        }
    }

    // An icon in a soft round badge, tinted
    component Badge: Rectangle {
        id: bd
        property string icon: ""
        property color tint: Theme.primary
        property int size: 40
        width: size
        height: size
        radius: size / 2
        color: Qt.rgba(tint.r, tint.g, tint.b, 0.14)
        border.color: Qt.rgba(tint.r, tint.g, tint.b, 0.35)
        border.width: 1
        Behavior on color {
            ColorAnimation {
                duration: 160
            }
        }
        Icon {
            anchors.centerIn: parent
            name: bd.icon
            color: bd.tint
            size: Math.round(bd.size * 0.52)
        }
    }

    // ── Pieces ──

    component Card: Rectangle {
        default property alias content: inner.data
        width: parent ? parent.width : 0
        height: inner.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainer

        Column {
            id: inner
            x: Theme.spacingL
            y: Theme.spacingL
            width: parent.width - Theme.spacingL * 2
            spacing: Theme.spacingM
        }
    }

    // A card's title: its icon in a soft circle, the words, and what's picked now
    component CardHead: Item {
        id: ch
        property string icon
        property string text
        property string picked: ""
        width: parent ? parent.width : 0
        height: 40
        Badge {
            id: chBadge
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            icon: ch.icon
        }
        StyledText {
            anchors.left: chBadge.right
            anchors.leftMargin: Theme.spacingM
            anchors.right: chPicked.left
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: ch.text
            color: Theme.surfaceText
            font.pixelSize: Theme.fontSizeLarge
            font.weight: 600
        }
        Rectangle {
            id: chPicked
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: ch.picked !== ""
            width: visible ? pickedRow.implicitWidth + Theme.spacingM * 2 : 0
            height: 28
            radius: height / 2
            color: Theme.primaryContainer
            Row {
                id: pickedRow
                anchors.centerIn: parent
                spacing: Theme.spacingXS
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.styleIcons[ch.picked] || ""
                    color: Theme.onPrimaryContainer
                    size: 16
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.styleName(ch.picked)
                    color: Theme.onPrimaryContainer
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: 600
                }
            }
        }
    }

    component Note: StyledText {
        width: parent ? parent.width : implicitWidth
        wrapMode: Text.WordWrap
        color: Theme.surfaceTextMedium
        font.pixelSize: Theme.fontSizeSmall
    }

    // Four tiles: Windows, Mac, GNOME, Default. The picked one is filled: ticked when
    // it's in use, a pencil while it isn't saved yet. Then the one in use says so.
    component StylePicker: Row {
        id: sp
        property string part
        property string current
        property string applied
        property bool allowed: true
        readonly property bool usable: allowed && !root.busy && root.st !== null
        width: parent ? parent.width : 0
        spacing: Theme.spacingS
        opacity: usable ? 1 : 0.55

        Repeater {
            model: root.styleIds
            delegate: Rectangle {
                id: tile
                required property string modelData
                readonly property bool on: sp.current === modelData
                readonly property bool inUse: sp.applied === modelData
                readonly property bool unsaved: on && (!inUse || (root.draft !== null && root.draft.all === true))
                width: (sp.width - sp.spacing * 3) / 4
                height: 96
                radius: Theme.cornerRadiusL
                color: on ? Theme.primaryContainer : (tileMouse.containsMouse && sp.usable ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
                border.width: on ? 2 : 1
                border.color: on ? Theme.primary : Theme.outlineVariant
                Behavior on color {
                    ColorAnimation {
                        duration: 140
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: Theme.spacingXS
                    Badge {
                        anchors.horizontalCenter: parent.horizontalCenter
                        size: 38
                        icon: root.styleIcons[tile.modelData]
                        tint: tile.on ? Theme.primary : Theme.surfaceTextMedium
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.styleName(tile.modelData)
                        color: tile.on ? Theme.onPrimaryContainer : Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: tile.on ? 700 : 500
                    }
                    // The style in use, while another one is picked
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: tile.inUse && !tile.on
                        width: inUseText.implicitWidth + Theme.spacingS * 2
                        height: inUseText.implicitHeight + 2
                        radius: height / 2
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.outline
                        StyledText {
                            id: inUseText
                            anchors.centerIn: parent
                            text: root.t("In use")
                            color: Theme.surfaceTextMedium
                            font.pixelSize: Theme.fontSizeSmall - 2
                            font.weight: 600
                        }
                    }
                }
                Icon {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Theme.spacingXS + 2
                    visible: tile.on
                    name: tile.unsaved ? "pencil-simple" : "check-circle"
                    color: Theme.primary
                    size: 18
                }
                MouseArea {
                    id: tileMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: sp.usable
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pick(sp.part, tile.modelData)
                }
                Accessible.role: Accessible.RadioButton
                Accessible.name: root.styleName(modelData)
                Accessible.description: unsaved ? root.t("Unsaved changes") : (inUse ? root.t("In use") : "")
                Accessible.checked: on
            }
        }
    }

    component Keycap: Rectangle {
        property string text
        width: Math.max(height, capText.implicitWidth + Theme.spacingS * 2)
        height: capText.implicitHeight + Theme.spacingXS * 2 + 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHighest
        border.width: 1
        border.color: Theme.outlineVariant
        // A key's bottom edge
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 1
            height: 2
            radius: 1
            color: Theme.outlineVariant
            opacity: 0.6
        }
        StyledText {
            id: capText
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            text: parent.text
            color: Theme.surfaceText
            font.pixelSize: Theme.fontSizeSmall
            font.weight: 600
        }
    }

    // One row: what you press (keycaps) or do (an icon and words), then what it does
    component Row2: Rectangle {
        id: row2
        property var caps: []
        property string icon: ""
        property string what: ""
        property string does: ""
        // A sentence, not a name: it fills the row after the keycaps and reads from the start
        property bool wide: false
        width: parent ? parent.width : 0
        height: Math.max(left.height, whatRow.height, right.implicitHeight) + Theme.spacingS * 2
        radius: Theme.cornerRadius
        color: Qt.rgba(Theme.surfaceText.r, Theme.surfaceText.g, Theme.surfaceText.b, 0.03)

        Row {
            id: left
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS
            visible: row2.caps.length > 0
            Repeater {
                model: row2.caps
                delegate: Keycap {
                    required property var modelData
                    text: modelData
                }
            }
        }
        Row {
            id: whatRow
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * 0.55 - Theme.spacingM
            spacing: Theme.spacingS
            visible: row2.caps.length === 0
            Badge {
                anchors.verticalCenter: parent.verticalCenter
                visible: row2.icon !== ""
                size: 30
                icon: row2.icon
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - (row2.icon !== "" ? 30 + parent.spacing : 0)
                wrapMode: Text.WordWrap
                text: row2.what
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeMedium
            }
        }
        StyledText {
            id: right
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            width: row2.wide ? parent.width - left.width - Theme.spacingS * 2 - Theme.spacingM : parent.width * 0.45 - Theme.spacingM
            horizontalAlignment: row2.wide ? Text.AlignLeft : Text.AlignRight
            wrapMode: Text.WordWrap
            text: row2.does
            color: Theme.surfaceTextMedium
            font.pixelSize: Theme.fontSizeMedium
        }
    }

    Flickable {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: saveBar.shown ? saveBar.top : parent.bottom
        anchors.margins: Theme.spacingL
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: Math.min(parent.width, 720)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingL

            // ── Header ──
            Item {
                width: parent.width
                height: Math.max(headBadge.height, headText.implicitHeight)
                Badge {
                    id: headBadge
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    size: 56
                    icon: "sliders-horizontal"
                }
                Column {
                    id: headText
                    anchors.left: headBadge.right
                    anchors.leftMargin: Theme.spacingL
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingXS
                    StyledText {
                        text: root.t("Your Style")
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeXXLarge
                        font.weight: 600
                    }
                    Note {
                        text: root.t("Make shortcuts, touchpad gestures and scrolling work like the computer you know. Pick each one on its own and change it any time.")
                        font.pixelSize: Theme.fontSizeMedium
                    }
                }
            }

            // ── What just happened ──
            Rectangle {
                id: banner
                readonly property bool bad: (root.failed || root.messageBad) && !root.saving
                width: parent.width
                visible: (root.message !== "" || root.failed || root.saving) && !root.dirty
                height: visible ? Math.max(msgCol.implicitHeight, 32) + Theme.spacingM * 2 : 0
                radius: Theme.cornerRadiusL
                color: bad ? Theme.errorContainer : Theme.primaryContainer

                Icon {
                    id: msgIcon
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spacingL
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.saving
                    name: banner.bad ? "warning-circle" : "check-circle"
                    color: banner.bad ? Theme.error : Theme.onPrimaryContainer
                    size: 26
                }
                Column {
                    id: msgCol
                    anchors.left: msgIcon.right
                    anchors.leftMargin: Theme.spacingM
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingL
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingXS
                    StyledText {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: root.saving ? root.t("Applying…") : (root.failed ? root.t("Something went wrong. Try again.") : root.message)
                        color: banner.bad ? Theme.surfaceText : Theme.onPrimaryContainer
                        font.pixelSize: Theme.fontSizeMedium
                    }
                    StyledText {
                        width: parent.width
                        visible: !root.saving && root.kept.length > 0
                        wrapMode: Text.WordWrap
                        text: root.t("Kept the shortcuts you set yourself: %1").arg(root.kept.map(k => root.keyParts(k, "").join("+")).join(", "))
                        color: Theme.onPrimaryContainer
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }
            }

            // ── Keyboard shortcuts ──
            Card {
                id: keysCard
                readonly property string sel: root.view.keys
                readonly property var data: root.styleData(sel)
                readonly property bool mac: sel === "mac"
                readonly property bool hasKeys: !!data && data.keys.length > 0

                CardHead {
                    icon: "keyboard"
                    text: root.t("Keyboard shortcuts")
                }
                StylePicker {
                    part: "keys"
                    current: keysCard.sel
                    applied: root.cur.keys
                }
                Note {
                    visible: !keysCard.hasKeys
                    text: root.t("Oni Blue's own shortcuts: the Windows ones, plus a few extras. Super+/ shows them all.")
                    font.pixelSize: Theme.fontSizeMedium
                }
                Note {
                    visible: keysCard.hasKeys
                    text: keysCard.sel === "windows" ? root.t("Oni Blue already works like Windows: tap Win, Alt+Tab, Win+Tab, Win+Shift+S and more. Windows keys add these. All others stay as they are.") : root.t("These shortcuts change. All others stay as they are.")
                }
                Column {
                    width: parent.width
                    spacing: Theme.spacingXS
                    visible: keysCard.hasKeys
                    Repeater {
                        model: keysCard.data ? keysCard.data.keys : []
                        delegate: Row2 {
                            required property var modelData
                            caps: root.keyParts(modelData.key, keysCard.sel)
                            does: root.actionName(modelData.action)
                        }
                    }
                }
                // ⌘ for copy and paste: Mac only
                Rectangle {
                    width: parent.width
                    visible: keysCard.mac
                    height: visible ? cmdCol.implicitHeight + Theme.spacingM * 2 : 0
                    radius: Theme.cornerRadiusL
                    color: root.cmdOf(root.view) ? Theme.primaryContainer : Theme.surfaceContainerHigh
                    Behavior on color {
                        ColorAnimation {
                            duration: 160
                        }
                    }
                    Badge {
                        id: cmdBadge
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingM
                        anchors.top: parent.top
                        anchors.topMargin: Theme.spacingM
                        size: 44
                        icon: "command"
                    }
                    Column {
                        id: cmdCol
                        anchors.left: cmdBadge.right
                        anchors.leftMargin: Theme.spacingM
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingM
                        anchors.top: parent.top
                        anchors.topMargin: Theme.spacingM
                        spacing: Theme.spacingXS
                        DToggle {
                            width: parent.width
                            enabled: !root.busy
                            checked: root.cmdOf(root.view)
                            text: root.t("Use ⌘ in apps, like a Mac")
                            description: root.t("⌘ with a letter, a number or a sign goes to the app as Ctrl: ⌘C copies, ⌘V pastes, ⌘Z undoes. Terminals get Ctrl+Shift, so ⌘C copies there too.")
                            onToggled: on => root.pick("cmd", on)
                        }
                        // What the switch does, in groups (each key is in DMS Settings → Keybinds)
                        Column {
                            width: parent.width
                            spacing: Theme.spacingXS
                            Repeater {
                                model: [
                                    { caps: ["⌘", "⇧", "Z"], does: root.t("With ⇧, as Ctrl+Shift: ⌘⇧Z redoes, ⌘⇧T opens the closed tab again.") },
                                    { caps: ["⌥", "←"], does: root.t("Text: ⌘← and ⌘→ go to the start or end of the line, ⌥← and ⌥→ by word, ⌘↑ and ⌘↓ to the top or bottom. ⌥⌫ deletes a word.") },
                                    { caps: ["⌘", "["], does: root.t("Browsers: ⌘[ and ⌘] go back and forward, ⌘Y shows history. Terminals: ⌘K clears.") },
                                    { caps: ["⌃", "⌘", "V"], does: root.t("Oni Blue's own keys move to ⌃⌘: ⌃⌘V clipboard history, ⌃⌘A quick settings, ⌃⌘N notifications, ⌃⌘, Settings.") },
                                    { caps: ["⌃", "→"], does: root.t("Desktops: ⌃← and ⌃→, or ⌃1 to ⌃9. ⌃⇧1 to ⌃⇧9 moves the window there.") }
                                ]
                                delegate: Row2 {
                                    required property var modelData
                                    caps: modelData.caps
                                    does: modelData.does
                                    wide: true
                                    opacity: root.cmdOf(root.view) ? 1 : 0.6
                                }
                            }
                        }
                        Note {
                            text: root.t("⌘-click can't open a link in a new tab. Use a middle click.")
                        }
                        Note {
                            text: root.t("On a Mac keyboard, ⌘ is the Command key. On other keyboards, it's the key with the Windows logo.")
                        }
                        DToggle {
                            width: parent.width
                            enabled: !root.busy
                            checked: root.swapOf(root.view)
                            text: root.t("Put ⌘ next to the space bar")
                            description: root.t("For PC keyboards: the Windows-logo key and Alt swap places, so ⌘ and ⌥ sit where they do on a Mac. It's an XKB option in DMS Settings → Keyboard.")
                            onToggled: on => root.pick("swap", on)
                        }
                    }
                }
                // Any style is a starting point: DMS's Keybinds page changes any shortcut
                Rectangle {
                    width: parent.width
                    height: Math.max(ownBadge.height, ownText.implicitHeight, ownButton.height) + Theme.spacingM * 2
                    radius: Theme.cornerRadiusL
                    color: Theme.surfaceContainerHigh
                    Badge {
                        id: ownBadge
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "pencil-simple"
                    }
                    StyledText {
                        id: ownText
                        anchors.left: ownBadge.right
                        anchors.leftMargin: Theme.spacingM
                        anchors.right: ownButton.left
                        anchors.rightMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.WordWrap
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall
                        text: root.t("Any style is just a starting point. Change any shortcut, or add your own, in DMS Settings → Keybinds.")
                    }
                    DButton {
                        id: ownButton
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "outlined"
                        text: root.t("Open Keybinds")
                        // As DMS's own dash tabs do (WeatherTab): close the dash, then Settings
                        onClicked: {
                            PopoutService.closeDankDash();
                            PopoutService.openSettingsWithTab("keybinds");
                        }
                    }
                }
            }

            // ── Touchpad gestures ──
            Card {
                id: gestCard
                readonly property string sel: root.view.gestures
                readonly property var values: root.gesturesOf(sel)

                CardHead {
                    icon: "hand-swipe-right"
                    text: root.t("Touchpad gestures")
                }
                Note {
                    visible: !root.gesturesOn
                    text: root.t("Turn on Gestures in DMS Settings → Plugins first.")
                    font.pixelSize: Theme.fontSizeMedium
                }
                StylePicker {
                    part: "gestures"
                    current: gestCard.sel
                    applied: root.cur.gestures
                    allowed: root.gesturesOn
                }
                Column {
                    width: parent.width
                    spacing: Theme.spacingXS
                    Repeater {
                        model: root.gestureKeys.filter(k => gestCard.values[k] && gestCard.values[k] !== "off")
                        delegate: Row2 {
                            required property var modelData
                            icon: root.gestureIcons[modelData] || ""
                            what: root.gestureName(modelData)
                            does: root.gestureValue(gestCard.values[modelData])
                        }
                    }
                }
                Note {
                    text: root.t("Fine-tune each gesture in DMS Settings → Plugins → Gestures.")
                }
            }

            // ── Scrolling ──
            Card {
                id: scrollCard
                readonly property string sel: root.view.scroll
                readonly property var values: root.scrollOf(sel)

                CardHead {
                    icon: "mouse-scroll"
                    text: root.t("Scrolling")
                }
                StylePicker {
                    part: "scroll"
                    current: scrollCard.sel
                    applied: root.cur.scroll
                }
                Column {
                    width: parent.width
                    spacing: Theme.spacingXS
                    Row2 {
                        icon: "hand-pointing"
                        what: root.t("Touchpad")
                        does: scrollCard.values.touchpad ? root.t("Natural") : root.t("Traditional")
                    }
                    Row2 {
                        icon: "mouse-scroll"
                        what: root.t("Mouse wheel")
                        does: scrollCard.values.mouse ? root.t("Natural") : root.t("Traditional")
                    }
                }
                Note {
                    text: root.t("Natural: the page moves with your fingers, like on a phone.")
                }
            }

            // ── Window buttons: our title bars and apps' own (hyprbars-toggle side) ──
            Card {
                CardHead {
                    icon: "app-window"
                    text: root.t("Window buttons")
                }
                DToggle {
                    width: parent.width
                    enabled: !root.busy
                    checked: root.view.buttonsLeft === true
                    text: root.t("Buttons on the left, like a Mac")
                    description: root.t("Close and maximize move to the left of title bars, in apps too. Picking Mac keys turns it on. DMS → Title bars has more.")
                    onToggled: on => root.pick("buttons", on)
                }
            }

            // ── Defaults, and newer presets ──
            Card {
                Item {
                    width: parent.width
                    height: Math.max(resetBadge.height, resetText.implicitHeight, resetButton.height)
                    Badge {
                        id: resetBadge
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "arrow-counter-clockwise"
                    }
                    StyledText {
                        id: resetText
                        anchors.left: resetBadge.right
                        anchors.leftMargin: Theme.spacingM
                        anchors.right: resetButton.left
                        anchors.rightMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.WordWrap
                        color: Theme.surfaceTextMedium
                        font.pixelSize: Theme.fontSizeSmall
                        text: root.t("Shortcuts, gestures and scrolling go back to how Oni Blue starts. Shortcuts you set yourself stay.")
                    }
                    DButton {
                        id: resetButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "outlined"
                        enabled: !root.busy
                        text: root.t("Back to Oni Blue's defaults")
                        onClicked: root.pickDefaults()
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.outlineVariant
                    opacity: 0.6
                }

                Item {
                    width: parent.width
                    height: Math.max(updateBadge.height, updateText.implicitHeight, updateButton.height)
                    Badge {
                        id: updateBadge
                        anchors.left: parent.left
                        anchors.top: parent.top
                        icon: "cloud-arrow-down"
                    }
                    Column {
                        id: updateText
                        anchors.left: updateBadge.right
                        anchors.leftMargin: Theme.spacingM
                        anchors.right: updateButton.left
                        anchors.rightMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS
                        // The privacy tag, as on every screen that reaches the internet
                        Row {
                            spacing: Theme.spacingS
                            Rectangle {
                                width: tagRow.implicitWidth + Theme.spacingS * 2
                                height: tagRow.implicitHeight + Theme.spacingXS
                                radius: height / 2
                                color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.4)
                                Row {
                                    id: tagRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "shield-check"
                                        size: 14
                                    }
                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.t("PRIVACY")
                                        color: Theme.primary
                                        font.pixelSize: Theme.fontSizeSmall - 1
                                        font.weight: 700
                                    }
                                }
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.st ? root.t("Your Style version %1").arg(root.st.version) : ""
                                color: Theme.surfaceTextMedium
                                font.pixelSize: Theme.fontSizeSmall
                            }
                        }
                        Note {
                            text: root.t("Downloads the newest presets from GitHub (github.com). GitHub sees your internet address, as any website does.")
                        }
                        Note {
                            visible: root.updateResult !== "" && !root.checking
                            color: root.updateResult === "updated" || root.updateResult === "current" ? Theme.primary : Theme.error
                            text: root.updateResult === "updated" ? root.t("Newer presets are ready. Pick a style again, then Save, to use them.") : root.updateResult === "current" ? root.t("You have the newest presets.") : root.updateResult === "invalid" ? root.t("The download was not a valid presets file, so it was not used.") : root.t("Could not reach GitHub. Try again later.")
                        }
                    }
                    DButton {
                        id: updateButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "tonal"
                        busy: root.checking
                        enabled: !root.busy && !root.checking
                        text: root.t("Check for newer presets")
                        onClicked: {
                            root.checking = true;
                            root.updateResult = "";
                            root.run(["update"], "update");
                        }
                    }
                }
            }
        }
    }
    // ── Not saved yet: Save or Cancel ──
    Rectangle {
        id: saveBar
        readonly property bool shown: root.dirty || root.saving
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Theme.spacingL
        visible: shown
        height: shown ? Math.max(barBadge.height, barText.implicitHeight, barButtons.height) + Theme.spacingM * 2 : 0
        radius: Theme.cornerRadiusL
        color: Theme.primaryContainer
        border.width: 1
        border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.5)
        opacity: shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 160
            }
        }

        Badge {
            id: barBadge
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            icon: "pencil-simple"
            tint: Theme.onPrimaryContainer
        }
        Column {
            id: barText
            anchors.left: barBadge.right
            anchors.leftMargin: Theme.spacingM
            anchors.right: barButtons.left
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            StyledText {
                width: parent.width
                elide: Text.ElideRight
                text: root.saving ? root.t("Applying…") : root.t("Unsaved changes")
                color: Theme.onPrimaryContainer
                font.pixelSize: Theme.fontSizeMedium
                font.weight: 700
            }
            StyledText {
                width: parent.width
                visible: !root.saving
                wrapMode: Text.WordWrap
                text: root.changes()
                color: Theme.onPrimaryContainer
                font.pixelSize: Theme.fontSizeSmall
            }
            StyledText {
                width: parent.width
                visible: !root.saving
                wrapMode: Text.WordWrap
                text: root.t("Not saved yet. Nothing changes until you press Save.")
                color: Theme.onPrimaryContainer
                opacity: 0.8
                font.pixelSize: Theme.fontSizeSmall
            }
        }
        Row {
            id: barButtons
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingS
            DButton {
                variant: "text"
                enabled: !root.busy
                text: root.t("Cancel")
                onClicked: root.cancel()
            }
            DButton {
                variant: "filled"
                iconName: "check"
                busy: root.saving
                enabled: !root.busy && root.dirty
                text: root.t("Save")
                onClicked: root.save()
            }
        }
    }
}
