import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash

// Title bars: a dash tab (also the launcher's "Title bars"). It starts with the window
// you used last, because that's the one with the problem: two bars, or none. Every
// change is saved by /usr/bin/hyprbars-toggle, works at once (it reloads Hyprland's
// config, the same path as a login) and can be undone from the bar on top.
// DMS itself is not changed: this is a plugin, and it only runs hyprbars-toggle.
DashTabComponent {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("titleBars", s);
    }

    property var st: ({
            global: "auto",
            side: "right",
            buttons: [],
            catalog: [],
            windows: [],
            saved: []
        })
    property bool ready: false
    property bool failed: false
    property var queue: []
    property var undo: null

    readonly property var lastWindow: (st.windows || []).find(w => w.last) || null
    readonly property var otherWindows: (st.windows || []).filter(w => !w.last)
    readonly property var savedClosed: (st.saved || []).filter(s => !s.open)
    readonly property bool barsOff: st.global === "off"
    readonly property var modes: ["auto", "bar", "nobar"]
    readonly property var globals: ["auto", "all", "off"]

    implicitHeight: Math.max(DashMetrics.tabMinHeight, column.implicitHeight + Theme.spacingL * 2)

    onLiveChanged: {
        if (live)
            refresh();
        else
            undo = null;
    }
    Component.onCompleted: refresh()

    function refresh() {
        run(["json"], null);
    }

    // One command at a time, in order: a quick second click is never lost
    function run(args, undoInfo) {
        queue = queue.concat([{
                args: args,
                undo: undoInfo
            }]);
        next();
    }

    function next() {
        if (proc.running || queue.length === 0)
            return;
        const job = queue[0];
        queue = queue.slice(1);
        proc.pendingUndo = job.undo;
        proc.command = ["hyprbars-toggle"].concat(job.args);
        proc.running = true;
    }

    function applyState(text) {
        try {
            st = JSON.parse(text);
            ready = true;
            failed = false;
        } catch (e) {
            failed = true;
        }
    }

    Process {
        id: proc
        property var pendingUndo: null
        stdout: StdioCollector {
            onStreamFinished: root.applyState(text)
        }
        onExited: code => {
            if (code !== 0)
                root.failed = true;
            else if (pendingUndo) {
                root.undo = pendingUndo;
                undoTimer.restart();
            }
            pendingUndo = null;
            root.next();
        }
    }

    Timer {
        id: undoTimer
        interval: 15000
        onTriggered: root.undo = null
    }

    // Windows opening, closing or changing title while the tab is open
    Timer {
        id: refreshSoon
        interval: 400
        onTriggered: root.refresh()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (root.live && ["openwindow", "closewindow", "windowtitlev2", "movewindowv2"].includes(event.name))
                refreshSoon.restart();
        }
    }

    // ── Names people know: the app's own name and icon, not its class ──

    function entryFor(cls, title) {
        if (title)
            return DesktopEntries.heuristicLookup(title);
        return DesktopEntries.heuristicLookup(Paths.moddedAppId(cls));
    }

    function prettyClass(cls) {
        const last = String(cls).split(".").pop().replace(/[-_]+/g, " ").trim();
        return last ? last.charAt(0).toUpperCase() + last.slice(1) : cls;
    }

    // Web apps (chrome-<id>-Default and the like) are named by their window title
    function isWebApp(cls) {
        return /^(chrome|chromium|brave|msedge|vivaldi|helium|thorium)-.*-(Default|Profile_\d+)$/.test(cls) || /^crx_/.test(cls);
    }

    function nameOf(cls, title, windowTitle) {
        if (title)
            return title;
        const e = entryFor(cls, "");
        if (e && e.name && !Paths.isDmsAppId(cls))
            return e.name;
        if (Paths.isDmsAppId(cls) || /^(dev\.duxlabs\.|com\.danklinux\.)/.test(cls))
            return windowTitle ? "DMS " + windowTitle : "DMS";
        if (isWebApp(cls) && windowTitle)
            return windowTitle;
        return prettyClass(cls);
    }

    function iconOf(cls, title) {
        const e = entryFor(cls, title);
        if (title && e && e.icon)
            return Paths.themedIconPath(e.icon);
        return Paths.getAppIcon(cls, e) || "";
    }

    function detailOf(w, name) {
        if (w.count > 1)
            return t("%1 windows").arg(w.count);
        if (w.windowTitle && w.windowTitle !== name)
            return w.windowTitle;
        return "";
    }

    function modeWord(m) {
        return m === "bar" ? t("Show") : (m === "nobar" ? t("Hide") : t("Auto"));
    }

    function hintFor(w) {
        if (root.barsOff)
            return t("Title bars are off for every window.");
        if (w.mode === "bar")
            return t("This app always has a title bar.");
        if (w.mode === "nobar")
            return t("This app never has a title bar.");
        if (w.inherited)
            return t("Set for every %1 window: %2.").arg(prettyClass(w.class)).arg(modeWord(w.inherited));
        if (w.default === "bar")
            return t("Auto: Oni Blue gives this app a title bar.");
        if (w.default === "nobar")
            return t("Auto: no title bar, because this app draws its own.");
        if (root.st.global === "all")
            return t("Auto: a title bar, because All windows is set to On for all.");
        return t("Auto: a title bar only if the app doesn't draw its own.");
    }

    function setMode(w, mode, name) {
        if (mode === w.mode)
            return;
        const words = {
            "auto": t("%1: back to Auto"),
            "bar": t("%1: title bar shown"),
            "nobar": t("%1: title bar hidden")
        };
        run(["set", w.class, mode, w.title || ""], {
            text: words[mode].arg(name),
            args: ["set", w.class, w.mode, w.title || ""]
        });
    }

    function setGlobal(g) {
        if (g === st.global)
            return;
        const words = {
            "auto": t("Auto"),
            "all": t("On for all"),
            "off": t("Off")
        };
        run(["global", g], {
            text: t("All windows: %1").arg(words[g]),
            args: ["global", st.global]
        });
    }

    function resetAll() {
        const back = ["set-many"];
        for (const s of st.saved)
            back.push(s.class, s.mode, s.title || "");
        run(["reset"], {
            text: t("Every app is back to Auto"),
            args: back
        });
    }

    // Buttons as you see them, left to right. The file lists them from the corner in,
    // so close stays in the corner when you switch sides.
    function visualButtons() {
        const b = (st.buttons || []).slice();
        return st.side === "left" ? b : b.reverse();
    }

    function saveVisual(list) {
        const fileOrder = st.side === "left" ? list : list.slice().reverse();
        run(["buttons", fileOrder.join(",")], {
            text: t("Buttons changed"),
            args: ["buttons", (st.buttons || []).join(",")]
        });
    }

    function moveButton(i, d) {
        const v = visualButtons();
        const j = i + d;
        if (j < 0 || j >= v.length)
            return;
        const t = v[i];
        v[i] = v[j];
        v[j] = t;
        saveVisual(v);
    }

    function setSide(side) {
        if (side === st.side)
            return;
        run(["side", side], {
            text: side === "left" ? t("Buttons on the left") : t("Buttons on the right"),
            args: ["side", st.side]
        });
    }

    function labelOfButton(id) {
        const c = (st.catalog || []).find(x => x.id === id);
        return c ? t(c.label) : id;
    }

    // The button's DMS color: its glyph takes it under the cursor (general.lua)
    function buttonColor(id) {
        return ({ close: Theme.error, maximize: Theme.primary, float: Theme.tertiary, fullscreen: Theme.secondary })[id] || Theme.surfaceText;
    }

    // Phosphor code points, as in general.lua: x, square, browsers, corners-out
    function glyphOf(id) {
        return ({ close: "\ue4f6", maximize: "\ue45e", float: "\ue0f6", fullscreen: "\ue1d0" })[id] || "";
    }

    // ── Pieces ──

    component Card: Rectangle {
        default property alias content: inner.data
        property alias spacing: inner.spacing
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

    component Heading: StyledText {
        color: Theme.surfaceText
        font.pixelSize: Theme.fontSizeLarge
        font.weight: 600
    }

    component Note: StyledText {
        width: parent ? parent.width : implicitWidth
        wrapMode: Text.WordWrap
        color: Theme.surfaceTextMedium
        font.pixelSize: Theme.fontSizeSmall
    }

    component AppIcon: Item {
        property string source
        property int size: 32
        width: size
        height: size

        Image {
            id: img
            anchors.fill: parent
            source: parent.source
            sourceSize.width: parent.size * 2
            sourceSize.height: parent.size * 2
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            visible: status === Image.Ready
        }
        DIcon {
            anchors.centerIn: parent
            visible: img.status !== Image.Ready
            name: "web_asset"
            size: parent.size * 0.8
            color: Theme.surfaceTextMedium
        }
    }

    component ModePicker: DButtonGroup {
        property var win
        property string name
        arrowKeysSelect: false
        enabled: !root.barsOff
        opacity: enabled ? 1 : 0.5
        model: [root.t("Auto"), root.t("Show"), root.t("Hide")]
        currentIndex: Math.max(0, root.modes.indexOf(win ? win.mode : "auto"))
        onSelectionChanged: (index, selected) => {
            if (selected && win)
                root.setMode(win, root.modes[index], name);
        }
    }

    component Badge: Rectangle {
        property string text
        width: badgeText.implicitWidth + Theme.spacingM * 2
        height: badgeText.implicitHeight + Theme.spacingXS * 2
        radius: height / 2
        color: Theme.primaryContainer

        StyledText {
            id: badgeText
            anchors.centerIn: parent
            text: parent.text
            color: Theme.onPrimaryContainer
            font.pixelSize: Theme.fontSizeSmall
            font.weight: 600
        }
    }

    // One open app: icon, name, what it shows, and Auto / Show / Hide
    component WindowRow: Item {
        id: row
        property var win
        readonly property string name: root.nameOf(win.class, win.title, win.windowTitle)
        readonly property string detail: root.detailOf(win, name)
        width: parent ? parent.width : 0
        height: Math.max(rowPicker.height, rowText.implicitHeight) + Theme.spacingS * 2

        AppIcon {
            id: rowIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            size: 28
            source: root.iconOf(row.win.class, row.win.title)
        }
        Column {
            id: rowText
            anchors.left: rowIcon.right
            anchors.leftMargin: Theme.spacingM
            anchors.right: rowPicker.left
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Row {
                width: parent.width
                spacing: Theme.spacingS
                StyledText {
                    width: Math.min(implicitWidth, parent.width - (rowBadge.visible ? rowBadge.width + parent.spacing : 0))
                    elide: Text.ElideRight
                    text: row.name
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeMedium
                }
                Badge {
                    id: rowBadge
                    visible: row.win.mode !== "auto"
                    text: root.t("Changed")
                }
            }
            StyledText {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                text: row.detail
                color: Theme.surfaceTextMedium
                font.pixelSize: Theme.fontSizeSmall
            }
        }
        ModePicker {
            id: rowPicker
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            size: "small"
            win: row.win
            name: row.name
        }
    }

    Flickable {
        anchors.fill: parent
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
                height: Math.max(headText.implicitHeight, pickButton.height)

                Column {
                    id: headText
                    anchors.left: parent.left
                    anchors.right: pickButton.left
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingXS

                    StyledText {
                        text: root.t("Title bars")
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeXXLarge
                        font.weight: 600
                    }
                    Note {
                        text: root.t("The strip on top of a window with its name and the close button. Changes work at once.")
                        font.pixelSize: Theme.fontSizeMedium
                    }
                }
                DButton {
                    id: pickButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    variant: "tonal"
                    iconName: "ads_click"
                    text: root.t("Click a window")
                    tooltipText: root.t("Pick any window on screen. Esc cancels.")
                    onClicked: Quickshell.execDetached(["hyprbars-toggle", "pick"])
                }
            }

            // ── Undo, or a problem ──
            Rectangle {
                width: parent.width
                visible: root.undo !== null || root.failed
                height: visible ? undoRow.height + Theme.spacingS * 2 : 0
                radius: Theme.cornerRadiusL
                color: root.failed ? Theme.errorContainer : Theme.primaryContainer

                Item {
                    id: undoRow
                    x: Theme.spacingL
                    width: parent.width - Theme.spacingL * 2
                    height: Math.max(undoText.implicitHeight, undoButton.height)
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        id: undoText
                        anchors.left: parent.left
                        anchors.right: undoButton.left
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.WordWrap
                        text: root.failed ? root.t("Title bars could not be read or saved. Try again.") : (root.undo ? root.undo.text : "")
                        color: root.failed ? Theme.surfaceText : Theme.onPrimaryContainer
                        font.pixelSize: Theme.fontSizeMedium
                    }
                    DButton {
                        id: undoButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "text"
                        iconName: root.failed ? "refresh" : "undo"
                        text: root.failed ? root.t("Try again") : root.t("Undo")
                        onClicked: {
                            if (root.failed) {
                                root.refresh();
                                return;
                            }
                            const u = root.undo;
                            root.undo = null;
                            if (u)
                                root.run(u.args, null);
                        }
                    }
                }
            }

            // ── Off everywhere: say so first ──
            Rectangle {
                width: parent.width
                visible: root.barsOff
                height: visible ? offRow.height + Theme.spacingS * 2 : 0
                radius: Theme.cornerRadiusL
                color: Theme.surfaceContainerHigh

                Item {
                    id: offRow
                    x: Theme.spacingL
                    width: parent.width - Theme.spacingL * 2
                    height: Math.max(offText.implicitHeight, offButton.height)
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        id: offText
                        anchors.left: parent.left
                        anchors.right: offButton.left
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.WordWrap
                        text: root.t("Title bars are off for every window. Your app choices come back when you turn them on.")
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeMedium
                    }
                    DButton {
                        id: offButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "filled"
                        text: root.t("Turn on")
                        onClicked: root.setGlobal("auto")
                    }
                }
            }

            // ── This window: the one you were just using ──
            Card {
                id: thisCard
                visible: root.lastWindow !== null
                readonly property var win: root.lastWindow || ({
                        class: "",
                        title: "",
                        windowTitle: "",
                        count: 0,
                        mode: "auto"
                    })
                readonly property string name: root.nameOf(win.class, win.title, win.windowTitle)

                StyledText {
                    text: root.t("This window")
                    color: Theme.surfaceTextMedium
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: 600
                }
                Item {
                    width: parent.width
                    height: Math.max(thisIcon.height, thisText.implicitHeight)

                    AppIcon {
                        id: thisIcon
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        size: 40
                        source: root.iconOf(thisCard.win.class, thisCard.win.title)
                    }
                    Column {
                        id: thisText
                        anchors.left: thisIcon.right
                        anchors.leftMargin: Theme.spacingM
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Row {
                            width: parent.width
                            spacing: Theme.spacingS
                            StyledText {
                                width: Math.min(implicitWidth, parent.width - (thisBadge.visible ? thisBadge.width + parent.spacing : 0))
                                elide: Text.ElideRight
                                text: thisCard.name
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: 600
                            }
                            Badge {
                                id: thisBadge
                                anchors.verticalCenter: parent.verticalCenter
                                visible: thisCard.win.mode !== "auto"
                                text: root.t("Changed")
                            }
                        }
                        StyledText {
                            width: parent.width
                            visible: text !== ""
                            elide: Text.ElideRight
                            text: root.detailOf(thisCard.win, thisCard.name)
                            color: Theme.surfaceTextMedium
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }
                ModePicker {
                    width: parent.width
                    fillWidth: true
                    win: root.lastWindow
                    name: thisCard.name
                }
                Note {
                    text: root.hintFor(thisCard.win) + (root.barsOff ? "" : " " + (thisCard.win.title ? root.t("Saved for windows named “%1”.").arg(thisCard.win.title) : (thisCard.win.count > 1 ? root.t("Saved for all %1 of its windows.").arg(thisCard.win.count) : root.t("Saved for every window of this app."))))
                }
            }

            // ── Every other open window ──
            Card {
                visible: root.ready
                Heading {
                    text: root.lastWindow ? root.t("Other open windows") : root.t("Open windows")
                }
                Note {
                    visible: root.otherWindows.length === 0
                    text: root.lastWindow ? root.t("No other windows are open.") : root.t("No windows are open. Open an app, then come back here.")
                    font.pixelSize: Theme.fontSizeMedium
                }
                Column {
                    width: parent.width
                    visible: root.otherWindows.length > 0
                    spacing: 0
                    Repeater {
                        model: root.otherWindows
                        delegate: WindowRow {
                            required property var modelData
                            win: modelData
                        }
                    }
                }
                Note {
                    visible: root.otherWindows.length > 0
                    text: root.t("Auto: a title bar only if the app doesn't draw its own. Show and Hide always win.")
                }
            }

            // ── Choices for apps that aren't open ──
            Card {
                visible: root.savedClosed.length > 0
                Heading {
                    text: root.t("Not open now")
                }
                Note {
                    text: root.t("Choices you made for apps that are closed or gone. Reset sets one back to Auto.")
                }
                Repeater {
                    model: root.savedClosed
                    delegate: Item {
                        id: savedRow
                        required property var modelData
                        readonly property string name: root.nameOf(modelData.class, modelData.title, "")
                        width: parent ? parent.width : 0
                        height: Math.max(resetOne.height, savedText.implicitHeight) + Theme.spacingXS * 2

                        AppIcon {
                            id: savedIcon
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            size: 28
                            source: root.iconOf(savedRow.modelData.class, savedRow.modelData.title)
                        }
                        Column {
                            id: savedText
                            anchors.left: savedIcon.right
                            anchors.leftMargin: Theme.spacingM
                            anchors.right: resetOne.left
                            anchors.rightMargin: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            StyledText {
                                width: parent.width
                                elide: Text.ElideRight
                                text: savedRow.name
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                            }
                            StyledText {
                                width: parent.width
                                elide: Text.ElideRight
                                text: (savedRow.modelData.mode === "bar" ? root.t("Show") : root.t("Hide")) + "  ·  " + savedRow.modelData.class
                                color: Theme.surfaceTextMedium
                                font.pixelSize: Theme.fontSizeSmall
                            }
                        }
                        DButton {
                            id: resetOne
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            variant: "outlined"
                            text: root.t("Reset")
                            onClicked: root.run(["set", savedRow.modelData.class, "auto", savedRow.modelData.title || ""], {
                                text: root.t("%1: back to Auto").arg(savedRow.name),
                                args: ["set", savedRow.modelData.class, savedRow.modelData.mode, savedRow.modelData.title || ""]
                            })
                        }
                    }
                }
            }

            // ── All windows ──
            Card {
                Heading {
                    text: root.t("All windows")
                }
                DButtonGroup {
                    width: parent.width
                    fillWidth: true
                    arrowKeysSelect: false
                    model: [root.t("Auto"), root.t("On for all"), root.t("Off")]
                    currentIndex: Math.max(0, root.globals.indexOf(root.st.global))
                    onSelectionChanged: (index, selected) => {
                        if (selected)
                            root.setGlobal(root.globals[index]);
                    }
                }
                Note {
                    text: root.st.global === "all" ? root.t("Every window gets a title bar, even apps that draw their own. Apps set to Hide still have none.") : (root.st.global === "off" ? root.t("No title bars anywhere. Your app choices are kept for later.") : root.t("Recommended. Each app gets a title bar only when it needs one, so you never see two."))
                }
                Item {
                    width: parent.width
                    visible: (root.st.saved || []).length > 0
                    height: visible ? Math.max(resetAllText.implicitHeight, resetAll.height) : 0

                    StyledText {
                        id: resetAllText
                        anchors.left: parent.left
                        anchors.right: resetAll.left
                        anchors.rightMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.WordWrap
                        text: (root.st.saved || []).length === 1 ? root.t("You set 1 app yourself.") : root.t("You set %1 apps yourself.").arg((root.st.saved || []).length)
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeMedium
                    }
                    DButton {
                        id: resetAll
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "outlined"
                        iconName: "restart_alt"
                        text: root.t("Reset all to Auto")
                        onClicked: root.resetAll()
                    }
                }
            }

            // ── Buttons ──
            // Left and right here are the window's real sides, so this card never mirrors
            Card {
                id: buttonsCard
                LayoutMirroring.enabled: false
                LayoutMirroring.childrenInherit: true
                readonly property var visual: root.visualButtons()
                readonly property var missing: (root.st.catalog || []).filter(c => !(root.st.buttons || []).includes(c.id))

                Heading {
                    text: root.t("Buttons")
                }

                // A window, drawn small, with the bar as it will look
                Rectangle {
                    width: parent.width
                    height: previewBar.height + 28
                    radius: Theme.cornerRadius
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.outlineVariant
                    clip: true

                    Rectangle {
                        id: previewBar
                        x: 1
                        y: 1
                        width: parent.width - 2
                        height: 38
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainer  // the real bar's color (general.lua)

                        Row {
                            id: previewButtons
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: root.st.side === "left" ? undefined : parent.right
                            anchors.left: root.st.side === "left" ? parent.left : undefined
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 10
                            Repeater {
                                model: buttonsCard.visual
                                // The same bare Phosphor Thin glyphs the real bar draws, with its hover color
                                delegate: Text {
                                    required property var modelData
                                    width: 22
                                    height: 22
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: root.glyphOf(modelData)
                                    font.family: "Phosphor-Thin"
                                    font.pixelSize: 21
                                    color: glyphHover.hovered ? root.buttonColor(modelData) : Theme.surfaceText
                                    HoverHandler { id: glyphHover }
                                }
                            }
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: root.st.side === "left" ? previewButtons.right : parent.left
                            anchors.leftMargin: root.st.side === "left" && buttonsCard.visual.length > 0 ? 16 : 16
                            anchors.right: root.st.side === "left" ? parent.right : previewButtons.left
                            anchors.rightMargin: 16
                            elide: Text.ElideRight
                            text: thisCard.visible ? thisCard.name : root.t("Window title")
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeMedium
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: sideGroup.height

                    StyledText {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.t("Side")
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeMedium
                    }
                    DButtonGroup {
                        id: sideGroup
                        anchors.right: parent.right
                        arrowKeysSelect: false
                        model: [root.t("Left"), root.t("Right")]
                        currentIndex: root.st.side === "left" ? 0 : 1
                        onSelectionChanged: (index, selected) => {
                            if (selected)
                                root.setSide(index === 0 ? "left" : "right");
                        }
                    }
                }

                // The buttons in the order you see them, with move and remove
                Flow {
                    width: parent.width
                    spacing: Theme.spacingS
                    Repeater {
                        model: buttonsCard.visual
                        delegate: Rectangle {
                            id: chip
                            required property var modelData
                            required property int index
                            height: 40
                            width: chipRow.width + Theme.spacingS * 2
                            radius: height / 2
                            color: Theme.surfaceContainerHigh

                            Row {
                                id: chipRow
                                anchors.centerIn: parent
                                spacing: 2
                                DActionButton {
                                    iconName: "chevron_left"
                                    enabled: chip.index > 0
                                    opacity: enabled ? 1 : 0.3
                                    tooltipText: root.t("Move left")
                                    onClicked: root.moveButton(chip.index, -1)
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14
                                    height: 14
                                    radius: 5
                                    color: root.buttonColor(chip.modelData)
                                }
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    leftPadding: Theme.spacingXS
                                    rightPadding: Theme.spacingXS
                                    text: root.labelOfButton(chip.modelData)
                                    color: Theme.surfaceText
                                    font.pixelSize: Theme.fontSizeMedium
                                }
                                DActionButton {
                                    iconName: "chevron_right"
                                    enabled: chip.index < buttonsCard.visual.length - 1
                                    opacity: enabled ? 1 : 0.3
                                    tooltipText: root.t("Move right")
                                    onClicked: root.moveButton(chip.index, 1)
                                }
                                DActionButton {
                                    iconName: "close"
                                    tooltipText: root.t("Remove")
                                    onClicked: root.saveVisual(buttonsCard.visual.filter(id => id !== chip.modelData))
                                }
                            }
                        }
                    }
                    Repeater {
                        model: buttonsCard.missing
                        delegate: DButton {
                            required property var modelData
                            variant: "tonal"
                            iconName: "add"
                            text: root.t(modelData.label)
                            onClicked: {
                                const v = buttonsCard.visual.slice();
                                // A new button goes next to the others, away from the corner
                                if (root.st.side === "left")
                                    v.push(modelData.id);
                                else
                                    v.unshift(modelData.id);
                                root.saveVisual(v);
                            }
                        }
                    }
                }
                Note {
                    text: buttonsCard.visual.length === 0 ? root.t("No buttons. Close a window with Alt+F4 or Super+Q.") : root.t("Close sits in the corner. People coming from Windows usually keep the buttons on the right.")
                }
            }
        }
    }
}
