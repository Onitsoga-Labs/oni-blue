// Oni Blue browser picker. Started by /usr/libexec/oni-blue/browser-picker, which
// writes what to show (browsers, profiles, web apps, the link) to $ONI_PICKER_DATA.
// Colors and fonts come from DMS (~/.cache/dms), so it follows the wallpaper. Its glass
// is DMS's too, like DMS's own popups: popup transparency and Background blur (DMS
// Settings → Theme → Surfaces), read from ~/.config/dms/settings.json (never written).
// No gradients: flat DMS colors only.
//
// Keys: 1-9 pick a profile, Shift+number private, arrows move (between profiles,
// their buttons and web apps), Enter or Space opens what's chosen (Shift+Enter
// private), Tab next browser, R remember this site, C copy the link (instead of opening
// it), S settings, Esc close.
// It closes only from inside: a choice, Copy, the close button or Escape. Never on a
// click outside or when something else takes the keyboard (owner, 2026-12-07).
// Settings (the gear) save as you change them, through the helper's --set.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

ShellRoot {
    id: root

    readonly property string helper: "/usr/libexec/oni-blue/browser-picker"
    OniI18n { id: i18n }

    // ---- data ---------------------------------------------------------------
    FileView {
        id: dataFile
        path: Quickshell.env("ONI_PICKER_DATA") || ""
        blockLoading: true
    }
    readonly property var data: {
        try { return JSON.parse(dataFile.text()) } catch (e) { return { url: "", browsers: [] } }
    }
    readonly property string url: data.url || ""
    readonly property string host: data.host || ""
    readonly property string hostText: host.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")   // for StyledText
    readonly property bool linkMode: url !== ""
    readonly property var allBrowsers: data.all || data.browsers || []

    // ---- settings (saved by the helper on every change) --------------------
    property var settings: data.settings || ({})
    property var remembered: data.remembered || []
    property bool showSettings: !!data.openSettings
    function opt(k, d) { return settings[k] === undefined ? d : settings[k] }
    function setSetting(k, v, save) {
        const s = Object.assign({}, settings)
        s[k] = v
        settings = s
        if (save !== false) Quickshell.execDetached([helper, "--set", k, JSON.stringify(v)])
    }
    function forget(h) {
        remembered = remembered.filter(r => r.host !== h)
        Quickshell.execDetached([helper, "--forget", h])
    }
    function browserName(id) { const b = allBrowsers.find(x => x.id === id); return b ? b.name : id }
    function profileName(bid, pid) {
        const b = allBrowsers.find(x => x.id === bid)
        const p = b ? b.profiles.find(x => x.id === pid) : null
        return p ? p.name : pid
    }
    function isHidden(key) { return (opt("hidden", [])).indexOf(key) >= 0 }
    function toggleHidden(key) {
        const h = opt("hidden", []).slice()
        const i = h.indexOf(key)
        if (i >= 0) h.splice(i, 1); else h.push(key)
        setSetting("hidden", h)
    }
    function moveBrowser(id, by) {
        let o = opt("order", []).slice()
        for (const b of allBrowsers) if (o.indexOf(b.id) < 0) o.push(b.id)
        const i = o.indexOf(id), j = i + by
        if (i < 0 || j < 0 || j >= o.length) return
        o.splice(i, 1); o.splice(j, 0, id)
        setSetting("order", o)
    }
    readonly property bool compact: opt("density", "comfortable") === "compact"
    readonly property int cardW: compact ? 290 : 340

    // Every browser in the user's order (settings list), and the ones to show
    readonly property var orderedBrowsers: {
        const o = opt("order", [])
        return allBrowsers.slice().sort((a, b) => {
            const ia = o.indexOf(a.id), ib = o.indexOf(b.id)
            return (ia < 0 ? 999 : ia) - (ib < 0 ? 999 : ib)
        })
    }
    readonly property var browsers: {
        const out = []
        for (const b of orderedBrowsers) {
            if (isHidden(b.id)) continue
            const ps = b.profiles.filter(p => !isHidden(b.id + "/" + p.id))
            if (ps.length) out.push(Object.assign({}, b, { profiles: ps }))
        }
        return out.length ? out : allBrowsers
    }
    property int browserIndex: Math.max(0, browsers.findIndex(b => b.id === (data.default || {}).browser))
    readonly property var browser: browsers.length ? browsers[Math.min(browserIndex, browsers.length - 1)] : null
    readonly property var profiles: browser ? browser.profiles : []
    function startIndex() {
        const d = data.default || {}
        const i = browser && browser.id === d.browser ? profiles.findIndex(p => p.id === d.profile) : -1
        return Math.max(0, i >= 0 ? i : profiles.findIndex(p => p.last))
    }
    property int selected: startIndex()
    property bool remember: false

    // ---- keyboard: where the arrows are, inside the chosen profile card -------
    // spot 0 is the Open / New window button, 1 the private button (if shown),
    // then one per web app. The ring shows once an arrow key is used.
    property int spot: 0
    property bool keyNav: false
    readonly property int perRow: 3   // cards per row (see the Flow below)
    readonly property int buttons: opt("show_private", true) ? 2 : 1
    readonly property int appsPerRow: Math.max(1, Math.floor((cardW - 32) / 76))
    function appsOf(i) {
        const p = profiles[i]
        return (!linkMode && opt("show_web_apps", true) && p && p.apps) ? p.apps : []
    }
    function goCard(i, s) { selected = i; spot = s }
    function move(dx, dy) {
        keyNav = true
        const n = profiles.length
        if (!n) return
        const apps = appsOf(selected).length
        if (dx !== 0) {
            if (spot < buttons) {
                // Along the buttons, then on to the next card's
                const s = spot + dx
                if (s >= 0 && s < buttons) { spot = s; return }
                goCard((selected + dx + n) % n, dx > 0 ? 0 : buttons - 1)
            } else {
                // Along the web apps, then on to the next card
                const a = spot - buttons + dx
                if (a >= 0 && a < apps) { spot = buttons + a; return }
                const next = (selected + dx + n) % n
                const na = appsOf(next).length
                goCard(next, na ? buttons + (dx > 0 ? 0 : na - 1) : 0)
            }
            return
        }
        if (dy > 0) {
            // Down: buttons, then web apps, then the next row of cards
            if (spot < buttons && apps) { spot = buttons; return }
            if (spot >= buttons && spot - buttons + appsPerRow < apps) { spot += appsPerRow; return }
            if (selected + perRow < n) goCard(selected + perRow, 0)
            else if (Math.floor(selected / perRow) < Math.floor((n - 1) / perRow)) goCard(n - 1, 0)
        } else {
            // Up: web apps, then buttons, then the row of cards above
            if (spot >= buttons) {
                const a = spot - buttons - appsPerRow
                spot = a >= 0 ? buttons + a : 0
                return
            }
            if (selected - perRow >= 0) goCard(selected - perRow, 0)
        }
    }
    function activate(shift) {
        if (spot >= buttons) {
            const a = appsOf(selected)[spot - buttons]
            if (a) { openApp(a); return }
        }
        openProfile(selected, shift || spot === 1)
    }

    // ---- colors and fonts (DMS, with Oni Blue night as the fallback) ---------
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/dms"
    FileView { id: colorFile; path: root.cacheDir + "/dms-colors.json"; blockLoading: true }
    FileView { id: typeFile; path: root.cacheDir + "/dms-typography.json"; blockLoading: true }
    readonly property var dms: {
        try {
            const c = JSON.parse(colorFile.text())
            const m = c.mode === "light" ? "light" : "dark"
            return (c.colors && c.colors[m]) || {}
        } catch (e) { return {} }
    }
    function col(name, fallback) { return (dms && dms[name]) ? dms[name] : fallback }
    readonly property color surface: col("surface_container", "#161A24")
    readonly property color card: col("surface_container_high", "#1E2330")
    readonly property color cardHi: col("surface_container_highest", "#272D3B")
    readonly property color ink: col("on_surface", "#E2E2E9")
    readonly property color dim: col("on_surface_variant", "#A9AEBC")
    readonly property color primary: col("primary", "#ADC6FF")
    readonly property color inkOnPrimary: col("on_primary", "#002E69")
    readonly property color primaryContainer: col("primary_container", "#2D4678")
    readonly property color inkOnPrimaryContainer: col("on_primary_container", "#D9E2FF")
    readonly property color secondaryContainer: col("secondary_container", "#3F4759")
    readonly property color inkOnSecondaryContainer: col("on_secondary_container", "#DBE2F9")
    readonly property color outline: col("outline_variant", "#44474F")
    readonly property string font: {
        try { return JSON.parse(typeFile.text()).fontFamily || "Inter" } catch (e) { return "Inter" }
    }
    // DMS's own icon font, read from its install (DMS isn't changed)
    FontLoader {
        id: iconFont
        source: "file:///usr/share/quickshell/dms/DCommon/assets/fonts/material-design-icons/variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
    }
    readonly property bool hasIcons: iconFont.status === FontLoader.Ready
    readonly property string icons: iconFont.name || "Material Symbols Rounded"
    // Phosphor Duotone (MIT, pinned in build.sh) for the open and private buttons. Each
    // icon is two glyphs: a soft fill at 20% and the outline on top, as Phosphor draws it.
    FontLoader { id: duoFont; source: "file:///usr/share/fonts/phosphor/Phosphor-Duotone.ttf" }
    readonly property bool hasDuo: duoFont.status === FontLoader.Ready
    readonly property var duo: ({
        "app-window": ["", ""],        // New window
        "arrow-square-out": ["", ""],  // Open link here
        "detective": ["", ""]          // Private (incognito) window
    })

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ---- glass: DMS's own settings, so it matches DMS's popups ---------------
    // popupTransparency (0-1, or a percent in older files; DMS's default 1 = solid)
    // and blurEnabled. Read only: DMS's file is never written here.
    FileView {
        id: dmsSettingsFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/dms/settings.json"
        blockLoading: true
    }
    readonly property var dmsSettings: {
        try { return JSON.parse(dmsSettingsFile.text()) } catch (e) { return {} }
    }
    readonly property real glass: {
        let v = Number(dmsSettings.popupTransparency)
        if (!isFinite(v) || dmsSettings.popupTransparency === undefined) return 1
        if (v > 1) v = v / 100
        return Math.max(0, Math.min(1, v))
    }
    readonly property bool glassBlur: !!dmsSettings.blurEnabled && glass < 1

    // ---- icons: site favicons and web-app icons ------------------------------
    // The helper hands over its saved copies at once (data.favicons). Then it reads the
    // browsers' own icon files in the background and sends what changed. Only files
    // already on this computer; nothing is downloaded. A missing icon keeps the glyph.
    property var favicons: data.favicons || ({})
    property var appIcons: ({})
    function appIcon(a) { return (a && (a.icon || appIcons[a.desktop])) || "" }
    Process {
        command: [root.helper, "--refresh-icons"].concat([root.host].concat(root.remembered.map(r => r.host)).filter(h => !!h))
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = JSON.parse(text)
                    root.favicons = o.favicons || {}
                    root.appIcons = o.apps || {}
                } catch (e) {}
            }
        }
    }

    // ---- actions ------------------------------------------------------------
    function openProfile(i, priv) {
        const p = profiles[i]
        if (!p || !browser) return
        let cmd = [helper, "--launch", browser.id, p.id]
        if (priv) cmd.push("--private")
        if (remember && host && !priv) cmd.push("--remember", host)
        if (url) cmd.push(url)
        Quickshell.execDetached(cmd)
        close(priv ? "opened a profile, private" : "opened a profile")
    }
    function openApp(a) {
        Quickshell.execDetached([helper, "--app", a.desktop])
        close("opened a web app")
    }
    // Copy the link instead of opening it. wl-copy keeps it on the clipboard after the
    // picker closes; "Copied" shows for a moment first.
    property bool copied: false
    function copyLink() {
        if (!url || copied) return
        Quickshell.execDetached(["wl-copy", "--", url])
        copied = true
        copiedTimer.start()
    }
    Timer { id: copiedTimer; interval: 700; onTriggered: root.close("copied the link") }
    property bool closing: false
    function close(why) {
        if (closing) return
        log("closing: " + why)
        closing = true
        fade.start()
    }
    // One line per open, close and keyboard change, to the journal (the helper runs the
    // picker through systemd-cat): journalctl -t oni-browser-picker. Never the link.
    function log(what) { console.info("browser-picker: " + what) }

    PanelWindow {
        id: win
        // Only as big as the panel, so Hyprland frosts just the panel, not the screen.
        // No anchors: the compositor centers it.
        implicitWidth: panel.width
        implicitHeight: panel.height
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        // The keys go to the picker at once, wherever the mouse is, every time (owner,
        // 2026-12-03, again 2026-12-04). Exclusive while it's up. Even so, Hyprland can
        // hand the keyboard to the window under it a moment after it opens (seen in the
        // VM about 1 time in 4, and on hardware), so whenever the picker loses the
        // keyboard while it's still up, or Hyprland clears the grab, it asks again by
        // restarting the grab, which puts the keyboard back on the picker. (Dropping the
        // keyboard mode for a moment instead made Hyprland clear the grab.)
        property bool shown: false
        property bool reasking: false
        property int asks: 0
        WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Component.onCompleted: {
            root.log("open (" + (root.linkMode ? "link" : root.showSettings ? "settings" : "new window") + ")")
            Qt.callLater(() => { shown = true; Qt.callLater(() => panel.forceActiveFocus()) })
        }
        Timer { id: reask; interval: 50; onTriggered: { win.reasking = false; Qt.callLater(() => panel.forceActiveFocus()) } }
        // shortcut: at most 10 asks in 2 s, so it never fights another program's grab
        // without end; when the 2 s are up it asks once more if the grab is still gone
        Timer { id: askSpan; interval: 2000; onTriggered: { win.asks = 0; if (!grab.active) win.keyboardLost("grab still gone") } }
        function keyboardLost(why) {
            if (!shown || root.closing || reasking) return
            if (asks >= 10) { root.log(why + "; asked 10 times in 2 s, waiting"); return }
            root.log(why + "; taking the keyboard back")
            if (!askSpan.running) askSpan.start()
            asks++; reasking = true; reask.restart()
        }
        WlrLayershell.namespace: "oni-browser-picker"

        // Blur behind the panel only, and only when DMS's Background blur is on
        // (the same ext-background-effect request DMS's own popups make)
        BackgroundEffect.blurRegion: root.glassBlur && !root.closing ? panelBlur : null
        Region {
            id: panelBlur
            x: panel.x; y: panel.y
            width: panel.width; height: panel.height
            radius: panel.radius
        }

        // Keeps the keyboard and the mouse on the picker. Hyprland clears it on a click
        // outside, and whenever something else takes a grab or the keyboard: a menu, a
        // layer with keys (DMS's launcher), a window closing under the mouse, and the
        // picker's own switch to Exclusive just after it maps (Hyprland 0.57 ends any
        // grab then: LayerSurface.cpp, "if now exclusive and not previously"). That last
        // one closed the picker on some opens, before it was fully on screen. So the
        // picker never closes for a cleared grab: it takes it back (owner, 2026-12-07).
        HyprlandFocusGrab {
            id: grab
            active: win.shown && !win.reasking
            windows: [win]
            onActiveChanged: root.log("grab " + (active ? "on" : "off"))
            onCleared: Qt.callLater(() => win.keyboardLost("Hyprland cleared the grab"))
        }

        SequentialAnimation {
            id: fade
            ParallelAnimation {
                NumberAnimation { target: panel; property: "opacity"; to: 0; duration: 140 }
                NumberAnimation { target: panel; property: "scale"; to: 0.97; duration: 140 }
            }
            ScriptAction { script: Qt.quit() }
        }

        Rectangle {
            id: panel
            anchors.centerIn: parent
            width: Math.min((win.screen ? win.screen.width : 1920) - 80, content.implicitWidth + 64)
            height: content.implicitHeight + 64
            radius: 28
            color: root.alpha(root.surface, root.glass)
            border.color: root.alpha(root.outline, 0.8)
            border.width: 1
            opacity: 0
            scale: 0.96
            Component.onCompleted: { opacity = 1; scale = 1 }
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            MouseArea { anchors.fill: parent }   // clicks on the panel don't close it
            LayoutMirroring.enabled: i18n.rtl
            LayoutMirroring.childrenInherit: true

            focus: true
            Window.onActiveChanged: if (!Window.active) win.keyboardLost("the keyboard went elsewhere")
            Keys.onPressed: e => {
                if (root.showSettings) {
                    if (e.key === Qt.Key_Escape) { root.showSettings = false; e.accepted = true }
                    return
                }
                const n = e.key - Qt.Key_1
                if (n >= 0 && n < 9 && n < root.profiles.length) { root.openProfile(n, e.modifiers & Qt.ShiftModifier); e.accepted = true; return }
                // Shift+1 arrives as "!" etc. on most layouts. Only a key that types one
                // character: arrows and Shift type none, and indexOf("") is 0, which
                // opened the first profile in a private window.
                const shifted = e.text.length === 1 ? "!@#$%^&*(".indexOf(e.text) : -1
                if (shifted >= 0 && shifted < root.profiles.length) { root.openProfile(shifted, true); e.accepted = true; return }
                switch (e.key) {
                case Qt.Key_Escape: root.close("Escape"); break
                case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space: root.activate(e.modifiers & Qt.ShiftModifier); break
                case Qt.Key_Right: root.move(i18n.rtl ? -1 : 1, 0); break
                case Qt.Key_Left: root.move(i18n.rtl ? 1 : -1, 0); break
                case Qt.Key_Down: root.move(0, 1); break
                case Qt.Key_Up: root.move(0, -1); break
                case Qt.Key_Tab: case Qt.Key_Backtab:
                    if (root.browsers.length > 1) {
                        root.browserIndex = (root.browserIndex + (e.key === Qt.Key_Backtab ? root.browsers.length - 1 : 1)) % root.browsers.length
                        root.goCard(root.startIndex(), 0)
                    }
                    break
                case Qt.Key_R: if (root.linkMode) root.remember = !root.remember; break
                case Qt.Key_C: if (root.linkMode) root.copyLink(); break
                case Qt.Key_S: root.showSettings = true; break
                default: return
                }
                e.accepted = true
            }

            ColumnLayout {
                id: content
                anchors.centerIn: parent
                spacing: 22

                // Header: the link (or a title) and the browser switcher
                RowLayout {
                    spacing: 16
                    Layout.fillWidth: true

                    Rectangle {
                        visible: root.linkMode && !root.showSettings
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        Layout.minimumWidth: 520
                        radius: 24
                        color: root.alpha(root.card, 0.7)
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 8
                            spacing: 10
                            // The site's own icon, from the browsers; the link glyph until then
                            Item {
                                implicitWidth: 22; implicitHeight: 22
                                Image {
                                    id: linkFav
                                    anchors.fill: parent
                                    source: root.favicons[root.host] ? "file://" + root.favicons[root.host] : ""
                                    sourceSize: Qt.size(44, 44)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: root.hasIcons && linkFav.status !== Image.Ready
                                    text: "link"; font.family: root.icons; font.pixelSize: 20; color: root.primary
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.url.replace(/^https?:\/\//, "")
                                textFormat: Text.PlainText   // text from outside is never markup
                                horizontalAlignment: Text.AlignLeft   // mirrors with the layout (right to left)
                                elide: Text.ElideMiddle
                                font.family: root.font; font.pixelSize: 16; font.weight: Font.Medium
                                color: root.ink
                            }
                            Text {
                                visible: !!root.data.from && root.opt("show_source", true)
                                text: i18n.tr("from %1").arg(root.data.from)
                                textFormat: Text.PlainText
                                font.family: root.font; font.pixelSize: 13
                                color: root.dim
                            }
                            Chip {
                                text: root.copied ? i18n.tr("Copied") : i18n.tr("Copy")
                                icon: root.copied ? "check" : "content_copy"
                                on: root.copied
                                onPicked: root.copyLink()
                            }
                        }
                    }
                    Text {
                        visible: !root.linkMode || root.showSettings
                        Layout.fillWidth: true
                        text: root.showSettings ? i18n.tr("Browser picker settings") : i18n.tr("Open a browser")
                        font.family: root.font; font.pixelSize: 28; font.weight: Font.DemiBold
                        color: root.ink
                    }

                    // Browser switcher: each browser in its own color, with its icon
                    Rectangle {
                        visible: root.browsers.length > 1 && !root.showSettings
                        Layout.preferredHeight: 48
                        Layout.preferredWidth: chips.implicitWidth + 12
                        radius: 24
                        color: root.alpha(root.card, 0.7)
                        Row {
                            id: chips
                            anchors.centerIn: parent
                            spacing: 4
                            Repeater {
                                model: root.browsers
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    readonly property bool on: index === root.browserIndex
                                    width: chipRow.implicitWidth + 28
                                    height: 38
                                    radius: 19
                                    color: on ? root.primaryContainer : "transparent"
                                    Behavior on color { ColorAnimation { duration: 180 } }
                                    Row {
                                        id: chipRow
                                        anchors.centerIn: parent
                                        spacing: 8
                                        Image {
                                            visible: !!modelData.icon
                                            source: modelData.icon ? "file://" + modelData.icon : ""
                                            sourceSize: Qt.size(40, 40)
                                            width: 20; height: 20
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            text: modelData.name
                                            anchors.verticalCenter: parent.verticalCenter
                                            font.family: root.font; font.pixelSize: 15; font.weight: on ? Font.DemiBold : Font.Medium
                                            color: on ? root.inkOnPrimaryContainer : root.dim
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { root.browserIndex = index; root.goCard(root.startIndex(), 0) }
                                    }
                                }
                            }
                        }
                    }

                    // Settings (gear), or back to the picker
                    Rectangle {
                        Layout.preferredWidth: 48; Layout.preferredHeight: 48
                        radius: 24
                        color: gearHover.hovered ? root.cardHi : root.alpha(root.card, 0.7)
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Text {
                            anchors.centerIn: parent
                            visible: root.hasIcons
                            text: root.showSettings ? "close" : "settings"
                            font.family: root.icons; font.pixelSize: 22
                            color: root.showSettings ? root.ink : root.dim
                            rotation: gearHover.hovered && !root.showSettings ? 45 : 0
                            Behavior on rotation { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !root.hasIcons
                            text: root.showSettings ? "×" : "⚙"
                            font.pixelSize: 20; color: root.dim
                        }
                        HoverHandler { id: gearHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.showSettings = !root.showSettings }
                    }

                    // Close: a click outside doesn't close the picker, so the mouse needs
                    // this (Escape for the keys). In settings the gear's × goes back instead.
                    Rectangle {
                        visible: !root.showSettings
                        Layout.preferredWidth: 48; Layout.preferredHeight: 48
                        radius: 24
                        color: closeHover.hovered ? root.cardHi : root.alpha(root.card, 0.7)
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Text {
                            anchors.centerIn: parent
                            visible: root.hasIcons
                            text: "close"
                            font.family: root.icons; font.pixelSize: 22
                            color: closeHover.hovered ? root.ink : root.dim
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !root.hasIcons
                            text: "×"
                            font.pixelSize: 20; color: root.dim
                        }
                        HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.close("close button") }
                    }
                }

                // Profiles
                Flow {
                    id: cards
                    visible: !root.showSettings
                    Layout.preferredWidth: Math.min(root.profiles.length, 3) * root.cardW + (Math.min(root.profiles.length, 3) - 1) * 16
                    spacing: 16
                    Repeater {
                        model: root.profiles
                        delegate: ProfileCard {}
                    }
                }

                SettingsView { visible: root.showSettings }

                // Hints
                Text {
                    visible: !root.showSettings && root.opt("show_hints", true)
                    Layout.alignment: Qt.AlignHCenter
                    textFormat: Text.StyledText
                    font.family: root.font; font.pixelSize: 13
                    color: root.dim
                    readonly property string n: root.profiles.length > 1 ? "1–" + Math.min(root.profiles.length, 9) : "1"
                    text: root.linkMode
                        ? i18n.tr("<b>%1</b> pick a profile").arg(n) + " · " + i18n.tr("<b>Arrows</b> move") + " · " + i18n.tr("<b>Enter</b> open") + " · " + i18n.tr("<b>Shift</b> private")
                          + (root.browsers.length > 1 ? " · " + i18n.tr("<b>Tab</b> browser") : "")
                          + (root.host ? " · <b>R</b> " + (root.remember ? "<font color='" + root.primary + "'>" + i18n.tr("will remember %1").arg(root.hostText) + "</font>" : i18n.tr("remember for %1").arg(root.hostText)) : "")
                          + " · " + i18n.tr("<b>C</b> copy") + " · " + i18n.tr("<b>S</b> settings") + " · " + i18n.tr("<b>Esc</b> cancel")
                        : i18n.tr("<b>%1</b> new window").arg(n) + " · " + i18n.tr("<b>Arrows</b> move") + " · " + i18n.tr("<b>Enter</b> open") + " · " + i18n.tr("<b>Shift</b> private") + (root.browsers.length > 1 ? " · " + i18n.tr("<b>Tab</b> browser") : "") + " · " + i18n.tr("<b>S</b> settings") + " · " + i18n.tr("<b>Esc</b> close")
                }
            }
        }
    }

    // Where the arrow keys are: a ring just outside the button
    component Ring: Rectangle {
        property bool on: false
        anchors.fill: parent
        anchors.margins: -4
        radius: parent.radius + 4
        color: "transparent"
        border.width: 2
        border.color: root.primary
        opacity: on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    component ProfileCard: Rectangle {
        id: pc
        required property var modelData
        required property int index
        readonly property color tint: Qt.color(modelData.color)
        readonly property bool sel: index === root.selected
        readonly property var apps: modelData.apps || []
        width: root.cardW
        height: body.implicitHeight + (root.compact ? 28 : 40)
        radius: 22
        color: root.alpha(hover.hovered || sel ? root.cardHi : root.card, 0.7)
        border.width: sel ? 2 : 1
        border.color: sel ? root.primary : root.alpha(root.outline, 0.6)
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        // Arrive one after another
        opacity: 0
        transform: Translate { id: rise; y: 14 }
        Component.onCompleted: appear.start()
        SequentialAnimation {
            id: appear
            PauseAnimation { duration: 60 + pc.index * 55 }
            ParallelAnimation {
                NumberAnimation { target: pc; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                NumberAnimation { target: rise; property: "y"; to: 0; duration: 340; easing.type: Easing.OutCubic }
            }
        }

        HoverHandler { id: hover }
        TapHandler { onTapped: root.goCard(pc.index, 0) }

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.compact ? 14 : 20 }
            spacing: root.compact ? 12 : 16

            RowLayout {
                spacing: 14
                // Avatar, as the browser shows it: its photo or picked avatar (photo), else
                // Chromium's placeholder, a person in the profile's colors (person, fill,
                // stroke), else the initial in the profile's color (Firefox family)
                Rectangle {
                    Layout.preferredWidth: 52; Layout.preferredHeight: 52
                    radius: 26
                    color: "transparent"
                    border.width: 2
                    border.color: pc.tint
                    ClippingRectangle {
                        id: face
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: width / 2
                        readonly property bool showPhoto: !!pc.modelData.photo && avatarImg.status !== Image.Error
                        readonly property bool person: !showPhoto && !!pc.modelData.person
                        color: person && pc.modelData.fill ? Qt.color(pc.modelData.fill) : pc.tint
                        Text {
                            anchors.centerIn: parent
                            visible: !face.showPhoto && !face.person
                            text: (pc.modelData.name || "?").charAt(0).toUpperCase()
                            font.family: root.font; font.pixelSize: 20; font.weight: Font.Bold
                            color: Qt.darker(pc.tint, 3.2)
                        }
                        // Chromium's placeholder person: a head and shoulders, drawn (the
                        // filled icon font glyph rendered with marks at this size, 2026-11-30)
                        Item {
                            anchors.fill: parent
                            visible: face.person
                            readonly property color ink: pc.modelData.stroke ? Qt.color(pc.modelData.stroke) : Qt.darker(pc.tint, 3.2)
                            Rectangle {
                                width: Math.round(parent.width * 0.36); height: width; radius: width / 2
                                x: (parent.width - width) / 2; y: Math.round(parent.height * 0.2)
                                color: parent.ink
                            }
                            Rectangle {
                                width: Math.round(parent.width * 0.72); height: width; radius: width / 2
                                x: (parent.width - width) / 2; y: Math.round(parent.height * 0.62)
                                color: parent.ink
                            }
                        }
                        Image {
                            id: avatarImg
                            anchors.fill: parent
                            visible: face.showPhoto
                            source: pc.modelData.photo ? "file://" + pc.modelData.photo : ""
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(96, 96)
                            cache: false
                        }
                    }
                }
                ColumnLayout {
                    spacing: 3
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: pc.modelData.name
                        horizontalAlignment: Text.AlignLeft
                        elide: Text.ElideRight
                        font.family: root.font; font.pixelSize: 19; font.weight: Font.DemiBold
                        color: root.ink
                    }
                    Row {
                        spacing: 8
                        Text {
                            text: pc.index < 9 ? i18n.tr("Press %1").arg(pc.index + 1) : ""
                            font.family: root.font; font.pixelSize: 13
                            color: root.dim
                        }
                        Rectangle {
                            visible: !!pc.modelData.last
                            width: lastText.implicitWidth + 14; height: 19; radius: 10
                            color: root.secondaryContainer
                            Text {
                                id: lastText
                                anchors.centerIn: parent
                                text: i18n.tr("Last used")
                                font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold
                                color: root.inkOnSecondaryContainer
                            }
                        }
                    }
                }
            }

            RowLayout {
                spacing: 10
                Layout.fillWidth: true
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    radius: 23
                    color: openHover.hovered ? Qt.lighter(root.primary, 1.08) : root.primary
                    Ring { on: root.keyNav && pc.sel && root.spot === 0 }
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        DuoIcon {
                            name: root.linkMode ? "arrow-square-out" : "app-window"
                            fallback: root.linkMode ? "open_in_new" : "add"
                            color: root.inkOnPrimary; size: 22
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: root.linkMode ? i18n.tr("Open link here") : i18n.tr("New window")
                            font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold
                            color: root.inkOnPrimary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    HoverHandler { id: openHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.openProfile(pc.index, false) }
                }
                Rectangle {
                    visible: root.opt("show_private", true)
                    Layout.preferredWidth: 52; Layout.preferredHeight: 46
                    radius: 23
                    color: privHover.hovered || (root.keyNav && pc.sel && root.spot === 1) ? root.cardHi : "transparent"
                    Ring { on: root.keyNav && pc.sel && root.spot === 1 }
                    border.width: 1
                    border.color: root.outline
                    DuoIcon { id: privIcon; anchors.centerIn: parent; name: "detective"; fallback: "visibility_off"; size: 24 }
                    Text { anchors.centerIn: parent; visible: !privIcon.visible; text: i18n.tr("Private"); font.family: root.font; font.pixelSize: 12; color: root.dim }
                    HoverHandler { id: privHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.openProfile(pc.index, true) }
                }
            }

            // Web apps installed from this profile, with their real icons
            ColumnLayout {
                visible: !root.linkMode && pc.apps.length > 0 && root.opt("show_web_apps", true)
                spacing: 10
                Text {
                    text: i18n.tr("Web apps")
                    font.family: root.font; font.pixelSize: 13; font.weight: Font.Medium; font.letterSpacing: 0.4
                    color: root.dim
                }
                Flow {
                    Layout.preferredWidth: root.cardW - 40
                    spacing: 8
                    Repeater {
                        model: pc.apps
                        Item {
                            required property var modelData
                            required property int index
                            readonly property bool keyed: root.keyNav && pc.sel && root.spot === root.buttons + index
                            width: 68; height: 72
                            Rectangle {
                                id: tile
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 46; height: 46; radius: 14
                                color: appHover.hovered || parent.keyed ? root.cardHi : root.alpha(root.surface, 0.6)
                                scale: appHover.hovered || parent.keyed ? 1.08 : 1
                                Ring { on: parent.parent.keyed }
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Image {
                                    id: appImg
                                    anchors.centerIn: parent
                                    readonly property string file: root.appIcon(modelData)
                                    visible: status === Image.Ready
                                    source: file ? "file://" + file : ""
                                    sourceSize: Qt.size(64, 64)
                                    width: 32; height: 32
                                    smooth: true
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: appImg.status !== Image.Ready
                                    text: (modelData.name || "?").charAt(0).toUpperCase()
                                    font.family: root.font; font.pixelSize: 18; font.weight: Font.Bold
                                    color: root.ink
                                }
                            }
                            Text {
                                anchors { top: tile.bottom; topMargin: 6; horizontalCenter: parent.horizontalCenter }
                                width: 68
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.name
                                elide: Text.ElideRight
                                font.family: root.font; font.pixelSize: 11
                                color: root.dim
                            }
                            HoverHandler { id: appHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: root.openApp(modelData) }
                        }
                    }
                }
            }
        }
    }

    // ---- settings screen ----------------------------------------------------
    component SettingsView: Flickable {
        id: sv
        Layout.preferredWidth: 760
        Layout.preferredHeight: Math.min(form.implicitHeight, (win.screen ? win.screen.height : 1080) - 240)
        contentHeight: form.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: form
            width: sv.width
            spacing: 14

            Section {
                title: i18n.tr("Links")
                icon: "link"
                Line {
                    label: i18n.tr("When a link opens")
                    Segmented {
                        value: root.opt("ask", "always")
                        options: [{ v: "choice", t: i18n.tr("Ask if there's a choice") }, { v: "always", t: i18n.tr("Always ask") }, { v: "never", t: i18n.tr("Never ask") }]
                        onPicked: v => root.setSetting("ask", v)
                    }
                }
                Note { text: root.opt("ask", "always") === "never" ? i18n.tr("Links go straight to the default profile below. Press Super+B to pick by hand.") : i18n.tr("Sites you remember (R) always skip the question.") }
                Line {
                    label: i18n.tr("Keep the picker as the default browser")
                    Toggle { on: root.opt("keep_default", true); onPicked: root.setSetting("keep_default", !on) }
                }
                Note { text: root.opt("keep_default", true) ? i18n.tr("If a browser makes itself the default, or you pick one in DMS Settings, links still come here, and that browser comes first.") : i18n.tr("Links come here while the picker is the default. A browser that makes itself the default, or one you pick in DMS Settings → Default apps, then gets links straight away.") }
                Text {
                    text: i18n.tr("Default profile (Enter, and links when it never asks)")
                    font.family: root.font; font.pixelSize: 14; color: root.ink
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Chip {
                        text: i18n.tr("Last used")
                        on: !root.opt("default", null)
                        onPicked: root.setSetting("default", null)
                    }
                    Repeater {
                        model: {
                            const out = []
                            for (const b of root.browsers) for (const p of b.profiles)
                                out.push({ b: b.id, p: p.id, t: (root.browsers.length > 1 ? b.name + " · " : "") + p.name, c: p.color })
                            return out
                        }
                        Chip {
                            required property var modelData
                            text: modelData.t
                            dot: modelData.c
                            readonly property var d: root.opt("default", null)
                            on: !!d && d.browser === modelData.b && d.profile === modelData.p
                            onPicked: root.setSetting("default", { browser: modelData.b, profile: modelData.p })
                        }
                    }
                }
            }

            Section {
                title: i18n.tr("Browsers and profiles")
                icon: "tab_group"
                Note { text: i18n.tr("Hide what you never use. Arrows change the order of the browser tabs.") }
                Repeater {
                    model: root.orderedBrowsers
                    ColumnLayout {
                        id: brow
                        required property var modelData
                        required property int index
                        readonly property bool shown: !root.isHidden(modelData.id)
                        Layout.fillWidth: true
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12
                            Image {
                                visible: !!brow.modelData.icon
                                source: brow.modelData.icon ? "file://" + brow.modelData.icon : ""
                                sourceSize: Qt.size(48, 48)
                                Layout.preferredWidth: 24; Layout.preferredHeight: 24
                                opacity: brow.shown ? 1 : 0.4
                            }
                            Text {
                                Layout.fillWidth: true
                                text: brow.modelData.name
                                horizontalAlignment: Text.AlignLeft
                                font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold
                                color: brow.shown ? root.ink : root.dim
                            }
                            RoundButton { glyph: "arrow_upward"; fallback: "↑"; enabled: brow.index > 0; onPicked: root.moveBrowser(brow.modelData.id, -1) }
                            RoundButton { glyph: "arrow_downward"; fallback: "↓"; enabled: brow.index < root.orderedBrowsers.length - 1; onPicked: root.moveBrowser(brow.modelData.id, 1) }
                            Toggle { on: brow.shown; onPicked: root.toggleHidden(brow.modelData.id) }
                        }
                        Flow {
                            visible: brow.shown
                            Layout.fillWidth: true
                            Layout.leftMargin: 36
                            spacing: 8
                            Repeater {
                                model: brow.modelData.profiles
                                Chip {
                                    required property var modelData
                                    text: modelData.name
                                    dot: modelData.color
                                    icon: on ? "visibility" : "visibility_off"
                                    on: !root.isHidden(brow.modelData.id + "/" + modelData.id)
                                    onPicked: root.toggleHidden(brow.modelData.id + "/" + modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            Section {
                title: i18n.tr("Show")
                icon: "visibility"
                Line { label: i18n.tr("Web apps under each profile"); Toggle { on: root.opt("show_web_apps", true); onPicked: root.setSetting("show_web_apps", !on) } }
                Note { text: i18n.tr("Web apps in the app launcher: DMS Settings → Plugins → Web apps. Label them by profile, or hide them there.") }
                Line { label: i18n.tr("Private window button"); Toggle { on: root.opt("show_private", true); onPicked: root.setSetting("show_private", !on) } }
                Line { label: i18n.tr("Keyboard hints"); Toggle { on: root.opt("show_hints", true); onPicked: root.setSetting("show_hints", !on) } }
                Line { label: i18n.tr("Which app the link came from"); Toggle { on: root.opt("show_source", true); onPicked: root.setSetting("show_source", !on) } }
            }

            Section {
                title: i18n.tr("Look")
                icon: "palette"
                Line {
                    label: i18n.tr("Cards")
                    Segmented {
                        value: root.opt("density", "comfortable")
                        options: [{ v: "comfortable", t: i18n.tr("Roomy") }, { v: "compact", t: i18n.tr("Compact") }]
                        onPicked: v => root.setSetting("density", v)
                    }
                }
                Note { text: i18n.tr("Colors and fonts follow DMS and your wallpaper. Glass follows DMS too: popup transparency and Background blur, in DMS Settings → Theme → Surfaces.") }
            }

            Section {
                title: i18n.tr("Remembered sites")
                icon: "bookmark"
                Note { visible: root.remembered.length === 0; text: i18n.tr("None yet. When a link asks, press R to always open that site in the profile you pick.") }
                Repeater {
                    model: root.remembered
                    RowLayout {
                        id: siteRow
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 12
                        Item {
                            implicitWidth: 20; implicitHeight: 20
                            Image {
                                id: siteFav
                                anchors.fill: parent
                                source: root.favicons[siteRow.modelData.host] ? "file://" + root.favicons[siteRow.modelData.host] : ""
                                sourceSize: Qt.size(40, 40)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: root.hasIcons && siteFav.status !== Image.Ready
                                text: "public"; font.family: root.icons; font.pixelSize: 18; color: root.dim
                            }
                        }
                        Text {
                            text: modelData.host
                            font.family: root.font; font.pixelSize: 15; font.weight: Font.Medium
                            color: root.ink
                        }
                        Text {
                            Layout.fillWidth: true
                            text: (i18n.rtl ? "← " : "→ ") + root.browserName(modelData.browser) + " · " + root.profileName(modelData.browser, modelData.profile)
                            horizontalAlignment: Text.AlignLeft
                            elide: Text.ElideRight
                            font.family: root.font; font.pixelSize: 14
                            color: root.dim
                        }
                        Chip { text: i18n.tr("Forget"); icon: "close"; on: false; onPicked: root.forget(modelData.host) }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 4
                text: i18n.tr("Changes save as you go · Esc goes back")
                font.family: root.font; font.pixelSize: 13
                color: root.dim
            }
        }
    }

    component Section: Rectangle {
        id: sec
        property string title
        property string icon
        default property alias items: col.data
        Layout.fillWidth: true
        implicitHeight: col.implicitHeight + 40
        radius: 22
        color: root.alpha(root.card, 0.7)
        border.width: 1
        border.color: root.alpha(root.outline, 0.6)
        ColumnLayout {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
            spacing: 12
            RowLayout {
                spacing: 10
                Text { visible: root.hasIcons; text: sec.icon; font.family: root.icons; font.pixelSize: 20; color: root.primary }
                Text {
                    text: sec.title
                    font.family: root.font; font.pixelSize: 17; font.weight: Font.DemiBold
                    color: root.ink
                }
            }
        }
    }

    component Line: RowLayout {
        property string label
        default property alias control: slot.data
        Layout.fillWidth: true
        spacing: 16
        Text {
            Layout.fillWidth: true
            text: parent.label
            font.family: root.font; font.pixelSize: 15
            color: root.ink
        }
        Item { id: slot; implicitWidth: childrenRect.width; implicitHeight: childrenRect.height }
    }

    component Note: Text {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.family: root.font; font.pixelSize: 13
        color: root.dim
    }

    component Toggle: Rectangle {
        id: tg
        property bool on
        signal picked()
        width: 50; height: 28; radius: 14
        color: on ? root.primary : root.alpha(root.cardHi, 0.9)
        border.width: on ? 0 : 1
        border.color: root.outline
        Behavior on color { ColorAnimation { duration: 160 } }
        Rectangle {
            width: tg.on ? 20 : 16; height: width; radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: tg.on !== i18n.rtl ? parent.width - width - (tg.on ? 4 : 6) : (tg.on ? 4 : 6)
            color: tg.on ? root.inkOnPrimary : root.dim
            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 180 } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: tg.picked() }
    }

    component Segmented: Rectangle {
        id: seg
        property var options: []
        property var value
        signal picked(var v)
        implicitWidth: segRow.implicitWidth + 8
        implicitHeight: 38
        radius: 19
        color: root.alpha(root.surface, 0.6)
        Row {
            id: segRow
            anchors.centerIn: parent
            spacing: 2
            Repeater {
                model: seg.options
                Rectangle {
                    required property var modelData
                    readonly property bool on: modelData.v === seg.value
                    width: segText.implicitWidth + 26; height: 30; radius: 15
                    color: on ? root.primaryContainer : (segHover.hovered ? root.alpha(root.cardHi, 0.8) : "transparent")
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Text {
                        id: segText
                        anchors.centerIn: parent
                        text: modelData.t
                        font.family: root.font; font.pixelSize: 13; font.weight: on ? Font.DemiBold : Font.Medium
                        color: on ? root.inkOnPrimaryContainer : root.dim
                    }
                    HoverHandler { id: segHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: seg.picked(modelData.v) }
                }
            }
        }
    }

    component Chip: Rectangle {
        id: chip
        property string text
        property string icon
        property string dot
        property bool on
        signal picked()
        width: chipRow2.implicitWidth + 24
        height: 32
        radius: 16
        color: on ? root.primaryContainer : (chipHover.hovered ? root.alpha(root.cardHi, 0.9) : "transparent")
        border.width: on ? 0 : 1
        border.color: root.outline
        Behavior on color { ColorAnimation { duration: 150 } }
        Row {
            id: chipRow2
            anchors.centerIn: parent
            spacing: 7
            Rectangle {
                visible: !!chip.dot
                width: 10; height: 10; radius: 5
                anchors.verticalCenter: parent.verticalCenter
                color: chip.dot || "transparent"
            }
            Text {
                visible: !!chip.icon && root.hasIcons
                text: chip.icon
                anchors.verticalCenter: parent.verticalCenter
                font.family: root.icons; font.pixelSize: 16
                color: chip.on ? root.inkOnPrimaryContainer : root.dim
            }
            Text {
                text: chip.text
                anchors.verticalCenter: parent.verticalCenter
                font.family: root.font; font.pixelSize: 13; font.weight: chip.on ? Font.DemiBold : Font.Medium
                color: chip.on ? root.inkOnPrimaryContainer : root.dim
            }
        }
        HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: chip.picked() }
    }

    // A Phosphor duotone icon; falls back to a Material glyph, then to nothing
    component DuoIcon: Item {
        id: di
        property string name
        property string fallback        // Material Symbols glyph
        property color color: root.dim
        property int size: 20
        visible: root.hasDuo || (root.hasIcons && fallback !== "")
        width: size; height: size
        Text {
            anchors.centerIn: parent
            visible: root.hasDuo
            text: root.hasDuo ? root.duo[di.name][0] : ""
            font.family: duoFont.name; font.pixelSize: di.size
            color: di.color; opacity: 0.2
        }
        Text {
            anchors.centerIn: parent
            text: root.hasDuo ? root.duo[di.name][1] : di.fallback
            font.family: root.hasDuo ? duoFont.name : root.icons
            font.pixelSize: di.size
            color: di.color
        }
    }

    component RoundButton: Rectangle {
        id: rb
        property string glyph
        property string fallback
        signal picked()
        width: 32; height: 32; radius: 16
        opacity: enabled ? 1 : 0.3
        color: rbHover.hovered && enabled ? root.cardHi : "transparent"
        Text {
            anchors.centerIn: parent
            text: root.hasIcons ? rb.glyph : rb.fallback
            font.family: root.hasIcons ? root.icons : root.font
            font.pixelSize: 18
            color: root.dim
        }
        HoverHandler { id: rbHover; cursorShape: rb.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler { enabled: rb.enabled; onTapped: rb.picked() }
    }

    component Slider: Item {
        id: sl
        property real from: 0
        property real to: 100
        property real value: 50
        signal moved(int v)
        signal done(int v)
        width: 240; height: 28
        readonly property real frac: (value - from) / (to - from)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 6; radius: 3
            color: root.alpha(root.cardHi, 0.9)
            Rectangle { width: parent.width * sl.frac; height: parent.height; radius: 3; color: root.primary }
        }
        Rectangle {
            width: 22; height: 22; radius: 11
            anchors.verticalCenter: parent.verticalCenter
            x: sl.frac * (sl.width - width)
            color: root.primary
            border.width: 3
            border.color: root.surface
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function at(mx) { return Math.round(sl.from + Math.max(0, Math.min(1, mx / sl.width)) * (sl.to - sl.from)) }
            onPressed: m => sl.moved(at(m.x))
            onPositionChanged: m => { if (pressed) sl.moved(at(m.x)) }
            onReleased: m => sl.done(at(m.x))
        }
    }
}
