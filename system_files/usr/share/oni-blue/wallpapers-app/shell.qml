// Oni Blue: Wallpapers. Add, sort, group and pick your own wallpapers, without
// touching files. Opened by /usr/libexec/oni-blue/wallpapers, which does all the work
// (this window only shows and asks): `wallpapers list` for what's there, `thumbs` for
// thumbnails, `analyze` before adding, and one command per change.
// Colors and fonts come from DMS (~/.cache/dms), so it follows the wallpaper. Its glass
// is DMS's Window opacity, like any app window. Nothing here writes DMS's files.
//
// Keys: arrows move, Shift+arrows select more, Space selects, Ctrl+A all; D dark,
// L light, A (or B) both; P pause or resume; G group; Enter use now; Delete to the
// Trash; Ctrl+Z undo; Ctrl+O add pictures; Ctrl+F search; Esc closes what's open.
//
// Testing (docs/MAINTAINING.md → Wallpapers app): ONI_WALLPAPERS_CMD swaps the helper,
// ONI_WALLPAPERS_SHOT=<png> saves a picture of the window and quits, and
// ONI_WALLPAPERS_DEMO='{"view": "dark", "select": [...], "menu": true, ...}' sets the scene.
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    readonly property string helper: Quickshell.env("ONI_WALLPAPERS_CMD") || "/usr/libexec/oni-blue/wallpapers"
    readonly property var demo: { try { return JSON.parse(Quickshell.env("ONI_WALLPAPERS_DEMO") || "{}") } catch (e) { return {} } }
    readonly property string runDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"

    // ---- what the helper says (wallpapers list) -----------------------------------
    property var st: ({})
    property bool loaded: false
    readonly property var pics: st.pictures || []
    readonly property var groups: st.groups || []
    readonly property var dmsSt: st.dms || ({})
    readonly property bool perMode: dmsSt.perMode !== false
    readonly property string mode: dmsSt.mode || "dark"
    readonly property string otherMode: mode === "dark" ? "light" : "dark"
    property var byId: ({})
    Process {
        id: listProc
        command: [root.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const lines = text.trim().split("\n")
                    const s = JSON.parse(lines[lines.length - 1])
                    const m = {}
                    for (const p of s.pictures || []) m[p.id] = p
                    root.keepScroll()
                    root.byId = m
                    root.st = s
                    root.loaded = true
                    root.pruneSelection()
                    root.restoreScroll()
                    root.startThumbs()
                } catch (e) { console.warn("wallpapers list: " + e) }
                if (root.reloadAgain) { root.reloadAgain = false; reloadSoon.restart() }
            }
        }
    }
    property bool reloadAgain: false
    function reload() { if (listProc.running) reloadAgain = true; else listProc.running = true }
    Timer { id: reloadSoon; interval: 350; onTriggered: root.reload() }
    Component.onCompleted: {
        reload()
        const add = Quickshell.env("ONI_WALLPAPERS_ADD") || ""
        if (add) { try { startAdd(JSON.parse(add)) } catch (e) {} }
    }

    // Started again while open (the launcher, or files from Files): the helper calls this
    IpcHandler {
        target: "wallpapers"
        function open(files: string): void {
            try { const f = JSON.parse(files || "[]"); if (f.length) root.startAdd(f) } catch (e) {}
            root.reload()
        }
    }

    // Files added, renamed or deleted in Files while the window is open: look again
    readonly property string base: st.base || ""
    component Watch: FolderListModel {
        showDirs: true; showDotAndDotDot: false; showHidden: false; showOnlyReadable: false
        sortField: FolderListModel.Unsorted
        onCountChanged: reloadSoon.restart()
    }
    Watch { id: w0; folder: !root.base ? "file:///nonexistent-oni" : "file://" + root.base }
    Watch { id: w1; folder: !root.base ? "file:///nonexistent-oni" : "file://" + root.base + "/Dark" }
    Watch { id: w2; folder: !root.base ? "file:///nonexistent-oni" : "file://" + root.base + "/Light" }
    Watch { id: w3; folder: !root.base ? "file:///nonexistent-oni" : "file://" + root.base + "/Any" }
    Watch { id: w4; folder: !root.base ? "file:///nonexistent-oni" : "file://" + root.base + "/Paused/Dark" }
    Watch { id: w5; folder: !root.base ? "file:///nonexistent-oni" : "file://" + root.base + "/Paused/Light" }
    Watch { id: w6; folder: !root.base ? "file:///nonexistent-oni" : "file://" + root.base + "/Paused/Any" }
    // A rename keeps the count: these catch it
    Connections { target: w1; function onRowsInserted() { reloadSoon.restart() } function onRowsRemoved() { reloadSoon.restart() } }
    Connections { target: w2; function onRowsInserted() { reloadSoon.restart() } function onRowsRemoved() { reloadSoon.restart() } }
    Connections { target: w3; function onRowsInserted() { reloadSoon.restart() } function onRowsRemoved() { reloadSoon.restart() } }
    // DMS changed the wallpaper (rotation, its own picker) or the mode
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/dms/session.json"
        watchChanges: true
        onFileChanged: reloadSoon.restart()
    }

    // ---- thumbnails, made in the background (wallpapers thumbs) -------------------
    property var thumbs: ({})       // id -> path, from the thumbs run
    property var failed: ({})       // id -> true: show the picture itself (Qt may read it)
    property var thumbBuf: ({})
    property bool thumbsAgain: false
    property bool thumbsDone: false
    function startThumbs() {
        const need = pics.some(p => !p.thumb && !thumbs[p.id] && !p.thumbError)
        if (!need) { thumbsDone = true; return }
        if (thumbProc.running) { thumbsAgain = true; return }
        thumbsDone = false
        thumbProc.running = true
    }
    Process {
        id: thumbProc
        command: [root.helper, "thumbs"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const r = JSON.parse(line)
                    if (r.id) {
                        if (r.thumb) root.thumbBuf[r.id] = r.thumb
                        else root.thumbBuf[r.id] = ""
                        if (!flushThumbs.running) flushThumbs.start()
                    }
                } catch (e) {}
            }
        }
        onExited: {
            root.flush()
            root.thumbsDone = true
            if (root.thumbsAgain) { root.thumbsAgain = false; root.startThumbs() }
        }
    }
    Timer { id: flushThumbs; interval: 250; onTriggered: root.flush() }
    function flush() {
        const t = Object.assign({}, thumbs), f = Object.assign({}, failed)
        for (const k in thumbBuf) { if (thumbBuf[k]) t[k] = thumbBuf[k]; else f[k] = true }
        thumbBuf = {}
        thumbs = t
        failed = f
    }
    function thumbOf(p) {
        if (!p) return ""
        const t = thumbs[p.id] || p.thumb
        if (t) return "file://" + t
        if ((failed[p.id] || p.thumbError === "unreadable" || thumbsDone) && p.kind === "image") return "file://" + p.path
        return ""
    }

    // ---- what's shown: one view at a time (sidebar), plus search ------------------
    property string view: demo.view || "all"     // all, dark, light, any, paused, g:<name>, g:
    property string search: ""
    function inView(p, v) {
        switch (v) {
            case "all": return true
            case "dark": return p.shows.dark
            case "light": return p.shows.light
            case "any": return p.look === "any" && !p.paused
            case "paused": return p.paused
        }
        if (v.startsWith("g:")) return (p.group || "").toLowerCase() === v.slice(2).toLowerCase()
        return true
    }
    function countIn(v) { let n = 0; for (const p of pics) if (inView(p, v)) n++; return n }
    readonly property var shown: {
        const q = search.trim().toLowerCase()
        return pics.filter(p => inView(p, view) && (!q || p.name.toLowerCase().includes(q) || (p.group || "").toLowerCase().includes(q)))
    }
    readonly property string viewTitle: {
        switch (view) {
            case "all": return "All wallpapers"
            case "dark": return "In dark mode"
            case "light": return "In light mode"
            case "any": return "Both modes"
            case "paused": return "Paused"
        }
        return view === "g:" ? "Not in a group" : view.slice(2)
    }
    readonly property string viewHint: {
        switch (view) {
            case "all": return "Every wallpaper you have. Dimmed ones are paused."
            case "dark": return "These take turns while your desktop is dark: the Dark ones and the Both ones."
            case "light": return "These take turns while your desktop is light: the Light ones and the Both ones."
            case "any": return "Colorful pictures that suit dark and light mode alike."
            case "paused": return "Kept, but never shown as wallpaper. Resume them any time."
        }
        if (view === "g:") return "Wallpapers you haven't put in a group."
        const g = groups.find(x => "g:" + x.name === view)
        return g && g.paused ? "This group is paused: its pictures stay here, out of rotation." : "Your own group. Pause it to take all of it out of rotation at once."
    }
    readonly property var currentGroup: view.startsWith("g:") && view !== "g:" ? groups.find(x => "g:" + x.name === view) || null : null

    // ---- selection ------------------------------------------------------------------
    property var selected: ({})
    property int selCount: 0
    property string anchorId: ""
    function setSel(s) { selected = s; selCount = Object.keys(s).length }
    function isSel(id) { return selected[id] === true }
    function toggleSel(id) { const s = Object.assign({}, selected); if (s[id]) delete s[id]; else s[id] = true; setSel(s); anchorId = id }
    function selectOnly(id) { const s = {}; s[id] = true; setSel(s); anchorId = id }
    function selectRange(id) {
        const a = shown.findIndex(p => p.id === anchorId), b = shown.findIndex(p => p.id === id)
        if (a < 0 || b < 0) { selectOnly(id); return }
        const s = Object.assign({}, selected)
        for (let i = Math.min(a, b); i <= Math.max(a, b); i++) s[shown[i].id] = true
        setSel(s)
    }
    function selectAll() { const s = {}; for (const p of shown) s[p.id] = true; setSel(s) }
    function clearSel() { setSel({}) }
    function pruneSelection() {
        const s = {}
        for (const k in selected) if (byId[k]) s[k] = true
        if (Object.keys(s).length !== selCount) setSel(s)
    }
    // What a key or button acts on: the selection, else the focused picture
    function targets() {
        const ids = Object.keys(selected).filter(k => byId[k])
        if (ids.length) return ids
        const p = grid.currentItem ? grid.currentItem.pic : null
        return p ? [p.id] : []
    }
    readonly property var selPics: { const a = []; for (const k in selected) if (byId[k]) a.push(byId[k]); return a }
    readonly property var one: selPics.length === 1 ? selPics[0] : null

    // ---- doing things ------------------------------------------------------------------
    property bool busy: actProc.running
    property var lastUndo: null
    function act(args, after) {
        if (actProc.running) return
        actProc.after = after || null
        actProc.command = [helper].concat(args)
        actProc.running = true
    }
    Process {
        id: actProc
        property var after: null
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {}
                try { const l = text.trim().split("\n"); r = JSON.parse(l[l.length - 1]) } catch (e) { r = { ok: false, message: "Something went wrong. Nothing was lost." } }
                if (actProc.after) actProc.after(r)
                else root.done(r)
                root.reload()
            }
        }
    }
    function done(r, extra) {
        if (r.undo && r.undo.length) lastUndo = r.undo
        let msg = r.message || ""
        for (const w of r.wallpaper || []) {
            if (w.error) msg += " " + w.error
            else if (w.when === "later") msg += " The " + w.mode + " mode wallpaper changes next time you switch."
        }
        toast.show(msg, r.ok === false, r.undo && r.undo.length ? "Undo" : "", r.undo && r.undo.length ? () => root.undo() : null)
    }
    function setLook(look) {
        const ids = targets()
        if (!ids.length) return
        act(["look", look].concat(ids))
    }
    function togglePause() {
        const ids = targets()
        if (!ids.length) return
        const allPaused = ids.every(i => byId[i] && byId[i].paused)
        act([allPaused ? "resume" : "pause"].concat(ids))
    }
    function trash() {
        const ids = targets()
        if (!ids.length) return
        act(["trash"].concat(ids), r => { root.done(r); root.clearSel() })
    }
    function undo() {
        if (!lastUndo) return
        undoFile.setText(JSON.stringify(lastUndo))
        lastUndo = null
        act(["restore", undoFile.path])
    }
    FileView { id: undoFile; preload: false; path: root.runDir + "/oni-wallpapers-undo.json"; blockWrites: true; atomicWrites: true }
    function setGroup(name) {
        const ids = targets()
        if (!ids.length) return
        act(["group-set", name].concat(ids))
    }
    function use(m, id, fit) {
        const args = ["use", m, id]
        if (fit) args.push("--make-fit")
        act(args, r => {
            if (r.needs) { confirm.ask(r.needs === "resume" ? "This picture is paused."
                                                              : "This picture is set to " + lookWord(byId[id] ? byId[id].look : "") + ", so " + r.mode + " mode doesn't show it.",
                                       r.needs === "resume" ? "Put it back in rotation and use it?" : "Show it in both modes (Both), and use it now?",
                                       r.needs === "resume" ? "Resume and use" : "Make it Both and use",
                                       () => root.use(m, id, true)); return }
            if (r.when === "later") toast.show(r.message, false, "Switch to " + r.mode + " mode", () => root.switchMode(r.mode))
            else root.done(r)
        })
    }
    function switchMode(m) {
        Quickshell.execDetached(["dms", "ipc", "call", "theme", m])
        applyLater.restart()
    }
    Timer { id: applyLater; interval: 1500; onTriggered: { Quickshell.execDetached([root.helper, "apply-pending"]); reloadSoon.restart() } }
    function showInFiles(id) { Quickshell.execDetached([helper, "show", id || ""]) }
    function openRotation() { Quickshell.execDetached(["dms", "ipc", "call", "settings", "openWith", "wallpaper_cycling"]) }
    function lookWord(l) { return l === "dark" ? "Dark" : l === "light" ? "Light" : l === "any" ? "Both" : "" }
    function lookIcon(l) { return l === "dark" ? "dark_mode" : l === "light" ? "light_mode" : "contrast" }
    function fmtInterval(s) {
        if (s % 3600 === 0) return s === 3600 ? "every hour" : "every " + (s / 3600) + " hours"
        if (s % 60 === 0) return s === 60 ? "every minute" : "every " + (s / 60) + " minutes"
        return "every " + s + " seconds"
    }
    readonly property string rotationText: {
        if (!loaded) return ""
        if (!dmsSt.cycling) return "Your wallpaper doesn't change by itself."
        const how = dmsSt.cyclingMode === "time" ? "Changes every day at " + dmsSt.time : "Changes " + fmtInterval(dmsSt.interval || 300)
        return how + (dmsSt.random ? ", in random order." : ", in order.")
    }

    // ---- adding: pick or drop, look at them, then add ------------------------------
    property bool sheetOpen: false
    property bool analyzing: false
    property int analyzeTotal: 0
    property int analyzeSkipped: 0
    property var incoming: []        // what analyze said, in order
    property var choice: ({})        // src -> look the person picked
    property string addGroup: ""
    function startAdd(paths) {
        if (!paths || !paths.length) return
        incoming = []
        choice = {}
        analyzeTotal = 0
        analyzeSkipped = 0
        addGroup = currentGroup ? currentGroup.name : ""
        sheetOpen = true
        analyzing = true
        analyzeProc.command = [helper, "analyze"].concat(paths)
        analyzeProc.running = true
    }
    property var analyzeBuf: []
    Process {
        id: analyzeProc
        stdout: SplitParser {
            onRead: line => {
                try {
                    const r = JSON.parse(line)
                    if (r.count !== undefined) { root.analyzeTotal = r.count; root.analyzeSkipped = r.skipped || 0 }
                    else if (r.src) { root.analyzeBuf.push(r); if (!flushIncoming.running) flushIncoming.start() }
                } catch (e) {}
            }
        }
        onExited: { root.flushIn(); root.analyzing = false }
    }
    Timer { id: flushIncoming; interval: 200; onTriggered: root.flushIn() }
    function flushIn() {
        if (!analyzeBuf.length) return
        const c = Object.assign({}, choice)
        for (const r of analyzeBuf) if (r.ok) c[r.src] = r.guess || (view === "light" ? "light" : view === "any" ? "any" : view === "dark" ? "dark" : mode)
        choice = c
        incoming = incoming.concat(analyzeBuf)
        analyzeBuf = []
    }
    readonly property var addable: incoming.filter(r => r.ok)
    readonly property var notAddable: incoming.filter(r => !r.ok)
    function setAll(look) {
        const c = {}
        for (const r of addable) c[r.src] = look === "suggested" ? (r.guess || choice[r.src]) : look
        choice = c
    }
    function setChoice(src, look) { const c = Object.assign({}, choice); c[src] = look; choice = c }
    function confirmAdd() {
        const items = addable.map(r => ({ src: r.src, look: choice[r.src] }))
        if (!items.length) { sheetOpen = false; return }
        addFile.setText(JSON.stringify({ items: items, group: addGroup }))
        sheetOpen = false
        act(["add", addFile.path], r => {
            root.done(r)
            if (r.added && r.added.length) {
                const s = {}
                for (const a of r.added) s[a.id] = true
                root.setSel(s)
            }
        })
    }
    FileView { id: addFile; preload: false; path: root.runDir + "/oni-wallpapers-add.json"; blockWrites: true; atomicWrites: true }
    Process {
        id: pickProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const l = text.trim().split("\n")
                    const r = JSON.parse(l[l.length - 1])
                    if (r.paths && r.paths.length) root.startAdd(r.paths)
                    else if (r.ok === false) toast.show(r.message, true)
                } catch (e) {}
            }
        }
    }
    function pick(folder) {
        if (pickProc.running) return
        pickProc.command = [helper, "pick"].concat(folder ? ["--folder"] : [])
        pickProc.running = true
    }

    // ---- colors and fonts (DMS, with Oni Blue night as the fallback) ---------------
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/dms"
    FileView { id: colorFile; path: root.cacheDir + "/dms-colors.json"; blockLoading: true; watchChanges: true; onFileChanged: reload() }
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
    readonly property color side: col("surface_container_low", "#12161F")
    readonly property color card: col("surface_container_high", "#1E2330")
    readonly property color cardHi: col("surface_container_highest", "#272D3B")
    readonly property color ink: col("on_surface", "#E2E2E9")
    readonly property color dim: col("on_surface_variant", "#A9AEBC")
    readonly property color primary: col("primary", "#ADC6FF")
    readonly property color inkOnPrimary: col("on_primary", "#002E69")
    readonly property color primaryContainer: col("primary_container", "#2D4678")
    readonly property color inkOnPrimaryContainer: col("on_primary_container", "#D9E2FF")
    readonly property color warn: col("tertiary", "#E8B96A")
    readonly property color warnContainer: col("tertiary_container", "#5A4214")
    readonly property color inkOnWarnContainer: col("on_tertiary_container", "#FFDEA6")
    readonly property color err: col("error", "#FFB4AB")
    readonly property color errContainer: col("error_container", "#93000A")
    readonly property color inkOnErrContainer: col("on_error_container", "#FFDAD6")
    readonly property color outline: col("outline_variant", "#44474F")
    readonly property string font: {
        try { return JSON.parse(typeFile.text()).fontFamily || "Inter" } catch (e) { return "Inter" }
    }
    FontLoader {
        id: iconFont
        source: "file:///usr/share/quickshell/dms/DCommon/assets/fonts/material-design-icons/variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
    }
    readonly property bool hasIcons: iconFont.status === FontLoader.Ready
    readonly property string icons: iconFont.name || "Material Symbols Rounded"
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ---- scroll kept across reloads ---------------------------------------------------
    property real savedY: 0
    property string savedCurrent: ""
    function keepScroll() { savedY = grid.contentY; savedCurrent = grid.currentItem && grid.currentItem.pic ? grid.currentItem.pic.id : "" }
    function restoreScroll() {
        Qt.callLater(() => {
            const i = savedCurrent ? shown.findIndex(p => p.id === savedCurrent) : -1
            if (i >= 0) grid.currentIndex = i
            grid.contentY = Math.min(savedY, Math.max(0, grid.contentHeight - grid.height))
        })
    }

    // ---- the window -----------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: "Wallpapers"
        implicitWidth: 1180
        implicitHeight: Math.min(820, Math.max(600, (screen ? screen.height : 1000) - 120))
        color: root.surface
        visible: true
        onVisibleChanged: if (!visible) Qt.quit()

        Rectangle {
            id: bg
            anchors.fill: parent
            color: root.surface

            DropArea {
                id: drop
                anchors.fill: parent
                keys: ["text/uri-list"]
                onDropped: d => {
                    const paths = (d.urls || []).map(u => decodeURIComponent(String(u).replace(/^file:\/\//, ""))).filter(p => p.startsWith("/"))
                    if (paths.length) root.startAdd(paths)
                }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ================= sidebar =================
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 248
                    color: root.side
                    ColumnLayout {
                        anchors { fill: parent; margins: 16; topMargin: 22 }
                        spacing: 2
                        RowLayout {
                            spacing: 12
                            Layout.bottomMargin: 18
                            Layout.leftMargin: 6
                            Rectangle {
                                implicitWidth: 40; implicitHeight: 40; radius: 12
                                color: root.primaryContainer
                                Text { anchors.centerIn: parent; text: root.hasIcons ? "wallpaper" : "W"; font.family: root.hasIcons ? root.icons : root.font; font.pixelSize: 24; color: root.inkOnPrimaryContainer }
                            }
                            Text { text: "Wallpapers"; font.family: root.font; font.pixelSize: 21; font.weight: Font.DemiBold; color: root.ink }
                        }
                        SideItem { key: "all"; icon: "photo_library"; label: "All wallpapers" }
                        SideItem { key: "dark"; icon: "dark_mode"; label: "In dark mode"; warnEmpty: root.perMode && root.pics.length > 0 }
                        SideItem { key: "light"; icon: "light_mode"; label: "In light mode"; warnEmpty: root.perMode && root.pics.length > 0 }
                        SideItem { key: "any"; icon: "contrast"; label: "Both modes" }
                        SideItem { key: "paused"; icon: "pause_circle"; label: "Paused"; visible: root.countIn("paused") > 0 || root.view === "paused" }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 18
                            Layout.leftMargin: 10
                            Text { Layout.fillWidth: true; text: "GROUPS"; font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold; font.letterSpacing: 0.8; color: root.dim }
                            IconBtn { icon: "add"; size: 30; tip: "New group"; onClicked: textDlg.ask("New group", "", "Make group", n => root.act(["group-new", n], r => { root.done(r); if (r.ok) root.view = "g:" + r.group })) }
                        }
                        Flickable {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentHeight: gcol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ColumnLayout {
                                id: gcol
                                width: parent.width
                                spacing: 2
                                Repeater {
                                    model: root.groups
                                    delegate: SideItem {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        key: "g:" + modelData.name
                                        icon: modelData.paused ? "pause_circle" : "label"
                                        label: modelData.name
                                        faded: modelData.paused
                                        count: modelData.count
                                    }
                                }
                                SideItem { key: "g:"; icon: "label_off"; label: "Not in a group"; visible: root.groups.length > 0 }
                                Text {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 10
                                    Layout.topMargin: 4
                                    visible: root.groups.length === 0 && root.loaded
                                    text: "Make groups like Anime or Nature, then pause a whole group when you're tired of it."
                                    font.family: root.font; font.pixelSize: 12; color: root.dim
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                        // rotation: DMS's own settings
                        Rectangle {
                            Layout.fillWidth: true
                            radius: 14
                            color: root.card
                            implicitHeight: rotCol.implicitHeight + 24
                            ColumnLayout {
                                id: rotCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                                spacing: 6
                                RowLayout {
                                    spacing: 8
                                    Text { visible: root.hasIcons; text: root.dmsSt.random ? "shuffle" : "schedule"; font.family: root.icons; font.pixelSize: 18; color: root.primary }
                                    Text { text: "Rotation"; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: root.ink }
                                }
                                Text { Layout.fillWidth: true; text: root.rotationText; font.family: root.font; font.pixelSize: 12; color: root.dim; wrapMode: Text.WordWrap }
                                LinkText { text: "Change in DMS Settings"; onClicked: root.openRotation() }
                            }
                        }
                    }
                }

                // ================= main =================
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors { fill: parent; leftMargin: 24; rightMargin: 24; topMargin: 20 }
                        spacing: 14

                        // ---- now showing + add
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14
                            NowCard { mode: "dark" }
                            NowCard { mode: "light"; visible: root.perMode }
                            ColumnLayout {
                                spacing: 8
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignTop
                                Btn { kind: "primary"; icon: "add_photo_alternate"; text: "Add pictures"; Layout.fillWidth: true; onClicked: root.pick(false) }
                                RowLayout {
                                    spacing: 8
                                    Btn { small: true; icon: "create_new_folder"; text: "Add a folder"; onClicked: root.pick(true) }
                                    Btn { small: true; icon: "folder_open"; text: "Open in Files"; onClicked: root.showInFiles("") }
                                }
                            }
                        }

                        // ---- problems and warnings
                        Repeater {
                            model: root.showAllBanners ? root.banners : root.banners.slice(0, 2)
                            delegate: Banner { required property var modelData; Layout.fillWidth: true; b: modelData }
                        }
                        LinkText {
                            visible: root.banners.length > 2
                            Layout.topMargin: -6
                            text: root.showAllBanners ? "Show fewer" : "Show " + (root.banners.length - 2) + " more"
                            onClicked: root.showAllBanners = !root.showAllBanners
                        }

                        // ---- title, search
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                RowLayout {
                                    spacing: 10
                                    Text { text: root.viewTitle; font.family: root.font; font.pixelSize: 20; font.weight: Font.DemiBold; color: root.ink }
                                    Text { text: root.shown.length + (root.search ? " found" : ""); font.family: root.font; font.pixelSize: 14; color: root.dim; Layout.alignment: Qt.AlignBaseline }
                                    Pill { visible: !!root.currentGroup && root.currentGroup.paused; text: "Paused" }
                                }
                                Text { Layout.fillWidth: true; text: root.viewHint; font.family: root.font; font.pixelSize: 13; color: root.dim; elide: Text.ElideRight }
                            }
                            Btn { visible: !!root.currentGroup; small: true; icon: root.currentGroup && root.currentGroup.paused ? "play_circle" : "pause_circle"
                                  text: root.currentGroup && root.currentGroup.paused ? "Resume group" : "Pause group"
                                  onClicked: root.act(["group-pause", root.currentGroup.name, root.currentGroup.paused ? "off" : "on"]) }
                            IconBtn { id: groupMore; visible: !!root.currentGroup; icon: "more_horiz"; tip: "Group"; onClicked: menu.openGroup(groupMore) }
                            SearchBox { id: searchBox }
                        }

                        // ---- the pictures
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            GridView {
                                id: grid
                                anchors.fill: parent
                                anchors.bottomMargin: 0
                                readonly property int cols: Math.max(2, Math.floor(width / 232))
                                cellWidth: Math.floor(width / cols)
                                cellHeight: Math.floor(cellWidth * 0.625) + 14
                                model: root.shown
                                clip: true
                                focus: true
                                currentIndex: 0
                                keyNavigationEnabled: true
                                boundsBehavior: Flickable.StopAtBounds
                                bottomMargin: root.selCount > 0 ? 96 : 16
                                highlightFollowsCurrentItem: false
                                cacheBuffer: 600
                                delegate: Tile {}
                                Keys.onPressed: e => root.key(e)
                            }

                            // empty states
                            ColumnLayout {
                                anchors.centerIn: parent
                                width: Math.min(parent.width - 40, 520)
                                visible: root.loaded && root.shown.length === 0
                                spacing: 12
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    visible: root.hasIcons
                                    text: root.pics.length === 0 ? "add_photo_alternate" : root.search ? "search_off" : root.view === "paused" ? "pause_circle" : root.view === "light" ? "light_mode" : root.view === "dark" ? "dark_mode" : "label"
                                    font.family: root.icons; font.pixelSize: 56; color: root.alpha(root.primary, 0.7)
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: root.emptyTitle
                                    font.family: root.font; font.pixelSize: 20; font.weight: Font.DemiBold; color: root.ink
                                    wrapMode: Text.WordWrap
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: root.emptyText
                                    font.family: root.font; font.pixelSize: 14; color: root.dim
                                    wrapMode: Text.WordWrap
                                }
                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.topMargin: 6
                                    visible: root.pics.length === 0
                                    spacing: 10
                                    Btn { kind: "primary"; icon: "add_photo_alternate"; text: "Add pictures"; onClicked: root.pick(false) }
                                    Btn { icon: "create_new_folder"; text: "Add a folder"; onClicked: root.pick(true) }
                                }
                                Btn {
                                    Layout.alignment: Qt.AlignHCenter
                                    visible: root.pics.length === 0 && root.st.builtin === true
                                    icon: "auto_awesome"; text: "Add Oni Blue's own wallpapers"
                                    onClicked: root.act(["add-builtin"])
                                }
                            }

                            // ---- the bar for what's selected
                            Rectangle {
                                id: selBar
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 18 }
                                visible: root.selCount > 0
                                width: Math.min(parent.width - 16, selRow.implicitWidth + 24)
                                height: 64
                                radius: 32
                                color: root.cardHi
                                border.color: root.alpha(root.outline, 0.8)
                                RowLayout {
                                    id: selRow
                                    anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 12 }
                                    spacing: 6
                                    IconBtn { icon: "close"; tip: "Clear selection (Esc)"; onClicked: root.clearSel() }
                                    Text {
                                        text: root.one ? root.one.name : root.selCount + " selected"
                                        Layout.maximumWidth: 180
                                        elide: Text.ElideMiddle
                                        font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: root.ink
                                    }
                                    Sep {}
                                    Seg {
                                        compact: grid.width < 1000
                                        value: root.selPics.length && root.selPics.every(p => p.look === root.selPics[0].look) ? root.selPics[0].look : ""
                                        onPicked: l => root.setLook(l)
                                    }
                                    Sep {}
                                    Btn { id: groupBtn; small: true; kind: "plain"; icon: "label"; text: "Group"; onClicked: menu.openGroups(groupBtn) }
                                    Btn {
                                        small: true; icon: root.selPics.length && root.selPics.every(p => p.paused) ? "play_circle" : "pause_circle"
                                        text: root.selPics.length && root.selPics.every(p => p.paused) ? "Resume" : "Pause"
                                        onClicked: root.togglePause()
                                    }
                                    Btn { small: true; visible: !!root.one; kind: "primary"; icon: "wallpaper"; text: "Use now"; onClicked: root.use("now", root.one.id) }
                                    IconBtn { id: moreBtn; visible: !!root.one; icon: "more_horiz"; tip: "More"; onClicked: menu.openFor(root.one, moreBtn) }
                                    IconBtn { icon: "delete"; tip: "Move to the Trash (Delete)"; tint: root.err; onClicked: root.trash() }
                                }
                            }
                        }
                    }

                    // drop highlight
                    Rectangle {
                        anchors { fill: parent; margins: 12 }
                        visible: drop.containsDrag
                        radius: 24
                        color: root.alpha(root.primary, 0.10)
                        border.color: root.primary
                        border.width: 2
                        ColumnLayout {
                            anchors.centerIn: parent
                            Text { Layout.alignment: Qt.AlignHCenter; visible: root.hasIcons; text: "download"; font.family: root.icons; font.pixelSize: 56; color: root.primary }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "Drop to add"; font.family: root.font; font.pixelSize: 22; font.weight: Font.DemiBold; color: root.primary }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "They're copied. The originals stay where they are."; font.family: root.font; font.pixelSize: 14; color: root.ink }
                        }
                    }
                }
            }

            AddSheet { id: sheet; anchors.fill: parent; visible: root.sheetOpen }
            Menu { id: menu; anchors.fill: parent }
            Confirm { id: confirm; anchors.fill: parent }
            TextDialog { id: textDlg; anchors.fill: parent }
            Toast { id: toast; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: root.selCount > 0 ? 100 : 24 } }
        }
    }

    readonly property string emptyTitle: {
        if (!loaded) return ""
        if (pics.length === 0) return st.exists === false ? "No wallpapers yet" : "Your Wallpapers folder is empty"
        if (search) return "Nothing called “" + search + "”"
        switch (view) {
            case "dark": return "Dark mode has no wallpapers"
            case "light": return "Light mode has no wallpapers"
            case "any": return "No wallpapers for both modes yet"
            case "paused": return "Nothing is paused"
        }
        return view === "g:" ? "Every wallpaper is in a group" : "This group is empty"
    }
    readonly property string emptyText: {
        if (pics.length === 0) return "Add pictures from your computer, or drag them here from Files. Each one is copied into Pictures/Wallpapers."
        if (search) return "Search looks at file and group names."
        switch (view) {
            case "dark": return "Select a picture and press D (dark) or A (both), or add new ones."
            case "light": return "Select a picture and press L (light) or A (both), or add new ones."
            case "any": return "Select a colorful picture and press A, so it shows in dark and light mode."
            case "paused": return "Pause a picture (P) to keep it without seeing it as a wallpaper."
        }
        return view === "g:" ? "" : "Select pictures anywhere, press G and pick this group."
    }

    // Problems from the helper, and warnings worked out here
    property bool showAllBanners: false
    readonly property var banners: {
        const b = []
        if (!loaded) return b
        if (perMode && pics.length > 0) {
            const d = countIn("dark"), l = countIn("light")
            if (l === 0) b.push({ kind: "warn", text: "Light mode has no wallpapers yet. Select pictures and press L or A to show them there.", act: "", label: "" })
            if (d === 0) b.push({ kind: "warn", text: "Dark mode has no wallpapers yet. Select pictures and press D or A to show them there.", act: "", label: "" })
        }
        if (dmsSt.perMonitor) b.push({ kind: "info", text: "Each screen has its own wallpaper in DMS Settings. Rotation here works; set each screen's picture there.", act: "rotation", label: "DMS Settings" })
        if (!perMode && pics.length > 0) b.push({ kind: "info", text: "Dark and light mode share one wallpaper now (DMS Settings → Wallpaper). The looks here still sort them.", act: "rotation", label: "DMS Settings" })
        for (const p of st.problems || []) {
            const x = { kind: p.kind === "readonly" || p.kind === "unreadable" || p.kind === "current-missing" ? "error" : "warn", text: p.text, act: "", label: "" }
            switch (p.kind) {
                case "broken": x.act = "cleanup"; x.label = "Clean up"; break
                case "subdir": x.act = "flatten:" + p.id; x.label = "Move them up"; break
                case "clash": x.act = "clash:" + p.id; x.label = "Fix"; break
                case "others": x.act = "files"; x.label = "Show in Files"; x.kind = "info"; break
                case "loose": x.act = "loose"; x.label = "Sort them"; x.paths = p.paths; break
                case "current-missing": x.act = "fix-current"; x.label = "Pick another"; break
                case "dms-folder": x.act = "rotation"; x.label = "DMS Settings"; x.kind = "info"; break
            }
            b.push(x)
        }
        return b
    }
    function bannerAct(b) {
        if (b.act === "rotation") openRotation()
        else if (b.act === "cleanup") confirm.ask("Remove the broken links?", "Only the links go. They point to pictures that aren't there any more.", "Remove links", () => root.act(["cleanup"]))
        else if (b.act.startsWith("flatten:")) act(["flatten", b.act.slice(8)])
        else if (b.act.startsWith("clash:")) act(["look", "any", b.act.slice(6)])
        else if (b.act === "files") showInFiles("")
        else if (b.act === "loose") startAdd(b.paths || [])
        else if (b.act === "fix-current") act(["fix-current"])
    }

    // ---- keys -------------------------------------------------------------------------
    function key(e) {
        const ctrl = e.modifiers & Qt.ControlModifier, shift = e.modifiers & Qt.ShiftModifier
        const cur = grid.currentItem ? grid.currentItem.pic : null
        if (ctrl && e.key === Qt.Key_A) { selectAll(); e.accepted = true; return }
        if (ctrl && e.key === Qt.Key_Z) { undo(); e.accepted = true; return }
        if (ctrl && e.key === Qt.Key_O) { pick(false); e.accepted = true; return }
        if (ctrl && e.key === Qt.Key_F) { searchBox.focusIt(); e.accepted = true; return }
        if (ctrl) return
        const nav = { [Qt.Key_Left]: () => grid.moveCurrentIndexLeft(), [Qt.Key_Right]: () => grid.moveCurrentIndexRight(),
                      [Qt.Key_Up]: () => grid.moveCurrentIndexUp(), [Qt.Key_Down]: () => grid.moveCurrentIndexDown() }
        if (nav[e.key]) {
            if (shift && cur && !anchorId) anchorId = cur.id
            nav[e.key]()
            const p = grid.currentItem ? grid.currentItem.pic : null
            if (p && shift) selectRange(p.id)
            e.accepted = true
            return
        }
        switch (e.key) {
            case Qt.Key_Home: grid.currentIndex = 0; e.accepted = true; return
            case Qt.Key_End: grid.currentIndex = shown.length - 1; e.accepted = true; return
            case Qt.Key_Space: if (cur) toggleSel(cur.id); e.accepted = true; return
            case Qt.Key_Return: case Qt.Key_Enter: if (cur || one) use("now", one ? one.id : cur.id); e.accepted = true; return
            case Qt.Key_Delete: trash(); e.accepted = true; return
            case Qt.Key_Escape: if (selCount) clearSel(); else if (search) searchBox.clear(); else Qt.quit(); e.accepted = true; return
            case Qt.Key_Menu: if (cur) menu.openFor(cur, grid.currentItem); e.accepted = true; return
        }
        switch (e.text.toLowerCase()) {
            case "d": setLook("dark"); break
            case "l": setLook("light"); break
            case "a": case "b": setLook("any"); break
            case "p": togglePause(); break
            case "g": if (targets().length) menu.openGroups(selBar.visible ? selBar : grid.currentItem); break
            default: return
        }
        e.accepted = true
    }

    // ---- testing: ONI_WALLPAPERS_SHOT=/path.png saves a picture of the window, then quits
    Timer {
        running: (Quickshell.env("ONI_WALLPAPERS_SHOT") || "") !== ""
        interval: Number(Quickshell.env("ONI_WALLPAPERS_SHOT_DELAY") || 3500)
        onTriggered: bg.grabToImage(r => { r.saveToFile(Quickshell.env("ONI_WALLPAPERS_SHOT")); Qt.quit() })
    }
    Timer {
        running: Object.keys(root.demo).length > 0
        interval: 1800
        onTriggered: {
            const d = root.demo
            if (d.select) { const s = {}; for (const i of d.select) s[i] = true; root.setSel(s) }
            if (d.focus !== undefined) grid.currentIndex = d.focus
            if (d.search) root.search = d.search
            if (d.menu && root.one) menu.openFor(root.one, selBar)
            if (d.groups) menu.openGroups(selBar)
            if (d.toast) toast.show(d.toast, false, d.toastAction || "", null)
            if (d.confirm) confirm.ask(d.confirm[0], d.confirm[1], d.confirm[2], null)
            if (d.newGroup) textDlg.ask("New group", "", "Make group", null)
        }
    }

    // ================= parts =================
    component SideItem: Rectangle {
        id: si
        property string key: ""
        property string icon: ""
        property string label: ""
        property bool faded: false
        property bool warnEmpty: false
        property int count: root.countIn(key)
        readonly property bool on: root.view === key
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 12
        color: on ? root.primaryContainer : sim.containsMouse ? root.alpha(root.ink, 0.06) : "transparent"
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            spacing: 12
            Text { visible: root.hasIcons; text: si.icon; font.family: root.icons; font.pixelSize: 20; color: si.on ? root.inkOnPrimaryContainer : root.dim }
            Text { Layout.fillWidth: true; text: si.label; elide: Text.ElideRight; font.family: root.font; font.pixelSize: 14; font.weight: si.on ? Font.DemiBold : Font.Normal
                   color: si.on ? root.inkOnPrimaryContainer : root.ink; opacity: si.faded ? 0.6 : 1 }
            Text { visible: si.warnEmpty && si.count === 0 && root.hasIcons; text: "warning"; font.family: root.icons; font.pixelSize: 16; color: root.warn }
            Text { text: si.count; font.family: root.font; font.pixelSize: 12; color: si.on ? root.inkOnPrimaryContainer : root.dim }
        }
        MouseArea { id: sim; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.view = si.key; root.clearSel(); grid.currentIndex = 0; grid.forceActiveFocus() } }
        DropArea {
            // drag pictures from the grid onto a group? Not yet: G does it. Files dropped here go to this group.
            anchors.fill: parent
            keys: ["text/uri-list"]
            enabled: si.key.startsWith("g:") && si.key !== "g:"
            onDropped: d => { root.view = si.key; const paths = (d.urls || []).map(u => decodeURIComponent(String(u).replace(/^file:\/\//, ""))); root.startAdd(paths) }
        }
    }

    component NowCard: Rectangle {
        id: nc
        property string mode: "dark"
        readonly property var pic: root.byId[root.st.current ? root.st.current[mode] : ""] || null
        readonly property string path: root.st.currentPaths ? root.st.currentPaths[mode] || "" : ""
        readonly property var pending: root.byId[root.st.pending ? root.st.pending[mode] || "" : ""] || null
        readonly property bool isNow: root.mode === mode || !root.perMode
        readonly property bool missing: (root.st.problems || []).some(p => p.kind === "current-missing" && p.mode === mode)
        implicitWidth: 300; implicitHeight: 92
        Layout.fillWidth: true
        Layout.minimumWidth: 200
        Layout.maximumWidth: 320
        radius: 16
        color: root.card
        border.color: isNow ? root.alpha(root.primary, 0.7) : "transparent"
        border.width: isNow ? 2 : 0
        RowLayout {
            anchors { fill: parent; margins: 10 }
            spacing: 12
            Rectangle {
                Layout.preferredWidth: 116; Layout.preferredHeight: 72
                radius: 10; color: root.cardHi; clip: true
                Image {
                    anchors.fill: parent
                    source: nc.pic ? root.thumbOf(nc.pic) : nc.path ? "file://" + nc.path : ""
                    sourceSize: Qt.size(232, 144)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                MouseArea { anchors.fill: parent; enabled: !!nc.pic; cursorShape: Qt.PointingHandCursor
                            onClicked: { const i = root.shown.findIndex(p => p.id === nc.pic.id); if (i < 0) { root.view = "all"; Qt.callLater(() => { const j = root.shown.findIndex(p => p.id === nc.pic.id); grid.positionViewAtIndex(j, GridView.Contain); grid.currentIndex = j }) } else { grid.positionViewAtIndex(i, GridView.Contain); grid.currentIndex = i } root.selectOnly(nc.pic.id) } }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                RowLayout {
                    spacing: 6
                    Text { visible: root.hasIcons; text: !root.perMode ? "wallpaper" : nc.mode === "dark" ? "dark_mode" : "light_mode"; font.family: root.icons; font.pixelSize: 16; color: root.dim }
                    Text { text: !root.perMode ? "Wallpaper" : nc.mode === "dark" ? "Dark mode" : "Light mode"; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: root.ink }
                    Pill { visible: nc.isNow && root.perMode; text: "On now"; strong: true }
                }
                Text {
                    Layout.fillWidth: true
                    text: nc.pic ? nc.pic.name : nc.path ? nc.path.split("/").pop() : "None"
                    elide: Text.ElideMiddle
                    font.family: root.font; font.pixelSize: 12; color: root.dim
                }
                Text {
                    Layout.fillWidth: true
                    visible: !!nc.pending
                    text: "Next: " + (nc.pending ? nc.pending.name : "")
                    elide: Text.ElideMiddle
                    font.family: root.font; font.pixelSize: 12; color: root.primary
                }
                Text {
                    Layout.fillWidth: true
                    visible: !nc.pic && nc.path !== "" && !nc.pending
                    text: nc.missing ? "The file is gone" : nc.path.startsWith("/usr/") ? "Oni Blue's own (not in your folder)" : "Not in your Wallpapers folder"
                    elide: Text.ElideRight
                    font.family: root.font; font.pixelSize: 11; color: root.dim
                }
            }
        }
    }

    component Tile: Item {
        id: t
        required property var modelData
        required property int index
        readonly property var pic: modelData
        readonly property bool sel: root.isSel(pic.id)
        readonly property bool cur: GridView.isCurrentItem && grid.activeFocus
        readonly property bool nowDark: pic.current && pic.current.dark && root.perMode
        readonly property bool nowLight: pic.current && pic.current.light && root.perMode
        readonly property bool nowShared: !root.perMode && pic.current && pic.current[root.mode]
        width: grid.cellWidth; height: grid.cellHeight
        MouseArea {
            id: tm
            anchors.fill: parent
            anchors.margins: 7
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: m => {
                grid.currentIndex = t.index
                grid.forceActiveFocus()
                if (m.button === Qt.RightButton) {
                    if (!t.sel) root.selectOnly(t.pic.id)
                    menu.openFor(root.one || t.pic, t, m.x, m.y)
                    return
                }
                if (m.modifiers & Qt.ShiftModifier) root.selectRange(t.pic.id)
                else if (m.modifiers & Qt.ControlModifier) root.toggleSel(t.pic.id)
                else if (t.sel && root.selCount === 1) root.clearSel()
                else root.selectOnly(t.pic.id)
            }
            onDoubleClicked: root.use("now", t.pic.id)
        }
        Rectangle {
            id: frame
            anchors { fill: parent; margins: 7; bottomMargin: 7 }
            radius: 16
            color: root.cardHi
            border.width: t.sel ? 3 : t.cur ? 2 : 0
            border.color: t.sel ? root.primary : root.alpha(root.ink, 0.6)
            clip: true
            opacity: t.pic.paused ? 0.55 : 1
            Image {
                id: im
                anchors { fill: parent; margins: t.sel ? 3 : 0 }
                source: root.thumbOf(t.pic)
                sourceSize: Qt.size(480, 300)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }
            // placeholder while the thumbnail is made, or for what can't be shown
            Text {
                anchors.centerIn: parent
                visible: im.status !== Image.Ready && root.hasIcons
                text: t.pic.kind === "video" ? "movie" : im.status === Image.Error ? "broken_image" : "image"
                font.family: root.icons; font.pixelSize: 34; color: root.alpha(root.dim, 0.6)
            }
            // name and group
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 40
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.62) }
                }
                visible: tm.containsMouse || t.sel || t.cur
            }
            Text {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10; bottomMargin: 8 }
                visible: tm.containsMouse || t.sel || t.cur
                text: t.pic.name + (t.pic.group ? "  ·  " + t.pic.group : "")
                elide: Text.ElideMiddle
                font.family: root.font; font.pixelSize: 12; font.weight: Font.Medium
                color: "white"
            }
            // look badge
            Rectangle {
                anchors { left: parent.left; top: parent.top; margins: 8 }
                implicitWidth: lookRow.implicitWidth + 14; height: 26; radius: 13
                color: Qt.rgba(0, 0, 0, 0.55)
                Row {
                    id: lookRow
                    anchors.centerIn: parent
                    spacing: 4
                    Text { visible: root.hasIcons; text: t.pic.paused ? "pause" : root.lookIcon(t.pic.look); font.family: root.icons; font.pixelSize: 15; color: "white"; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: t.pic.paused ? "Paused" : root.lookWord(t.pic.look); font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold; color: "white"; anchors.verticalCenter: parent.verticalCenter
                           visible: tm.containsMouse || t.sel || t.cur || t.pic.paused }
                    Text { visible: root.hasIcons && (t.pic.clash !== "" || t.pic.missing.length > 0) && !t.pic.paused; text: "warning"; font.family: root.icons; font.pixelSize: 14; color: "#FFD27A"; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            // in use now
            Row {
                anchors { right: parent.right; bottom: parent.bottom; margins: 8; bottomMargin: (tm.containsMouse || t.sel || t.cur) ? 32 : 8 }
                spacing: 4
                NowBadge { visible: t.nowDark; icon: "dark_mode"; text: "Dark now" }
                NowBadge { visible: t.nowLight; icon: "light_mode"; text: "Light now" }
                NowBadge { visible: t.nowShared; icon: "wallpaper"; text: "In use" }
            }
            // select box
            Rectangle {
                anchors { right: parent.right; top: parent.top; margins: 8 }
                width: 26; height: 26; radius: 13
                visible: tm.containsMouse || t.sel || root.selCount > 0
                color: t.sel ? root.primary : Qt.rgba(0, 0, 0, 0.45)
                border.color: "white"; border.width: t.sel ? 0 : 1.5
                Text { anchors.centerIn: parent; visible: t.sel; text: root.hasIcons ? "check" : "✓"; font.family: root.hasIcons ? root.icons : root.font; font.pixelSize: 18; color: root.inkOnPrimary }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleSel(t.pic.id) }
            }
        }
    }
    component NowBadge: Rectangle {
        id: nb
        property string icon: ""
        property string text: ""
        implicitWidth: nbr.implicitWidth + 14; height: 24; radius: 12
        color: root.primary
        Row {
            id: nbr
            anchors.centerIn: parent
            spacing: 4
            Text { visible: root.hasIcons; text: nb.icon; font.family: root.icons; font.pixelSize: 14; color: root.inkOnPrimary; anchors.verticalCenter: parent.verticalCenter }
            Text { text: nb.text; font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold; color: root.inkOnPrimary; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    // Dark | Light | Both, with the keys on them
    component Seg: Row {
        id: sg
        property string value: ""
        property bool compact: false
        signal picked(string look)
        spacing: 4
        Repeater {
            model: [{ l: "dark", k: "D" }, { l: "light", k: "L" }, { l: "any", k: "A" }]
            delegate: Rectangle {
                id: sgb
                required property var modelData
                readonly property bool on: sg.value === modelData.l
                implicitWidth: sgr.implicitWidth + (sg.compact ? 16 : 22); implicitHeight: sg.compact ? 32 : 38; radius: implicitHeight / 2
                color: on ? root.primary : sgm.containsMouse ? root.alpha(root.ink, 0.10) : root.alpha(root.ink, 0.05)
                Row {
                    id: sgr
                    anchors.centerIn: parent
                    spacing: 6
                    Text { visible: root.hasIcons; text: root.lookIcon(sgb.modelData.l); font.family: root.icons; font.pixelSize: 17; color: sgb.on ? root.inkOnPrimary : root.ink; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: root.lookWord(sgb.modelData.l); font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: sgb.on ? root.inkOnPrimary : root.ink; anchors.verticalCenter: parent.verticalCenter }
                    Text { visible: !sg.compact; text: sgb.modelData.k; font.family: root.font; font.pixelSize: 10; font.weight: Font.Bold; color: sgb.on ? root.alpha(root.inkOnPrimary, 0.7) : root.dim; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea { id: sgm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sg.picked(sgb.modelData.l) }
            }
        }
    }
    component Sep: Rectangle { implicitWidth: 1; implicitHeight: 28; color: root.alpha(root.outline, 0.9); Layout.leftMargin: 4; Layout.rightMargin: 4 }

    component Banner: Rectangle {
        id: bn
        property var b: ({})
        readonly property color fg: b.kind === "error" ? root.inkOnErrContainer : b.kind === "warn" ? root.inkOnWarnContainer : root.inkOnPrimaryContainer
        radius: 14
        color: b.kind === "error" ? root.errContainer : b.kind === "warn" ? root.warnContainer : root.alpha(root.primaryContainer, 0.8)
        implicitHeight: Math.max(46, bnr.implicitHeight + 16)
        RowLayout {
            id: bnr
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 8 }
            spacing: 12
            Text { visible: root.hasIcons; text: bn.b.kind === "error" ? "error" : bn.b.kind === "warn" ? "warning" : "info"; font.family: root.icons; font.pixelSize: 20; color: bn.fg }
            Text { Layout.fillWidth: true; text: bn.b.text || ""; font.family: root.font; font.pixelSize: 13; color: bn.fg; wrapMode: Text.WordWrap }
            Btn { visible: !!bn.b.label; small: true; text: bn.b.label || ""; onClicked: root.bannerAct(bn.b) }
        }
    }

    component SearchBox: Rectangle {
        id: sb
        function focusIt() { sbi.forceActiveFocus(); sbi.selectAll() }
        function clear() { sbi.text = ""; root.search = ""; grid.forceActiveFocus() }
        implicitWidth: 220; implicitHeight: 40; radius: 20
        color: root.card
        border.color: sbi.activeFocus ? root.primary : "transparent"
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 6 }
            spacing: 8
            Text { visible: root.hasIcons; text: "search"; font.family: root.icons; font.pixelSize: 18; color: root.dim }
            Item {
                Layout.fillWidth: true; Layout.fillHeight: true
                TextInput {
                    id: sbi
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                    font.family: root.font; font.pixelSize: 14; color: root.ink
                    selectionColor: root.alpha(root.primary, 0.4)
                    clip: true
                    onTextChanged: root.search = text
                    Keys.onEscapePressed: sb.clear()
                    Keys.onDownPressed: grid.forceActiveFocus()
                    Keys.onReturnPressed: grid.forceActiveFocus()
                }
                Text { anchors.verticalCenter: parent.verticalCenter; visible: !sbi.text && !sbi.activeFocus; text: "Search"; font.family: root.font; font.pixelSize: 14; color: root.dim }
            }
            IconBtn { visible: sbi.text !== ""; icon: "close"; size: 28; onClicked: sb.clear() }
        }
    }

    // ---- the add sheet --------------------------------------------------------------
    component AddSheet: Rectangle {
        color: Qt.rgba(0, 0, 0, 0.5)
        MouseArea { anchors.fill: parent; onClicked: {} }
        onVisibleChanged: if (visible) sheetBox.forceActiveFocus(); else grid.forceActiveFocus()
        Rectangle {
            id: sheetBox
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 820)
            height: Math.min(parent.height - 60, 720)
            radius: 24
            color: root.surface
            border.color: root.alpha(root.outline, 0.8)
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) { root.sheetOpen = false; e.accepted = true }
                else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !root.analyzing && root.addable.length) { root.confirmAdd(); e.accepted = true }
                else if (e.text.toLowerCase() === "d") { root.setAll("dark"); e.accepted = true }
                else if (e.text.toLowerCase() === "l") { root.setAll("light"); e.accepted = true }
                else if (e.text.toLowerCase() === "a" || e.text.toLowerCase() === "b") { root.setAll("any"); e.accepted = true }
                else if (e.text.toLowerCase() === "s") { root.setAll("suggested"); e.accepted = true }
            }
            ColumnLayout {
                anchors { fill: parent; margins: 24 }
                spacing: 14
                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: root.analyzing ? "Looking at " + (root.incoming.length) + " of " + root.analyzeTotal + "..."
                                                 : root.addable.length ? "Add " + root.addable.length + (root.addable.length === 1 ? " picture" : " pictures")
                                                                       : "Nothing to add"
                            font.family: root.font; font.pixelSize: 22; font.weight: Font.DemiBold; color: root.ink
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "They're copied into your Wallpapers folder. The originals stay where they are. Each picture has a suggested look: check it, or change it."
                            font.family: root.font; font.pixelSize: 13; color: root.dim; wrapMode: Text.WordWrap
                        }
                    }
                    IconBtn { icon: "close"; onClicked: root.sheetOpen = false; Layout.alignment: Qt.AlignTop }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.addable.length > 1
                    spacing: 10
                    Text { text: "All of them:"; font.family: root.font; font.pixelSize: 13; color: root.dim }
                    Btn { small: true; icon: "auto_awesome"; text: "Suggested"; onClicked: root.setAll("suggested") }
                    Seg { compact: true; value: ""; onPicked: l => root.setAll(l) }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "Group:"; font.family: root.font; font.pixelSize: 13; color: root.dim }
                    Btn { id: grpBtn; small: true; icon: "label"; text: root.addGroup || "None"; onClicked: menu.openAddGroups(grpBtn) }
                    Text {
                        Layout.fillWidth: true
                        visible: root.addGroup !== "" && !!root.groups.find(g => g.name === root.addGroup && g.paused)
                        text: "This group is paused, so these won't show yet."
                        font.family: root.font; font.pixelSize: 12; color: root.warn
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 16
                    color: root.card
                    clip: true
                    ListView {
                        id: inList
                        anchors { fill: parent; margins: 6 }
                        model: root.addable.concat(root.notAddable)
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Item {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property var r: modelData
                            width: inList.width
                            height: 72
                            Rectangle {
                                visible: row.index === root.addable.length && root.notAddable.length > 0
                                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 12 }
                                height: 1; color: root.alpha(root.outline, 0.8)
                            }
                            RowLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                spacing: 14
                                opacity: row.r.ok ? 1 : 0.6
                                Rectangle {
                                    Layout.preferredWidth: 96; Layout.preferredHeight: 60
                                    radius: 8; color: root.cardHi; clip: true
                                    Image {
                                        anchors.fill: parent
                                        source: row.r.thumb ? "file://" + row.r.thumb : (row.r.ok && row.r.kind === "image" ? "file://" + row.r.src : "")
                                        sourceSize: Qt.size(192, 120)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                    Text { anchors.centerIn: parent; visible: !row.r.thumb && root.hasIcons; text: row.r.ok ? (row.r.kind === "video" ? "movie" : "image") : "block"; font.family: root.icons; font.pixelSize: 24; color: root.dim }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text { Layout.fillWidth: true; text: row.r.name; elide: Text.ElideMiddle; font.family: root.font; font.pixelSize: 14; font.weight: Font.Medium; color: root.ink }
                                    Text {
                                        Layout.fillWidth: true
                                        text: row.r.ok ? root.addNote(row.r) : row.r.reason
                                        elide: Text.ElideRight
                                        font.family: root.font; font.pixelSize: 12
                                        color: row.r.ok ? (row.r.big || row.r.unsure ? root.warn : root.dim) : root.dim
                                    }
                                }
                                Seg {
                                    visible: row.r.ok
                                    compact: true
                                    value: root.choice[row.r.src] || ""
                                    onPicked: l => root.setChoice(row.r.src, l)
                                }
                                Text {
                                    visible: row.r.ok && !!row.r.guess && root.choice[row.r.src] === row.r.guess
                                    text: root.hasIcons ? "auto_awesome" : "*"
                                    font.family: root.hasIcons ? root.icons : root.font; font.pixelSize: 16; color: root.primary
                                    Layout.preferredWidth: 18
                                }
                                Item { visible: row.r.ok && !(row.r.guess && root.choice[row.r.src] === row.r.guess); Layout.preferredWidth: 18 }
                            }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: root.analyzing && root.incoming.length === 0
                        text: "Looking at your pictures..."
                        font.family: root.font; font.pixelSize: 14; color: root.dim
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        text: "A sparkle marks the suggested look. Keys: D, L or A sets all of them, Enter adds." +
                              (root.analyzeSkipped ? "  " + root.analyzeSkipped + " other files in the folder aren't pictures." : "")
                        font.family: root.font; font.pixelSize: 12; color: root.dim; wrapMode: Text.WordWrap
                    }
                    Btn { text: "Cancel"; onClicked: root.sheetOpen = false }
                    Btn {
                        kind: "primary"; icon: "add_photo_alternate"
                        enabled: !root.analyzing && root.addable.length > 0 && !root.busy
                        text: root.addable.length ? "Add " + root.addable.length : "Add"
                        onClicked: root.confirmAdd()
                    }
                }
            }
        }
    }
    function addNote(r) {
        const n = []
        if (r.w && r.h) n.push(r.w + " × " + r.h)
        if (r.saveAs) n.push("another picture has this name: saved as " + r.saveAs)
        if (r.convert === "convert") n.push("saved as JPEG, so it can be a wallpaper")
        if (r.big) n.push("very big: it uses a lot of memory as a wallpaper")
        if (r.unsure) n.push("no preview here, so no suggestion: pick a look")
        if (r.kind === "video") n.push("video wallpaper")
        return n.join(" · ")
    }

    // ---- menus (right-click, More, Group) -------------------------------------------
    component Menu: Item {
        id: mn
        visible: false
        property var items: []
        property real mx: 0
        property real my: 0
        function place(anchor, x, y) {
            const p = anchor ? anchor.mapToItem(mn, x === undefined ? 0 : x, y === undefined ? (anchor.height || 0) : y) : Qt.point(mn.width / 2, mn.height / 2)
            mx = p.x; my = p.y
            visible = true
            box.forceActiveFocus()
        }
        function close() { visible = false; grid.forceActiveFocus() }
        function openFor(pic, anchor, x, y) {
            if (!pic) return
            const it = []
            const m = root.mode, o = root.otherMode
            it.push({ icon: "wallpaper", text: "Use now", run: () => root.use("now", pic.id) })
            if (root.perMode) it.push({ icon: o === "dark" ? "dark_mode" : "light_mode", text: "Use in " + o + " mode", run: () => root.use(o, pic.id) })
            it.push({ sep: true })
            for (const l of ["dark", "light", "any"]) it.push({ icon: root.lookIcon(l), text: root.lookWord(l), key: l === "any" ? "A" : l[0].toUpperCase(), on: pic.look === l, run: () => root.setLook(l) })
            it.push({ sep: true })
            it.push({ icon: "label", text: "Group...", key: "G", run: () => Qt.callLater(() => mn.openGroups(anchor)) })
            it.push({ icon: pic.paused ? "play_circle" : "pause_circle", text: pic.paused ? "Resume" : "Pause", key: "P", run: () => root.togglePause() })
            it.push({ icon: "folder_open", text: "Show in Files", run: () => root.showInFiles(pic.id) })
            it.push({ sep: true })
            it.push({ icon: "delete", text: "Move to the Trash", key: "Del", danger: true, run: () => root.trash() })
            items = it
            place(anchor, x, y)
        }
        function openGroups(anchor) {
            const ids = root.targets()
            const cur = ids.length && ids.every(i => root.byId[i] && root.byId[i].group === root.byId[ids[0]].group) ? root.byId[ids[0]].group : null
            const it = [{ header: "Put " + (ids.length === 1 ? "it" : "them") + " in a group" }]
            for (const g of root.groups) it.push({ icon: g.paused ? "pause_circle" : "label", text: g.name, on: cur === g.name, run: () => root.setGroup(g.name) })
            if (root.groups.length) it.push({ sep: true })
            it.push({ icon: "new_label", text: "New group...", run: () => Qt.callLater(() => textDlg.ask("New group", "", "Make group", n => root.setGroup(n))) })
            if (cur) it.push({ icon: "label_off", text: "No group", run: () => root.setGroup("") })
            items = it
            place(anchor)
        }
        function openAddGroups(anchor) {
            const it = [{ header: "Add them to" }]
            it.push({ icon: "label_off", text: "No group", on: root.addGroup === "", run: () => root.addGroup = "" })
            for (const g of root.groups) it.push({ icon: g.paused ? "pause_circle" : "label", text: g.name, on: root.addGroup === g.name, run: () => root.addGroup = g.name })
            it.push({ icon: "new_label", text: "New group...", run: () => Qt.callLater(() => textDlg.ask("New group", "", "Use this name", n => { root.addGroup = n })) })
            items = it
            place(anchor)
        }
        function openGroup(anchor) {
            const g = root.currentGroup
            if (!g) return
            items = [
                { icon: "drive_file_rename_outline", text: "Rename...", run: () => Qt.callLater(() => textDlg.ask("Rename group", g.name, "Rename", n => root.act(["group-rename", g.name, n], r => { root.done(r); if (r.ok) root.view = "g:" + r.group }))) },
                { icon: g.paused ? "play_circle" : "pause_circle", text: g.paused ? "Resume group" : "Pause group", run: () => root.act(["group-pause", g.name, g.paused ? "off" : "on"]) },
                { icon: "add_photo_alternate", text: "Add pictures to it...", run: () => root.pick(false) },
                { sep: true },
                { icon: "delete", text: "Remove group...", danger: true, run: () => Qt.callLater(() => confirm.ask("Remove the group " + g.name + "?",
                        "Its " + g.count + (g.count === 1 ? " picture stays" : " pictures stay") + " in your wallpapers" + (g.paused ? ", paused." : ".") + " Only the group goes.",
                        "Remove group", () => root.act(["group-delete", g.name], r => { root.done(r); root.view = "all" }))) }
            ]
            place(anchor)
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: mn.close() }
        Rectangle {
            id: box
            x: Math.max(8, Math.min(mn.mx, mn.width - width - 8))
            y: mn.my + height + 8 > mn.height ? Math.max(8, mn.my - height - 8) : mn.my + 4
            width: 260
            height: mcol.implicitHeight + 12
            radius: 16
            color: root.cardHi
            border.color: root.alpha(root.outline, 0.9)
            focus: mn.visible
            Keys.onEscapePressed: mn.close()
            ColumnLayout {
                id: mcol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
                spacing: 0
                Repeater {
                    model: mn.items
                    delegate: Item {
                        id: mi
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: modelData.sep ? 9 : modelData.header ? 30 : 38
                        Rectangle { visible: !!mi.modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: root.alpha(root.outline, 0.9) }
                        Text { visible: !!mi.modelData.header; anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter } text: mi.modelData.header || ""; font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold; color: root.dim }
                        Rectangle {
                            visible: !mi.modelData.sep && !mi.modelData.header
                            anchors.fill: parent
                            radius: 10
                            color: mim.containsMouse ? root.alpha(root.ink, 0.08) : "transparent"
                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                spacing: 12
                                Text { visible: root.hasIcons; text: mi.modelData.icon || ""; font.family: root.icons; font.pixelSize: 19; color: mi.modelData.danger ? root.err : mi.modelData.on ? root.primary : root.dim }
                                Text { Layout.fillWidth: true; text: mi.modelData.text || ""; elide: Text.ElideRight; font.family: root.font; font.pixelSize: 14; font.weight: mi.modelData.on ? Font.DemiBold : Font.Normal; color: mi.modelData.danger ? root.err : mi.modelData.on ? root.primary : root.ink }
                                Text { visible: !!mi.modelData.on && root.hasIcons; text: "check"; font.family: root.icons; font.pixelSize: 18; color: root.primary }
                                Text { visible: !!mi.modelData.key; text: mi.modelData.key || ""; font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold; color: root.dim }
                            }
                            MouseArea { id: mim; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { const f = mi.modelData.run; mn.close(); if (f) f() } }
                        }
                    }
                }
            }
        }
    }

    // ---- confirm and name dialogs ---------------------------------------------------
    component Confirm: Rectangle {
        id: cf
        visible: false
        color: Qt.rgba(0, 0, 0, 0.45)
        property string title: ""
        property string body: ""
        property string okText: ""
        property var onOk: null
        function ask(t, b, ok, f) { title = t; body = b; okText = ok; onOk = f; visible = true; cfBox.forceActiveFocus() }
        function close() { visible = false; grid.forceActiveFocus() }
        MouseArea { anchors.fill: parent; onClicked: cf.close() }
        Rectangle {
            id: cfBox
            anchors.centerIn: parent
            width: 440; height: cfc.implicitHeight + 48
            radius: 22; color: root.surface; border.color: root.alpha(root.outline, 0.8)
            focus: cf.visible
            Keys.onEscapePressed: cf.close()
            Keys.onReturnPressed: { const f = cf.onOk; cf.close(); if (f) f() }
            MouseArea { anchors.fill: parent }
            ColumnLayout {
                id: cfc
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                spacing: 10
                Text { Layout.fillWidth: true; text: cf.title; font.family: root.font; font.pixelSize: 18; font.weight: Font.DemiBold; color: root.ink; wrapMode: Text.WordWrap }
                Text { Layout.fillWidth: true; text: cf.body; font.family: root.font; font.pixelSize: 14; color: root.dim; wrapMode: Text.WordWrap }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    Layout.topMargin: 8
                    spacing: 10
                    Btn { text: "Cancel"; onClicked: cf.close() }
                    Btn { kind: "primary"; text: cf.okText; onClicked: { const f = cf.onOk; cf.close(); if (f) f() } }
                }
            }
        }
    }
    component TextDialog: Rectangle {
        id: td
        visible: false
        color: Qt.rgba(0, 0, 0, 0.45)
        property string title: ""
        property string okText: ""
        property var onOk: null
        function ask(t, value, ok, f) { title = t; okText = ok; onOk = f; tdi.text = value; visible = true; tdi.forceActiveFocus(); tdi.selectAll() }
        function close() { visible = false; grid.forceActiveFocus() }
        function submit() { const v = tdi.text.trim(); if (!v) return; const f = td.onOk; td.close(); if (f) f(v) }
        MouseArea { anchors.fill: parent; onClicked: td.close() }
        Rectangle {
            anchors.centerIn: parent
            width: 400; height: tdc.implicitHeight + 48
            radius: 22; color: root.surface; border.color: root.alpha(root.outline, 0.8)
            MouseArea { anchors.fill: parent }
            ColumnLayout {
                id: tdc
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                spacing: 12
                Text { text: td.title; font.family: root.font; font.pixelSize: 18; font.weight: Font.DemiBold; color: root.ink }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 44; radius: 12
                    color: root.card; border.color: tdi.activeFocus ? root.primary : root.alpha(root.outline, 0.8); border.width: 2
                    TextInput {
                        id: tdi
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 }
                        font.family: root.font; font.pixelSize: 15; color: root.ink
                        selectionColor: root.alpha(root.primary, 0.4)
                        maximumLength: 40
                        clip: true
                        Keys.onReturnPressed: td.submit()
                        Keys.onEnterPressed: td.submit()
                        Keys.onEscapePressed: td.close()
                    }
                    Text { anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter } visible: !tdi.text; text: "For example: Anime, Nature, Space"; font.family: root.font; font.pixelSize: 15; color: root.dim }
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 10
                    Btn { text: "Cancel"; onClicked: td.close() }
                    Btn { kind: "primary"; text: td.okText; enabled: tdi.text.trim() !== ""; onClicked: td.submit() }
                }
            }
        }
    }

    // ---- toast: what just happened, with Undo -----------------------------------------
    component Toast: Rectangle {
        id: ts
        property string text: ""
        property bool bad: false
        property string actText: ""
        property var onAct: null
        function show(t, isBad, a, f) {
            if (!t) return
            text = t; bad = !!isBad; actText = a || ""; onAct = f || null
            visible = true
            hide.interval = actText ? 9000 : 5000
            hide.restart()
        }
        visible: false
        width: Math.min(tsr.implicitWidth + 32, 680)
        height: Math.max(52, tst.implicitHeight + 24)
        radius: 26
        color: bad ? root.errContainer : root.ink
        Timer { id: hide; onTriggered: ts.visible = false }
        RowLayout {
            id: tsr
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 20; rightMargin: 8 }
            spacing: 12
            Text { id: tst; Layout.fillWidth: true; Layout.maximumWidth: 500; text: ts.text; font.family: root.font; font.pixelSize: 14; color: ts.bad ? root.inkOnErrContainer : root.surface; wrapMode: Text.WordWrap }
            Rectangle {
                visible: ts.actText !== ""
                implicitWidth: tsa.implicitWidth + 24; implicitHeight: 36; radius: 18
                color: tsam.containsMouse ? root.alpha(root.primary, 0.25) : "transparent"
                Text { id: tsa; anchors.centerIn: parent; text: ts.actText; font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: ts.bad ? root.inkOnErrContainer : root.primaryContainer }
                MouseArea { id: tsam; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ts.visible = false; if (ts.onAct) ts.onAct() } }
            }
            IconBtn { icon: "close"; size: 30; tint: ts.bad ? root.inkOnErrContainer : root.surface; onClicked: ts.visible = false }
        }
    }

    // ---- small parts (the Android app's look) -----------------------------------------
    component LinkText: Text {
        id: lt
        signal clicked()
        font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold
        color: root.primary
        font.underline: ltm.containsMouse
        MouseArea { id: ltm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lt.clicked() }
    }
    component Pill: Rectangle {
        id: pl
        property string text: ""
        property bool strong: false
        implicitWidth: plt.implicitWidth + 16; implicitHeight: 22; radius: 11
        color: strong ? root.primary : root.alpha(root.primary, 0.16)
        Text {
            id: plt
            anchors.centerIn: parent
            text: pl.text
            font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold
            color: pl.strong ? root.inkOnPrimary : root.primary
        }
    }
    component Btn: Rectangle {
        id: b
        property string text: ""
        property string icon: ""
        property string kind: "plain"   // plain, primary or danger
        property bool small: false
        signal clicked()
        implicitHeight: small ? 36 : 44
        implicitWidth: bl.implicitWidth + (small ? 26 : 34)
        radius: implicitHeight / 2
        opacity: enabled ? 1 : 0.45
        color: {
            const base = kind === "primary" ? root.primary : kind === "danger" ? root.alpha(root.err, 0.18) : root.cardHi
            return bm.pressed ? Qt.darker(base, 1.15) : bm.containsMouse ? Qt.lighter(base, 1.08) : base
        }
        scale: bm.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Row {
            id: bl
            anchors.centerIn: parent
            spacing: 8
            Text {
                visible: root.hasIcons && b.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: b.icon
                font.family: root.icons; font.pixelSize: b.small ? 18 : 20
                color: lbl.color
            }
            Text {
                id: lbl
                anchors.verticalCenter: parent.verticalCenter
                text: b.text
                font.family: root.font; font.pixelSize: b.small ? 13 : 14; font.weight: Font.DemiBold
                color: b.kind === "primary" ? root.inkOnPrimary : b.kind === "danger" ? root.err : root.ink
            }
        }
        MouseArea {
            id: bm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (b.enabled) b.clicked()
        }
    }
    component IconBtn: Rectangle {
        id: ib
        property string icon: ""
        property string tip: ""
        property int size: 36
        property color tint: root.ink
        signal clicked()
        implicitWidth: size; implicitHeight: size; radius: size / 2
        color: ibm.containsMouse ? root.alpha(tint, 0.12) : "transparent"
        Text {
            anchors.centerIn: parent
            text: root.hasIcons ? ib.icon : "•"
            font.family: root.hasIcons ? root.icons : root.font
            font.pixelSize: Math.round(ib.size * 0.58)
            color: ib.tint
        }
        MouseArea { id: ibm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
    }
}
