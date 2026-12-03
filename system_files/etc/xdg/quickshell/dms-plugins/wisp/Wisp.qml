import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

// Wisp: a small glowing note when a shortcut opens something, so a slow app
// (a big browser on an older laptop) never looks like a missed key press. It says
// "Opening <app>" and nothing else, then fades out as soon as the window shows up.
// Its words never change while it's on screen (owner, 2026-11-29: changing text
// is hard on the eye). A second shortcut fades the words over and eases the width.
//
// Hyprland tells us about the key press: /usr/share/oni-blue/hypr/general.lua
// wraps exec shortcuts so each press writes one line to $XDG_RUNTIME_DIR/oni-wisp:
//   <count>\t<keys>\t<description>\t<command>
// DMS itself is not changed; this is an ordinary DMS plugin.
PluginComponent {
    id: root

    // ── Settings (DMS Settings → Plugins → Wisp) ──
    readonly property string position: pluginData.position || "top"
    readonly property string scope: pluginData.scope || "apps"
    readonly property string size: pluginData.size || "normal"
    readonly property bool showKeys: pluginData.showKeys !== false
    readonly property int timeoutSec: pluginData.timeout || 12
    readonly property real s: size === "small" ? 0.85 : size === "large" ? 1.2 : 1.0

    // ── The note on screen now ──
    property bool shown: false      // the window exists (loaded only while a note shows)
    property bool open: false       // pill showing (drives the animations)
    property bool waits: false      // an app: wait for its window. Otherwise just flash.
    property string caption: ""     // "Opening", or "Shortcut" for the rest
    property string title: ""
    property var keys: []
    property var targetScreen: null
    property string lastLine: ""
    property real startedAt: 0
    property real wordsOpacity: 1   // the words' fade lives here: the window may not exist

    readonly property string runtimeFile: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/oni-wisp"

    // ── Listen for key presses ──
    // Make sure the file exists, then watch it. The first load is old news.
    Process {
        command: ["sh", "-c", ": >> \"$1\"", "sh", root.runtimeFile]
        running: true
        onExited: watcher.path = root.runtimeFile
    }

    FileView {
        id: watcher
        property bool primed: false
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (!primed) {
                primed = true;
                root.lastLine = (text() || "").split("\n")[0];
                return;
            }
            root.handle(text());
        }
        onLoadFailed: primed = true
    }

    function handle(t) {
        const line = (t || "").split("\n")[0];
        if (!line || line === lastLine)
            return;
        lastLine = line;
        const f = line.split("\t");
        if (f.length < 4)
            return;
        const keyStr = f[1], desc = f[2], cmd = f[3];
        if (/XF86/i.test(keyStr))
            return;   // volume, brightness, media: DMS shows its own OSD
        if (/\/oni-blue\/cmd-key(\s|$)/.test(cmd))
            return;   // ⌘C, ⌘V and friends (Presets app): keys for the app, nothing to show
        const isApp = /(^|\s)(uwsm\s+app|uwsm-app|app2unit|gtk-launch|flatpak\s+run)(\s|$)/.test(cmd);
        if (!isApp && scope !== "all")
            return;
        show(keyStr, desc, cmd, isApp);
    }

    function show(keyStr, desc, cmd, isApp) {
        unmapTimer.stop();
        const next = {
            caption: isApp ? I18n.trFor("wisp", "Opening") : I18n.trFor("wisp", "Shortcut"),
            title: desc || nameFrom(cmd),
            keys: splitKeys(keyStr)
        };
        waits = isApp;
        startedAt = Date.now();
        targetScreen = focusedScreen();   // before the window loads; a press on another screen moves the note
        if (shown) {
            // On screen (or still fading out): fade the words over and ease the width
            open = true;
            swap.next = next;
            swap.restart();
        } else {
            swap.stop();
            wordsOpacity = 1;
            apply(next);
            shown = true;
            open = true;
        }
        if (waits) {
            flashTimer.stop();
            giveUpTimer.interval = Math.max(3, timeoutSec) * 1000;
            giveUpTimer.restart();
        } else {
            giveUpTimer.stop();
            flashTimer.restart();
        }
    }

    function apply(n) {
        caption = n.caption;
        title = n.title;
        keys = n.keys;
    }

    // The window is here: just fade away
    function close() {
        giveUpTimer.stop();
        flashTimer.stop();
        open = false;
        unmapTimer.restart();
    }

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

    function splitKeys(str) {
        const names = {
            "SUPER": "Super", "SUPER_L": "Super", "SUPER_R": "Super", "SHIFT": "Shift",
            "CTRL": "Ctrl", "CONTROL": "Ctrl", "ALT": "Alt", "RETURN": "Enter",
            "SPACE": "Space", "TAB": "Tab", "ESCAPE": "Esc", "PERIOD": ".", "COMMA": ",",
            "SLASH": "/", "PRINT": "Print", "DELETE": "Del", "BACKSPACE": "⌫"
        };
        const out = [];
        String(str || "").split("+").forEach(k => {
            k = k.trim();
            if (!k)
                return;
            const n = names[k.toUpperCase()] || (k.length === 1 ? k.toUpperCase() : k.charAt(0).toUpperCase() + k.slice(1));
            if (out.indexOf(n) < 0)
                out.push(n);
        });
        return out;
    }

    function nameFrom(cmd) {
        const parts = String(cmd || "").trim().split(/\s+/).filter(p => p !== "--" && !p.startsWith("-") && p !== "uwsm" && p !== "app" && p !== "flatpak" && p !== "run");
        let n = parts.length > 0 ? parts[0] : "app";
        n = n.split("/").pop().replace(/\.desktop$/, "");
        n = n.split(".").pop();
        return n.charAt(0).toUpperCase() + n.slice(1);
    }

    Timer { id: giveUpTimer; onTriggered: root.close() }
    Timer { id: flashTimer; interval: 1100; onTriggered: root.close() }
    Timer { id: unmapTimer; interval: 380; onTriggered: root.shown = false }

    // A screen added or removed while shown: follow the focus, never keep a dead screen
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (root.shown)
                root.targetScreen = root.focusedScreen();
        }
    }

    SequentialAnimation {
        id: swap
        property var next: null
        NumberAnimation { target: root; property: "wordsOpacity"; to: 0; duration: 110; easing.type: Easing.InCubic }
        ScriptAction { script: if (swap.next) root.apply(swap.next) }
        NumberAnimation { target: root; property: "wordsOpacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }

    // The app showed up: a new window, a launcher/picker layer, or focus moving
    // to an app that was already open.
    Connections {
        target: Hyprland
        enabled: root.open && root.waits
        function onRawEvent(event) {
            const n = event.name;
            if (n === "openwindow") {
                root.close();
            } else if (n === "openlayer") {
                const ns = String(event.data || "");
                if (ns !== "" && ns !== "oni-wisp" && !ns.startsWith("dms"))
                    root.close();
            } else if (n === "activewindowv2" && Date.now() - root.startedAt > 150) {
                root.close();
            }
        }
    }

    // ── The overlay: above every window, never takes clicks or keys ──
    // Created when a note shows, destroyed after it fades out: no window, blur or
    // shader memory the rest of the time.
    LazyLoader {
        active: root.shown && root.targetScreen !== null

        PanelWindow {
            id: win
            screen: root.targetScreen

            // The look starts "closed" and flips once the window is built, so the first
            // note animates in like the later ones
            property bool on: false
            Component.onCompleted: on = Qt.binding(() => root.open)
            color: "transparent"

            WlrLayershell.namespace: "oni-wisp"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusiveZone: 0   // keep clear of the bar, reserve nothing

            // A full-width strip, so the surface never resizes: the pill eases between
            // widths inside it. It takes no clicks (mask below), so the width costs nothing.
            anchors.left: true
            anchors.right: true
            anchors.top: root.position === "top"
            anchors.bottom: root.position === "bottom"
            margins.top: Math.round(10 * root.s)
            margins.bottom: Math.round(28 * root.s)

            implicitHeight: Math.ceil(pill.implicitHeight + glowPad * 2)
            readonly property real glowPad: 28 * root.s

            mask: Region {}

            // Blur behind the pill, only while it shows and only when DMS's Background
            // blur is on (DMS's own WindowBlur, the way its popups ask for it)
            WindowBlur {
                targetWindow: win
                blurEnabled: root.open
                surfaceColor: pill.color
                blurX: pill.x; blurY: pill.y
                blurWidth: pill.width; blurHeight: pill.height
                blurRadius: pill.radius
            }

            Item {
                id: stage
                LayoutMirroring.enabled: I18n.isRtl
                LayoutMirroring.childrenInherit: true
                anchors.fill: parent
                opacity: win.on ? 1 : 0
                scale: win.on ? 1 : 0.92
                transformOrigin: root.position === "bottom" ? Item.Bottom : root.position === "top" ? Item.Top : Item.Center

                Behavior on opacity { NumberAnimation { duration: win.on ? 220 : 320; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }

                Rectangle {
                    id: pill
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: win.on ? 0 : (root.position === "bottom" ? 10 : -10) * root.s
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

                    readonly property real padH: 14 * root.s
                    implicitHeight: Math.round(58 * root.s)
                    implicitWidth: Math.round(row.implicitWidth + padH * 2 + 6 * root.s)
                    width: implicitWidth
                    height: implicitHeight
                    // Only while it's on screen: a fresh note starts at its own width
                    Behavior on width { enabled: win.on; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                    radius: height / 2
                    // Glass like DMS's popups: its popup transparency, and its blur below
                    color: Theme.withAlpha(Theme.surfaceContainer, Theme.popupTransparency)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.outline, 0.28)

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Theme.withAlpha(Theme.primary, 0.38)
                        shadowBlur: 1.0
                        blurMax: Math.round(28 * root.s)
                        shadowVerticalOffset: 0
                        shadowHorizontalOffset: 0
                    }

                    Row {
                        id: row
                        anchors.verticalCenter: parent.verticalCenter
                        x: pill.padH
                        spacing: 12 * root.s

                        // The wisp: a glowing orb that breathes while the app starts
                        Item {
                            id: orb
                            width: 34 * root.s
                            height: width
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property bool alive: root.open

                            Repeater {
                                model: 2
                                Rectangle {
                                    id: ring
                                    required property int index
                                    anchors.centerIn: parent
                                    width: orb.width
                                    height: width
                                    radius: width / 2
                                    color: Theme.withAlpha(Theme.primary, 0.32)
                                    visible: orb.alive
                                    opacity: 0
                                    scale: 0.55
                                    // two rings, half a beat apart, same 2.1 s rhythm
                                    ParallelAnimation {
                                        running: orb.alive
                                        loops: Animation.Infinite
                                        SequentialAnimation {
                                            PauseAnimation { duration: ring.index * 700 }
                                            NumberAnimation { target: ring; property: "scale"; from: 0.55; to: 1.35; duration: 1400; easing.type: Easing.OutCubic }
                                            PauseAnimation { duration: (1 - ring.index) * 700 }
                                        }
                                        SequentialAnimation {
                                            PauseAnimation { duration: ring.index * 700 }
                                            NumberAnimation { target: ring; property: "opacity"; from: 0.9; to: 0; duration: 1400; easing.type: Easing.OutCubic }
                                            PauseAnimation { duration: (1 - ring.index) * 700 }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                id: core
                                anchors.centerIn: parent
                                width: 15 * root.s
                                height: width
                                radius: width / 2
                                color: Theme.primary

                                SequentialAnimation on scale {
                                    running: orb.alive
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 0.9; to: 1.12; duration: 700; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 1.12; to: 0.9; duration: 700; easing.type: Easing.InOutSine }
                                }

                                // a small highlight, so it reads as a glowing flame, not a dot
                                Rectangle {
                                    width: parent.width * 0.38
                                    height: width
                                    radius: width / 2
                                    x: parent.width * 0.2
                                    y: parent.height * 0.16
                                    color: Qt.rgba(1, 1, 1, 0.55)
                                }
                            }
                        }

                        Row {
                            id: words
                            opacity: root.wordsOpacity
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 12 * root.s

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1 * root.s

                                StyledText {
                                    text: root.caption.toUpperCase()
                                    font.pixelSize: Math.round(Theme.fontSizeXSmall * root.s)
                                    font.weight: Theme.fontWeightMedium
                                    font.letterSpacing: 1.4 * root.s
                                    color: Theme.primary
                                }
                                StyledText {
                                    text: root.title
                                    font.pixelSize: Math.round(Theme.fontSizeLarge * root.s)
                                    font.weight: Theme.fontWeightMedium
                                    color: Theme.surfaceText
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, 360 * root.s)
                                }
                            }

                            Row {
                                visible: root.showKeys && root.keys.length > 0
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4 * root.s
                                leftPadding: 4 * root.s

                                Repeater {
                                    model: root.keys
                                    Rectangle {
                                        required property string modelData
                                        height: Math.round(24 * root.s)
                                        width: Math.max(height, keyText.implicitWidth + 14 * root.s)
                                        radius: 7 * root.s
                                        color: Theme.withAlpha(Theme.surfaceText, 0.07)
                                        border.width: 1
                                        border.color: Theme.withAlpha(Theme.outline, 0.35)

                                        StyledText {
                                            id: keyText
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.pixelSize: Math.round(Theme.fontSizeSmall * root.s)
                                            font.weight: Theme.fontWeightMedium
                                            color: Theme.surfaceVariantText
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // A soft light running along the bottom edge while waiting
                    Item {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1
                        x: pill.radius
                        width: pill.width - pill.radius * 2
                        height: 2
                        clip: true
                        visible: root.waits

                        Rectangle {
                            id: shimmer
                            width: parent.width * 0.4
                            height: parent.height
                            radius: 1
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "transparent" }
                                GradientStop { position: 0.5; color: Theme.primary }
                                GradientStop { position: 1; color: "transparent" }
                            }
                            NumberAnimation on x {
                                running: root.open && root.waits
                                loops: Animation.Infinite
                                from: -shimmer.width
                                to: shimmer.parent.width
                                duration: 1300
                                easing.type: Easing.InOutSine
                            }
                        }
                    }
                }
            }
        }
    }
}
