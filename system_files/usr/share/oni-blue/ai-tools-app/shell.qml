//@ pragma AppId com.onitsoga.OniBlue.AiTools
// Oni Blue: AI Tools. One window to find an AI tool by typing, then install, open or
// remove its desktop app, its command line or its code editor with a click. The desktop app
// comes first and its Install is the main button (it brings its command line along). Five
// groups: assistants, coding agents, agent managers, models on this PC, and Community (tools
// other people submitted, community/README.md in the repo). Each tool shows its
// maker's own pages, its license, what you need to use it, and how each form installs:
// where it comes from, what's checked, where it goes, how it updates and why it's done that
// way (ai-tools how(), and facts.json next to this file). The tools, and every change,
// come from /usr/libexec/oni-blue/ai-tools: `list --json` for what's there, then
// `install`, `remove`, `run` (an agent in the terminal) and `open` (a desktop app). Its
// own lines show live under the tool while it works. One change at a time; more clicks
// wait in line. Opened by /usr/libexec/oni-blue/ai-tools-app (one window); runs nothing
// once closed. `ujust ai` keeps the terminal list. docs/MAINTAINING.md → AI tools.
//
// Testing: ONI_AI_TOOLS_CMD swaps the helper, ONI_AI_SEARCH types into the search,
// ONI_AI_FILTER=installed shows only what's installed, ONI_AI_PICK=<id> picks a tool,
// ONI_AI_DO=<install|remove|update>:<id> starts a change (update:all, Update all), ONI_AI_SHOT=<png> saves a picture and
// quits (ONI_AI_SHOT_DELAY, ms), ONI_AI_HOW=1 opens How it installs on each form.
// scripts/test-aitools-app/run.sh shows each state.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    OniI18n { id: i18n }
    function t(s) { return i18n.tr(s) }

    // ---- the tools (ai-tools list --json) ---------------------------------------------------
    readonly property string tool: Quickshell.env("ONI_AI_TOOLS_CMD") || "/usr/libexec/oni-blue/ai-tools"
    // [{id, name, by, group (assistants|coding|managers|local|community), runs (pc|cloud|""), bg, also, letters,
    //   color, logo, site, code, docs, license, kind (open|source|mixed|closed), about, needs,
    //   community (who submitted it, or ""), withdrawn, cli, app, editor}]: cli, app and editor are null when the tool has none; each has `how`
    property var tools: []
    property bool loaded: false
    property bool listBad: false
    Process {
        id: listProc
        command: [root.tool, "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.tools = JSON.parse(text.trim().split("\n").pop()).filter(x => root.forms(x).some(p => p.ok))
                    root.listBad = false
                } catch (e) { root.listBad = true }
                root.loaded = true
                if (!root.cur && root.shown.length) root.picked = root.best().id
                root.startTest()
            }
        }
    }
    Component.onCompleted: listProc.running = true

    // ---- finding one: every word typed must be in its name, maker, command or app ---------
    property string query: Quickshell.env("ONI_AI_SEARCH") || ""
    property bool onlyInstalled: Quickshell.env("ONI_AI_FILTER") === "installed"
    property string picked: Quickshell.env("ONI_AI_PICK") || ""
    function plain(s) {
        s = String(s || "").toLowerCase()
        return typeof s.normalize === "function" ? s.normalize("NFD").replace(/[̀-ͯ]/g, "") : s
    }
    function words() { return plain(query).trim().split(/\s+/).filter(w => w) }
    function forms(x) { return [x.app, x.cli, x.editor].filter(p => !!p) }
    // The main Install button: the desktop app's when it has one for this PC, else the next form
    function lead(x) { const f = forms(x).find(p => p.ok && !p.installed); return f ? f.id : "" }
    function has(x) { return forms(x).some(p => p.installed) }
    function groupName(g) {
        return g === "assistants" ? t("Assistants") : g === "coding" ? t("Coding agents")
             : g === "managers" ? t("Agent managers") : g === "community" ? t("Community") : t("Run AI models on this PC")
    }
    // What's searched: the names and commands, the group, the kinds of forms it has (in this
    // language and in English: "ide", "bot"), and the names it had before (Cursor, Windsurf)
    function hay(x) {
        const kinds = (x.cli ? t("Command line") + " terminal cli " : "") + (x.app ? t("Desktop app") + " app desktop " : "")
                    + (x.editor ? t("Code editor") + " editor ide " : "")
        const group = groupName(x.group) + (x.group === "assistants" ? " assistant bot" : x.group === "coding" ? " coding agent"
                    : x.group === "managers" ? " manager orchestrator parallel worktree session" : x.group === "community" ? " community" : " model local")
        return plain([x.name, x.by, x.also, group, kinds].concat(forms(x).map(p => [p.name, p.id, p.cmd || ""].join(" "))).join(" "))
    }
    readonly property var shown: {
        const w = words()
        return tools.filter(x => (!onlyInstalled || has(x)) && w.every(p => hay(x).includes(p)))
    }
    readonly property int installedCount: tools.filter(x => has(x)).length
    // What typing lands on: a name or command that starts with what's typed, else the first match
    function best() {
        const w = words()
        const first = w.length ? w[0] : ""
        return shown.find(x => first && [x.name].concat(forms(x).map(p => p.name), x.cli ? [x.cli.cmd] : []).some(n => plain(n).startsWith(first))) || shown[0]
    }
    onQueryChanged: { const b = best(); if (b) picked = b.id }
    onOnlyInstalledChanged: if (!shown.some(x => x.id === picked) && shown.length) picked = shown[0].id
    readonly property var cur: tools.find(x => x.id === picked) || null
    function move(step) {
        if (!shown.length) return
        const i = shown.findIndex(x => x.id === picked)
        picked = shown[Math.max(0, Math.min(shown.length - 1, (i < 0 ? 0 : i + step)))].id
    }

    // ---- changes: one at a time, the rest wait in line --------------------------------------
    property var queue: []          // [{row, op, id, name}]
    property var job: null          // the one running
    property var logs: ({})         // row id → {op, name, state: waiting|running|ok|fail, lines, pct}
    function busy(id) { return (!!job && job.row === id) || queue.some(q => q.row === id) }
    function setLog(id, patch) {
        const all = Object.assign({}, logs)
        all[id] = Object.assign({}, all[id] || {}, patch)
        logs = all
    }
    function start(row, op, part) {
        if (busy(row.id)) return
        setLog(row.id, { op: op, name: part.name, state: "waiting", lines: [], pct: -1 })
        queue = queue.concat([{ row: row.id, op: op, id: part.id, name: part.name }])
        next()
    }
    function next() {
        if (job || !queue.length) return
        job = queue[0]
        queue = queue.slice(1)
        setLog(job.row, { state: "running" })
        // The installers' progress bars redraw with \r: each redraw becomes a line here
        jobProc.command = ["bash", "-c", 'set -o pipefail; "$0" "$@" 2>&1 | stdbuf -oL tr "\\r" "\\n"', tool, job.op].concat(job.id.split(" "))
        jobProc.running = true
    }
    // Colors and cursor moves out; a progress bar ("####   45.2%") only moves the bar
    function line(raw) {
        if (!job) return
        const s = raw.replace(/\x1b\][^\x07]*\x07/g, "").replace(/\x1b\[[0-9;?]*[A-Za-z]/g, "").replace(/\s+$/, "")
        const L = logs[job.row] || {}
        const bar = /^[\s#=>.\-]*?(\d{1,3}(?:[.,]\d+)?)\s?%$/.exec(s.trim())
        if (bar && /[#=]|^\s*\d/.test(s)) { setLog(job.row, { pct: Math.min(100, parseFloat(bar[1].replace(",", "."))) }); return }
        if (s.trim() === "") return
        setLog(job.row, { lines: (L.lines || []).concat([s]).slice(-300), pct: L.pct >= 100 ? -1 : L.pct })
    }
    Process {
        id: jobProc
        stdout: SplitParser { onRead: data => root.line(data) }
        onExited: (code, status) => { doneTimer.code = code; doneTimer.restart() }
    }
    // A moment for the last lines to arrive before the result shows
    Timer {
        id: doneTimer
        property int code: 0
        interval: 200
        onTriggered: {
            const j = root.job
            if (!j) return
            root.setLog(j.row, { state: code === 0 ? "ok" : "fail", pct: -1 })
            root.job = null
            listProc.running = true
            root.next()
        }
    }
    // Every installed tool looks for a newer version, one tool at a time (its forms together)
    function updateAll() {
        for (const x of tools) {
            const on = [x.cli, x.app, x.editor].filter(p => p && p.installed)
            if (on.length) start(x, "update", { id: on.map(p => p.id).join(" "), name: x.name })
        }
    }
    function toButtons() { if (cur) [appPart, cliPart, editorPart].some(p => p.visible && p.focusFirst()) }
    function visit(url) {
        if (!url) return
        Quickshell.execDetached(["xdg-open", url])
        say(t("Opening %1…").arg(url.replace(/^https:\/\//, "").replace(/\/$/, "")), false)
    }

    // ---- how a form installs, in words (the facts: ai-tools how()) -------------------------
    function upd(h) { return h.updates === "self" || h.updates === "daily" || h.updates === "reinstall" || h.updates === "web" || h.updates === "approved" || !h.updates ? "" : h.updates }
    function howLine(h, by) {
        const from = { script: t("%1's installer"), pypi: t("From PyPI"), npm: t("From npm"), oni: t("Oni Blue's installer"),
                       release: t("%1's GitHub release"), approved: t("%1's GitHub release"), apt: t("%1's signed package"), github: t("%1's GitHub release"),
                       download: t("%1's download"), own: t("%1's installer"), built: t("Built on this PC") }[h.method] || ""
        const up = h.updates === "self" ? t("updates itself") : h.updates === "daily" ? t("updated daily")
                 : h.updates === "approved" ? t("new versions are approved first")
                 : h.updates === "reinstall" ? t("no updates of its own") : h.updates === "web" ? t("updates from its web page")
                 : h.updates ? t("updates with %1").arg(h.updates) : ""
        return [from.indexOf("%1") >= 0 ? from.arg(by) : from, t("into your home folder"), up].filter(x => x).join(" · ")
    }
    function methodLong(h, by) {
        return ({ script: t("The install command %1 gives for Linux."),
                  pypi: t("%1's package on PyPI, Python's package index, installed with uv."),
                  npm: t("%1's package on npm, installed with npm."),
                  oni: t("%1's own release, installed by Oni Blue."),
                  release: t("The ready-made programs from %1's release."),
                  apt: t("%1's Debian package, from its signed repository, unpacked into your home folder."),
                  github: t("%1's release on GitHub."),
                  approved: t("%1's release on GitHub."),
                  download: t("%1's own download."),
                  own: t("%1's own installer."),
                  built: t("%1 has no download for Linux yet, so its own command builds the app on this PC.") }[h.method] || "").arg(by)
    }
    function checkText(h, by) {
        if (h.check === "none") return t("Not checked: %1 publishes no checksum for it. It comes over a secure connection (HTTPS).").arg(by)
        if (h.check === "signature") return t("Oni Blue checks %1's signature before anything is installed.").arg(by)
        if (h.method === "approved") return t("Oni Blue compares the download with the one it approved, and stops if they differ.")
        if (h.by === "npm") return t("npm compares the download with the checksum the npm registry keeps.")
        if (h.by === "uv") return t("uv compares the download with the checksum PyPI keeps.")
        if (h.by === "oni") return t("Oni Blue compares the download with the checksum %1 publishes, and stops if they differ.").arg(by)
        return t("Its installer compares the download with %1's checksum, and stops if they differ.").arg(by)
    }
    function updLong(h) {
        return h.updates === "self" ? t("It updates itself.")
             : h.updates === "daily" ? t("Oni Blue looks for a new version every day and installs it.")
             : h.updates === "reinstall" ? t("It doesn't update itself. For a newer version, remove it and install it again: your settings stay.")
             : h.updates === "approved" ? t("Oni Blue approves each new version first. It then arrives with Oni Blue's updates.")
             : h.updates === "web" ? t("With the Update now button on its web page.")
             : t("Run this in a terminal:")
    }
    function whyText(h, by) {
        return ({ script: t("You get the same version and updates as on any other Linux PC, and the system stays as it is."),
                  own: t("You get the same version and updates as on any other Linux PC, and the system stays as it is."),
                  pypi: t("That's where %1 publishes it. It stays in your home folder, apart from the system."),
                  npm: t("That's where %1 publishes it. It stays in your home folder, apart from the system."),
                  oni: t("%1's own installer needs an admin password and changes the system. This puts the same release in your home folder."),
                  release: t("%1's installer builds it from source when a download fails, which can take a long time. These are the same programs, ready-made."),
                  apt: t("%1 makes it for Debian and Ubuntu. Added to the system instead, it would have to be added again at every system update."),
                  github: t("It's %1's own build for Linux. In your home folder it leaves the system alone."),
                  approved: t("It's %1's own build for Linux. In your home folder it leaves the system alone."),
                  download: t("It's %1's own build for Linux. In your home folder it leaves the system alone."),
                  built: t("That's how %1 makes its app for Linux today, and how it updates it.") }[h.method] || "").arg(by)
    }
    function licenseText(x) {
        return x.kind === "open" ? t("Open source · %1").arg(x.license)
             : x.kind === "source" ? t("Source available · %1").arg(x.license)
             : x.kind === "mixed" ? t("Command line open source (%1), app closed source").arg(x.license)
             : x.kind === "closed" ? t("Closed source") : ""
    }
    function open(part, kind) {
        Quickshell.execDetached([tool, kind === "cli" ? "run" : "open", part.id])
        say(t("Opening %1…").arg(part.name), false)
    }

    // ---- a note at the bottom; closing while a change runs asks once more ------------------
    property string note: ""
    property bool noteBad: false
    function say(text, bad) { note = text; noteBad = !!bad; noteTimer.restart() }
    Timer { id: noteTimer; interval: 6000; onTriggered: root.note = "" }
    property bool closeArmed: false
    Timer { id: armTimer; interval: 6000; onTriggered: root.closeArmed = false }
    function close() {
        if (job && !closeArmed) {
            closeArmed = true
            armTimer.restart()
            say(t("%1 isn't finished yet. Close again to stop it.").arg(job.name), true)
            return
        }
        Qt.quit()
    }

    // ---- colors and fonts (DMS, with Oni Blue night as the fallback), like Security --------
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/dms"
    FileView { id: colorFile; path: root.cacheDir + "/dms-colors.json"; blockLoading: true; watchChanges: true; onFileChanged: reload() }
    FileView { id: typeFile; path: root.cacheDir + "/dms-typography.json"; blockLoading: true }
    readonly property var dms: {
        try {
            const c = JSON.parse(colorFile.text())
            return (c.colors && c.colors[c.mode === "light" ? "light" : "dark"]) || {}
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
    readonly property color err: col("error", "#FFB4AB")
    readonly property color errContainer: col("error_container", "#93000A")
    readonly property color inkOnErrContainer: col("on_error_container", "#FFDAD6")
    readonly property color outline: col("outline_variant", "#44474F")
    readonly property string font: { try { return JSON.parse(typeFile.text()).fontFamily || "Inter" } catch (e) { return "Inter" } }
    FontLoader {
        id: iconFont
        source: "file:///usr/share/oni-blue/fonts/MaterialSymbolsRounded.ttf"
    }
    readonly property bool hasIcons: iconFont.status === FontLoader.Ready
    readonly property string icons: iconFont.name || "Material Symbols Rounded"
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ---- the window --------------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: "AI Tools"         // never translated: ai-tools-app finds the open window by it
        implicitWidth: 1000
        implicitHeight: Math.min(820, Math.max(600, (screen ? screen.height : 1000) - 120))
        color: root.surface
        visible: true
        // Closed by the compositor (Super+Q): Quickshell can't refuse that, so while a change runs
        // the window comes back once with close()'s warning (false, then true: true alone doesn't show it)
        onVisibleChanged: if (!visible) { if (root.job && !root.closeArmed) Qt.callLater(() => { win.visible = false; win.visible = true }); root.close() }

        Rectangle {
            id: bg
            anchors.fill: parent
            color: root.surface
            focus: true
            LayoutMirroring.enabled: i18n.rtl
            LayoutMirroring.childrenInherit: true
            // Typing anywhere goes to the search
            Keys.onPressed: (e) => {
                if (e.text && e.text.length === 1 && e.text >= " " && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                    search.focusIt()
                    root.query += e.text
                    e.accepted = true
                } else if (e.key === Qt.Key_Escape) { if (search.active) root.close(); else search.focusIt(); e.accepted = true }
                else if (e.key === Qt.Key_F && (e.modifiers & Qt.ControlModifier)) { search.focusIt(); e.accepted = true }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ── Find: the search and the list ──
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 360
                    color: root.side
                    DragStrip { anchors { left: parent.left; right: parent.right; top: parent.top } }
                    ColumnLayout {
                        anchors { fill: parent; margins: 16; topMargin: 22; bottomMargin: 0 }
                        spacing: 12
                        RowLayout {
                            spacing: 12
                            Layout.bottomMargin: 2
                            Rectangle {
                                implicitWidth: 40; implicitHeight: 40; radius: 12
                                color: root.primaryContainer
                                Text { anchors.centerIn: parent; visible: root.hasIcons; text: "smart_toy"; font.family: root.icons; font.pixelSize: 24; color: root.inkOnPrimaryContainer }
                            }
                            Text { text: root.t("AI Tools"); font.family: root.font; font.pixelSize: 21; font.weight: Font.DemiBold; color: root.ink }
                        }
                        SearchField { id: search; Layout.fillWidth: true }
                        Seg {
                            Layout.fillWidth: true
                            model: [root.t("All"), root.installedCount ? root.t("Installed (%1)").arg(root.installedCount) : root.t("Installed")]
                            current: root.onlyInstalled ? 1 : 0
                            onPicked: i => root.onlyInstalled = i === 1
                        }
                        Btn {
                            visible: root.onlyInstalled && root.installedCount > 0
                            enabled: !root.job && !root.queue.length
                            Layout.fillWidth: true
                            small: true
                            icon: "update"; text: root.t("Update all")
                            onClicked: root.updateAll()
                        }
                        Flickable {
                            id: list
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.leftMargin: -4; Layout.rightMargin: -4
                            contentWidth: width
                            contentHeight: rows.implicitHeight + 16
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            function ensure(y, h) {
                                if (y < contentY) contentY = Math.max(0, y - 8)
                                else if (y + h > contentY + height) contentY = Math.min(contentHeight - height, y + h - height + 8)
                            }
                            ColumnLayout {
                                id: rows
                                x: 4; width: list.width - 8
                                spacing: 2
                                Repeater {
                                    // Group names go in front of each group's first tool
                                    model: root.shown.map((x, i) => ({ tool: x, head: i === 0 || root.shown[i - 1].group !== x.group }))
                                    ColumnLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            visible: modelData.head
                                            Layout.fillWidth: true; Layout.topMargin: 10; Layout.bottomMargin: 4; Layout.leftMargin: 10
                                            horizontalAlignment: Text.AlignLeft
                                            text: root.groupName(modelData.tool.group)
                                            font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: root.dim
                                        }
                                        ToolRow { tool: modelData.tool; Layout.fillWidth: true }
                                    }
                                }
                                // Makers can add their own: how to, on GitHub
                                Btn {
                                    visible: root.loaded && !root.onlyInstalled && root.query === ""
                                    Layout.topMargin: 14; Layout.leftMargin: 10
                                    small: true
                                    icon: "add"; text: root.t("Submit a tool")
                                    onClicked: root.visit("https://github.com/Onitsoga-Labs/oni-blue/tree/main/community")
                                }
                                // Nothing found: say what to try
                                ColumnLayout {
                                    visible: root.loaded && !root.listBad && !root.shown.length
                                    Layout.fillWidth: true; Layout.topMargin: 18; Layout.leftMargin: 10; Layout.rightMargin: 10
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                        text: root.query.trim() ? root.t("Nothing matches “%1”.").arg(root.query.trim()) : root.t("Nothing installed yet.")
                                        font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.ink
                                    }
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                        visible: root.query.trim() !== ""
                                        text: root.t("Try a maker, such as Google, or a command, such as claude.")
                                        font.family: root.font; font.pixelSize: 13; color: root.dim
                                    }
                                    Btn {
                                        Layout.topMargin: 6
                                        small: true
                                        visible: root.onlyInstalled || root.query !== ""
                                        text: root.t("Show all")
                                        onClicked: { root.onlyInstalled = false; root.query = ""; search.focusIt() }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── The tool you picked ──
                Item {
                    id: main
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    DragStrip { anchors { left: parent.left; right: parent.right; top: parent.top } }
                    OniWindowButtons {
                        z: 2
                        anchors { top: parent.top; right: parent.right; topMargin: 10; rightMargin: 12 }
                        window: win
                        words: i18n
                        icons: root.icons
                        ink: root.dim
                        closeFill: root.col("secondary_container", "#3B4858")
                        closeInk: root.col("on_secondary_container", "#D7E3F7")
                        onCloseRequested: root.close()
                    }

                    Text {
                        visible: root.loaded && root.listBad
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 64, 480)
                        wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                        text: root.t("Couldn't read the list of AI tools. Close this window and open it again.")
                        font.family: root.font; font.pixelSize: 15; color: root.dim
                    }

                    Flickable {
                        id: page
                        anchors { fill: parent; topMargin: 52 }
                        visible: !!root.cur
                        contentWidth: width
                        contentHeight: detail.implicitHeight + 110   // room for the note at the bottom
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ColumnLayout {
                            id: detail
                            readonly property var x0: root.cur || ({ cli: null, app: null, editor: null })
                            readonly property var log: root.cur ? root.logs[root.cur.id] : undefined
                            readonly property bool working: !!root.cur && root.busy(root.cur.id)
                            x: (page.width - width) / 2
                            width: Math.min(page.width - 64, 640)
                            spacing: 16

                            // Who makes it, and what it is
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.bottomMargin: 8
                                spacing: 18
                                Tile { size: 72; letters: detail.x0.letters || ""; tint: detail.x0.color || root.primaryContainer; logo: detail.x0.logo || "" }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                                        text: detail.x0.name || ""
                                        font.family: root.font; font.pixelSize: 28; font.weight: Font.DemiBold; color: root.ink
                                    }
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                        text: (detail.x0.group === "assistants" ? root.t("AI assistant by %1")
                                              : detail.x0.group === "coding" ? root.t("Coding agent by %1")
                                              : detail.x0.group === "managers" ? root.t("Agent manager by %1")
                                              : detail.x0.group === "community" ? root.t("Community tool by %1")
                                              : root.t("AI models on this PC, by %1")).arg(detail.x0.by || "")
                                        font.family: root.font; font.pixelSize: 14; color: root.dim
                                    }
                                }
                            }
                            // What it does, in one line
                            Text {
                                visible: (detail.x0.about || "") !== ""
                                Layout.fillWidth: true; Layout.topMargin: -10
                                wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                text: root.t(detail.x0.about || "")
                                font.family: root.font; font.pixelSize: 15; color: root.ink
                            }
                            // Its maker's own pages, and its license
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Btn { visible: (detail.x0.site || "") !== ""; small: true; icon: "public"; text: root.t("Website"); onClicked: root.visit(detail.x0.site) }
                                Btn { visible: (detail.x0.code || "") !== ""; small: true; icon: "code"; text: root.t("Source code"); onClicked: root.visit(detail.x0.code) }
                                Btn { visible: (detail.x0.docs || "") !== ""; small: true; icon: "menu_book"; text: root.t("Docs"); onClicked: root.visit(detail.x0.docs) }
                                Rectangle {
                                    visible: root.licenseText(detail.x0) !== ""
                                    implicitHeight: 36; implicitWidth: licText.implicitWidth + 28; radius: 18
                                    color: "transparent"; border.width: 1; border.color: root.outline
                                    Text {
                                        id: licText
                                        anchors.centerIn: parent
                                        text: root.licenseText(detail.x0)
                                        font.family: root.font; font.pixelSize: 13; color: root.dim
                                    }
                                }
                            }

                            // Someone else submitted it: who, and what approval does and doesn't mean
                            Rectangle {
                                visible: (detail.x0.community || "") !== ""
                                Layout.fillWidth: true
                                implicitHeight: comFact.implicitHeight + 32
                                radius: 20
                                color: detail.x0.withdrawn ? root.alpha(root.errContainer, 0.45) : root.card
                                Fact {
                                    id: comFact
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 16 }
                                    icon: detail.x0.withdrawn ? "error" : "groups"
                                    text: detail.x0.withdrawn ? root.t("Oni Blue took this tool off its list. Remove it.")
                                          : root.t("Submitted by %1, not made by Oni Blue. Each version is checked and approved before it's listed here, but no check can prove a program is safe.").arg(detail.x0.community || "")
                                }
                            }

                            // An assistant: where it does its work, and what runs in the background
                            ColumnLayout {
                                visible: (detail.x0.runs || "") !== "" || (detail.x0.bg || "") !== "" || (detail.x0.needs || "") !== ""
                                Layout.fillWidth: true
                                spacing: 8
                                Fact {
                                    visible: (detail.x0.needs || "") !== ""
                                    icon: "key"
                                    text: root.t("To use it: %1").arg(root.t(detail.x0.needs || ""))
                                }
                                Fact {
                                    visible: (detail.x0.runs || "") !== ""
                                    icon: detail.x0.runs === "cloud" ? "cloud" : "computer"
                                    text: detail.x0.runs === "cloud"
                                          ? root.t("It works on a computer in the cloud and keeps going while this PC is off. Anything you give it goes to that computer.")
                                          : root.t("It runs on this PC and uses the AI model you pick: an online one, or one that runs here too.")
                                }
                                Fact {
                                    visible: (detail.x0.bg || "") !== ""
                                    icon: "forum"
                                    text: root.t("It runs only while you use it. To message it from chat apps such as Telegram, run %1 in a terminal. It then starts when you sign in.").arg(detail.x0.bg || "")
                                }
                            }

                            // Its desktop app, its command line and its code editor: the ones its maker makes.
                            // Install is the main button on the first one that isn't installed: the desktop app
                            // when there's one for this PC (it brings its command line along)
                            Part {
                                id: appPart
                                readonly property var p: detail.x0.app
                                visible: !!p
                                part: p || {}
                                by: detail.x0.by || ""
                                icon: "desktop_windows"
                                kind: root.t("Desktop app")
                                about: root.t("Works in its own window.")
                                canOpen: !!(p && p.open)
                                lead: !!p && root.lead(detail.x0) === p.id
                                hint: !p ? "" : !p.ok ? root.t("%1 isn't made for this kind of PC yet.").arg(p.name)
                                      : !p.installed && detail.x0.cli && !detail.x0.cli.installed ? root.t("Comes with its command line, %1.").arg(detail.x0.cli.name) : ""
                                onInstall: root.start(root.cur, "install", p)
                                onRemove: root.start(root.cur, "remove", p)
                                onUpdate: root.start(root.cur, "update", p)
                                onOpenIt: root.open(p, "app")
                            }
                            Part {
                                id: cliPart
                                readonly property var p: detail.x0.cli
                                visible: !!p
                                part: p || {}
                                by: detail.x0.by || ""
                                icon: "terminal"
                                kind: root.t("Command line")
                                about: root.t("Works in a terminal.")
                                command: p ? p.cmd : ""
                                canOpen: !!(p && p.open)
                                lead: !!p && root.lead(detail.x0) === p.id
                                hint: p && p.installed && detail.x0.app && detail.x0.app.installed
                                      ? root.t("Removing it also removes the desktop app, %1.").arg(detail.x0.app.name) : ""
                                onInstall: root.start(root.cur, "install", p)
                                onRemove: root.start(root.cur, "remove", p)
                                onUpdate: root.start(root.cur, "update", p)
                                onOpenIt: root.open(p, "cli")
                            }
                            Part {
                                id: editorPart
                                readonly property var p: detail.x0.editor
                                visible: !!p
                                part: p || {}
                                by: detail.x0.by || ""
                                icon: "code"
                                kind: root.t("Code editor")
                                about: root.t("A code editor with the AI built in.")
                                canOpen: !!(p && p.open)
                                lead: !!p && root.lead(detail.x0) === p.id
                                hint: p && !p.ok ? root.t("%1 isn't made for this kind of PC yet.").arg(p.name) : ""
                                onInstall: root.start(root.cur, "install", p)
                                onRemove: root.start(root.cur, "remove", p)
                                onUpdate: root.start(root.cur, "update", p)
                                onOpenIt: root.open(p, "editor")
                            }

                            // What it's doing, or what it did: its own lines
                            Rectangle {
                                id: act
                                visible: !!detail.log
                                Layout.fillWidth: true
                                implicitHeight: actCol.implicitHeight + 40
                                radius: 24
                                color: detail.log && detail.log.state === "fail" ? root.alpha(root.errContainer, 0.45) : root.card
                                readonly property var lg: detail.log || ({})
                                ColumnLayout {
                                    id: actCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                                    spacing: 12
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12
                                        Text {
                                            id: actIcon
                                            visible: root.hasIcons
                                            text: act.lg.state === "ok" ? "check_circle" : act.lg.state === "fail" ? "error" : act.lg.state === "waiting" ? "schedule" : "progress_activity"
                                            font.family: root.icons; font.pixelSize: 24
                                            color: act.lg.state === "fail" ? root.err : root.primary
                                            RotationAnimation on rotation {
                                                running: act.lg.state === "running"
                                                from: 0; to: 360; duration: 1100; loops: Animation.Infinite
                                                onRunningChanged: if (!running) actIcon.rotation = 0
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                            text: {
                                                const n = act.lg.name || "", inst = act.lg.op === "install", upd = act.lg.op === "update"
                                                switch (act.lg.state) {
                                                case "waiting": return (upd ? root.t("Waiting to update %1…") : inst ? root.t("Waiting to install %1…") : root.t("Waiting to remove %1…")).arg(n)
                                                case "running": return (upd ? root.t("Updating %1…") : inst ? root.t("Installing %1…") : root.t("Removing %1…")).arg(n)
                                                case "ok": return (upd ? root.t("%1 is up to date.") : inst ? root.t("%1 is installed.") : root.t("%1 is removed.")).arg(n)
                                                case "fail": return (upd ? root.t("%1 couldn't be updated.") : inst ? root.t("%1 didn't install.") : root.t("%1 couldn't be removed.")).arg(n)
                                                }
                                                return ""
                                            }
                                            font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold
                                            color: act.lg.state === "fail" ? root.inkOnErrContainer : root.ink
                                        }
                                    }
                                    // The bar: how much is downloaded, or that it's busy
                                    Rectangle {
                                        visible: act.lg.state === "running"
                                        Layout.fillWidth: true
                                        implicitHeight: 6; radius: 3
                                        color: root.cardHi
                                        clip: true
                                        Rectangle {
                                            visible: act.lg.pct >= 0
                                            height: parent.height; radius: 3
                                            width: parent.width * Math.max(0, act.lg.pct || 0) / 100
                                            color: root.primary
                                            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        }
                                        Rectangle {
                                            id: sweep
                                            visible: !(act.lg.pct >= 0)
                                            height: parent.height; radius: 3
                                            width: parent.width * 0.28
                                            color: root.primary
                                            NumberAnimation on x {
                                                running: sweep.visible && act.visible
                                                from: -sweep.width; to: sweep.parent.width; duration: 1300
                                                loops: Animation.Infinite; easing.type: Easing.InOutQuad
                                            }
                                        }
                                    }
                                    // Its lines, newest at the bottom; they can be selected and copied
                                    Rectangle {
                                        visible: (act.lg.lines || []).length > 0
                                        Layout.fillWidth: true
                                        implicitHeight: Math.min(logText.implicitHeight + 24, 240)
                                        radius: 14
                                        color: root.alpha(root.surface, 0.7)
                                        Flickable {
                                            id: logFlick
                                            anchors { fill: parent; margins: 12 }
                                            contentWidth: width
                                            contentHeight: logText.implicitHeight
                                            clip: true
                                            boundsBehavior: Flickable.StopAtBounds
                                            onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
                                            TextEdit {
                                                id: logText
                                                width: logFlick.width
                                                readOnly: true; selectByMouse: true
                                                wrapMode: TextEdit.WrapAnywhere
                                                text: (act.lg.lines || []).join("\n")
                                                font.family: "monospace"; font.pixelSize: 12
                                                color: act.lg.state === "fail" ? root.inkOnErrContainer : root.dim
                                                selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
                                            }
                                        }
                                    }
                                }
                            }

                            // What installing any of them does to this PC: the same for every tool here
                            Rectangle {
                                Layout.fillWidth: true; Layout.topMargin: 4
                                implicitHeight: pcCol.implicitHeight + 40
                                radius: 24
                                color: "transparent"
                                border.width: 1; border.color: root.outline
                                ColumnLayout {
                                    id: pcCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                                    spacing: 10
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft; wrapMode: Text.WordWrap
                                        text: root.t("What installing does to your PC")
                                        font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.ink
                                    }
                                    Fact { icon: "home"; small: true; text: root.t("No admin password: each one goes into your home folder.") }
                                    Fact { icon: "system_update_alt"; small: true; text: root.t("System updates stay the same. Nothing is added to the system, so updates take no longer and a tool can't hold them up.") }
                                    Fact { icon: "delete"; small: true; text: root.t("Removing one deletes the program. Its settings and sign-ins stay, so installing it again picks up where you left off.") }
                                    Fact { icon: "person"; small: true; text: root.t("Each one runs as you: it can open your files, and agents can run commands. Install the ones you trust.") }
                                    Fact { icon: "terminal"; small: true; text: root.t("In a terminal: ujust ai.") }
                                }
                            }
                        }
                    }

                    // ── A note at the bottom ──
                    Rectangle {
                        z: 3
                        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 20 }
                        width: Math.min(parent.width - 48, 560)
                        visible: root.note !== ""
                        implicitHeight: nl.implicitHeight + 24
                        radius: 16
                        color: root.noteBad ? root.errContainer : root.cardHi
                        border.width: 1; border.color: root.outline
                        RowLayout {
                            id: nl
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 16 }
                            spacing: 12
                            Text {
                                visible: root.hasIcons
                                text: root.noteBad ? "error" : "open_in_new"
                                font.family: root.icons; font.pixelSize: 22; color: root.noteBad ? root.inkOnErrContainer : root.primary
                            }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                text: root.note
                                font.family: root.font; font.pixelSize: 14; color: root.noteBad ? root.inkOnErrContainer : root.ink
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- testing --------------------------------------------------------------------------------
    property bool tested: false
    function startTest() {
        const d = (Quickshell.env("ONI_AI_DO") || "").split(":")
        if (tested || d.length !== 2) return
        tested = true
        if (d[0] === "update" && d[1] === "all") { updateAll(); return }
        const row = tools.find(x => forms(x).some(p => p.id === d[1]))
        if (row) start(row, d[0], forms(row).find(p => p.id === d[1]))
    }
    Timer {
        running: (Quickshell.env("ONI_AI_SHOT") || "") !== ""
        interval: Number(Quickshell.env("ONI_AI_SHOT_DELAY") || 2500)
        onTriggered: bg.grabToImage(r => { r.saveToFile(Quickshell.env("ONI_AI_SHOT")); Qt.quit() })
    }
    Timer { running: true; interval: 50; onTriggered: search.focusIt() }

    // ================= parts =================
    // The top strip moves the window and a double-click maximizes, like DMS's headers. It
    // moves only once the pointer moves, so a double-click still arrives.
    component DragStrip: MouseArea {
        height: 52
        property point p0
        onPressed: (m) => p0 = Qt.point(m.x, m.y)
        onPositionChanged: (m) => { if (pressed && Math.abs(m.x - p0.x) + Math.abs(m.y - p0.y) > 6) win.startSystemMove() }
        onDoubleClicked: win.maximized = !win.maximized
    }

    // A tool's tile: its maker's logo on a light tile, as the maker drew it (some ask that
    // theirs not be recolored, and dark marks need the light ground), or, for a tool with
    // no logo in ai-tools-app/logos, its letters on its color
    component Tile: Rectangle {
        id: tl
        property int size: 36
        property string letters: ""
        property color tint: "#2F4A7A"
        property string logo: ""
        readonly property bool hasLogo: logo !== "" && mark.status !== Image.Error
        implicitWidth: size; implicitHeight: size
        radius: size * 0.27
        color: hasLogo ? "#F4F5F7" : tint
        border.width: hasLogo ? 1 : 0
        border.color: Qt.rgba(0, 0, 0, 0.08)
        gradient: hasLogo ? null : grad
        Gradient {
            id: grad
            GradientStop { position: 0; color: Qt.lighter(tl.tint, 1.18) }
            GradientStop { position: 1; color: tl.tint }
        }
        Image {
            id: mark
            visible: tl.hasLogo
            anchors.centerIn: parent
            width: Math.round(tl.size * 0.64); height: width
            sourceSize.width: width * 2; sourceSize.height: height * 2
            fillMode: Image.PreserveAspectFit
            smooth: true; mipmap: true
            source: tl.logo === "" ? "" : "file://" + tl.logo
        }
        Text {
            visible: !tl.hasLogo
            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
            text: tl.letters
            font.family: root.font; font.weight: Font.Bold
            font.pixelSize: tl.size * (tl.letters.length <= 2 ? 0.40 : 0.31)
            color: "#FFFFFF"
        }
    }

    // The search: type a name, a maker or a command. Arrows move through the list, Enter
    // goes to the picked tool's first button, Escape clears it (then closes the window)
    component SearchField: Rectangle {
        id: sf
        function focusIt() { ti.forceActiveFocus() }
        readonly property bool active: ti.activeFocus
        implicitHeight: 48
        radius: 14
        color: root.cardHi
        border.width: ti.activeFocus ? 2 : 0
        border.color: root.primary
        Text {
            id: lens
            visible: root.hasIcons
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            text: "search"; font.family: root.icons; font.pixelSize: 22; color: root.dim
        }
        TextInput {
            id: ti
            anchors {
                left: lens.visible ? lens.right : parent.left; right: clear.visible ? clear.left : parent.right
                leftMargin: lens.visible ? 10 : 16; rightMargin: 8; verticalCenter: parent.verticalCenter
            }
            text: root.query
            onTextEdited: root.query = text
            font.family: root.font; font.pixelSize: 15; color: root.ink
            selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
            clip: true
            activeFocusOnTab: true
            Accessible.role: Accessible.EditableText
            Accessible.name: root.t("Search by name, maker or command")
            Keys.onDownPressed: root.move(1)
            Keys.onUpPressed: root.move(-1)
            Keys.onReturnPressed: root.toButtons()
            Keys.onEnterPressed: root.toButtons()
            Keys.onEscapePressed: (e) => { if (root.query !== "") root.query = ""; else root.close() }
            Text {
                anchors.fill: parent; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignLeft
                visible: !parent.text
                text: root.t("Search by name, maker or command")
                elide: Text.ElideRight
                font.family: root.font; font.pixelSize: 15; color: root.dim
            }
        }
        Text {
            id: clear
            visible: root.query !== "" && root.hasIcons
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            text: "close"; font.family: root.icons; font.pixelSize: 20; color: root.dim
            Accessible.role: Accessible.Button
            Accessible.name: root.t("Clear")
            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: { root.query = ""; sf.focusIt() } }
        }
    }

    // One tool in the list: tile, name, maker, and a mark when it's installed or busy
    component ToolRow: Rectangle {
        id: tr0
        property var tool: ({})
        readonly property bool on: root.picked === tool.id
        readonly property bool working: root.busy(tool.id)
        implicitHeight: 58
        radius: 14
        color: on ? root.primaryContainer : rm.containsMouse ? root.alpha(root.ink, 0.06) : "transparent"
        Accessible.role: Accessible.ListItem
        Accessible.name: tool.name + (root.has(tool) ? ", " + root.t("Installed") : "")
        onOnChanged: if (on) list.ensure(mapToItem(rows, 0, 0).y, height)
        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 14 }
            spacing: 12
            Tile { size: 38; letters: tr0.tool.letters || ""; tint: tr0.tool.color || root.primaryContainer; logo: tr0.tool.logo || "" }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                    text: tr0.tool.name || ""
                    font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold
                    color: tr0.on ? root.inkOnPrimaryContainer : root.ink
                }
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                    text: tr0.tool.by || ""
                    font.family: root.font; font.pixelSize: 12
                    color: tr0.on ? root.alpha(root.inkOnPrimaryContainer, 0.8) : root.dim
                }
            }
            Text {
                id: mark
                visible: root.hasIcons && tr0.working
                text: "progress_activity"
                font.family: root.icons; font.pixelSize: 20
                color: tr0.on ? root.inkOnPrimaryContainer : root.primary
                RotationAnimation on rotation {
                    running: tr0.working
                    from: 0; to: 360; duration: 1100; loops: Animation.Infinite
                    onRunningChanged: if (!running) mark.rotation = 0
                }
            }
            // Its forms, one small mark each: desktop app, command line, code editor. Filled in
            // the accent color once installed, faint until then
            Row {
                visible: root.hasIcons && !tr0.working
                spacing: 3
                Repeater {
                    model: [["desktop_windows", tr0.tool.app], ["terminal", tr0.tool.cli], ["code", tr0.tool.editor]].filter(f => !!f[1] && f[1].ok)
                    Text {
                        required property var modelData
                        text: modelData[0]
                        font.family: root.icons; font.pixelSize: 17
                        font.variableAxes: { "FILL": modelData[1].installed ? 1 : 0 }
                        color: modelData[1].installed ? (tr0.on ? root.inkOnPrimaryContainer : root.primary)
                                                      : root.alpha(tr0.on ? root.inkOnPrimaryContainer : root.dim, 0.5)
                    }
                }
            }
        }
        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.picked = tr0.tool.id }
    }

    // A part of a tool (its desktop app, command line or code editor): what it is, whether it's
    // installed, the buttons, and how it installs: one line, and Details for the rest.
    // lead: Install is the main button here.
    component Part: Rectangle {
        id: pt
        property var part: ({})
        property string by: ""           // the maker, for "Anthropic's installer"
        readonly property var how: part.how || ({})
        property bool open: Quickshell.env("ONI_AI_HOW") === "1"
        onPartChanged: open = Quickshell.env("ONI_AI_HOW") === "1"
        property string icon: ""
        property string kind: ""
        property string command: ""
        property string hint: ""
        property string about: ""     // what this form is, shown until it's installed
        property bool canOpen: false
        property bool lead: false
        readonly property string say: hint !== "" ? hint : !part.installed ? about : ""
        readonly property bool working: !!root.cur && root.busy(root.cur.id)
        signal install()
        signal remove()
        signal update()
        signal openIt()
        function focusFirst() {
            for (const b of [installB, openB, updateB, removeB]) if (b.visible && b.enabled) { b.forceActiveFocus(); return true }
            return false
        }
        Layout.fillWidth: true
        implicitHeight: pc.implicitHeight + 40
        radius: 24
        color: root.card
        ColumnLayout {
            id: pc
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
            spacing: 12
            // Installed: Open, Update and Remove go on their own line, under the name
            GridLayout {
                Layout.fillWidth: true
                columns: pt.part.installed ? (root.hasIcons ? 2 : 1) : (root.hasIcons ? 3 : 2)
                columnSpacing: 14; rowSpacing: 12
                Rectangle {
                    visible: root.hasIcons
                    implicitWidth: 40; implicitHeight: 40; radius: 20
                    color: root.cardHi
                    Text { anchors.centerIn: parent; text: pt.icon; font.family: root.icons; font.pixelSize: 22; color: pt.part.installed ? root.primary : root.dim }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Text {
                            Layout.fillWidth: pt.command === ""
                            elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                            text: pt.part.name || ""
                            font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold; color: root.ink
                        }
                        // The command you type in a terminal
                        Rectangle {
                            visible: pt.command !== ""
                            implicitWidth: cmdText.implicitWidth + 16; implicitHeight: 24; radius: 8
                            color: root.cardHi
                            Text {
                                id: cmdText
                                anchors.centerIn: parent
                                text: pt.command
                                font.family: "monospace"; font.pixelSize: 13; color: root.ink
                            }
                        }
                        Item { visible: pt.command !== ""; Layout.fillWidth: true }
                    }
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                        text: pt.kind + " · " + (pt.part.installed ? root.t("Installed") : root.t("Not installed"))
                        font.family: root.font; font.pixelSize: 13
                        color: pt.part.installed ? root.primary : root.dim
                    }
                }
                // A narrow (tiled) window: the buttons wrap
                Flow {
                    spacing: 8
                    visible: pt.part.ok !== false
                    Layout.columnSpan: pt.part.installed && root.hasIcons ? 2 : 1
                    Layout.leftMargin: pt.part.installed && root.hasIcons ? 54 : 0
                    Layout.fillWidth: !!pt.part.installed
                    Layout.preferredWidth: pt.part.installed ? -1 : installB.implicitWidth
                    Btn {
                        id: openB
                        visible: !!pt.part.installed && pt.canOpen
                        enabled: !pt.working
                        icon: "open_in_new"; text: root.t("Open")
                        onClicked: pt.openIt()
                    }
                    Btn {
                        id: updateB
                        visible: !!pt.part.installed
                        enabled: !pt.working
                        icon: "update"; text: root.t("Update")
                        onClicked: pt.update()
                    }
                    Btn {
                        id: removeB
                        visible: !!pt.part.installed
                        enabled: !pt.working
                        icon: "delete"; text: root.t("Remove")
                        onClicked: pt.remove()
                    }
                    Btn {
                        id: installB
                        visible: !pt.part.installed
                        enabled: !pt.working
                        kind: pt.lead ? "primary" : "plain"
                        icon: "download"; text: root.t("Install")
                        onClicked: pt.install()
                    }
                }
            }
            Text {
                visible: pt.say !== ""
                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                Layout.leftMargin: root.hasIcons ? 54 : 0
                text: pt.say
                font.family: root.font; font.pixelSize: 13; color: root.dim
            }
            // How it installs, in one line; Details opens where from, what's checked, where it
            // goes, how it updates and why
            Rectangle {
                visible: !!pt.how.method
                Layout.fillWidth: true; Layout.leftMargin: root.hasIcons ? 54 : 0
                implicitHeight: 1; color: root.outline
            }
            RowLayout {
                visible: !!pt.how.method
                Layout.fillWidth: true; Layout.leftMargin: root.hasIcons ? 54 : 0
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
                        text: root.t("How it installs")
                        font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: root.ink
                    }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                        text: root.howLine(pt.how, pt.by)
                        font.family: root.font; font.pixelSize: 13; color: root.dim
                    }
                }
                Btn {
                    small: true
                    icon: pt.open ? "expand_less" : "expand_more"
                    text: pt.open ? root.t("Less") : root.t("Details")
                    onClicked: pt.open = !pt.open
                }
            }
            ColumnLayout {
                visible: pt.open && !!pt.how.method
                Layout.fillWidth: true; Layout.leftMargin: root.hasIcons ? 54 : 0; Layout.topMargin: 4
                spacing: 12
                HowRow { icon: "download"; label: root.t("Comes from"); text: root.methodLong(pt.how, pt.by); code: pt.how.src || "" }
                HowRow {
                    visible: !!pt.how.check
                    icon: pt.how.check === "none" ? "gpp_maybe" : "verified_user"
                    label: root.t("Checked"); text: root.checkText(pt.how, pt.by)
                }
                HowRow { icon: "folder"; label: root.t("Goes to"); code: (pt.how.where || []).join("\n") }
                HowRow { visible: !!pt.how.updates; icon: "sync"; label: root.t("Updates"); text: root.updLong(pt.how); code: root.upd(pt.how) }
                HowRow { visible: !!pt.how.note; icon: "info"; label: root.t("Good to know"); text: root.t(pt.how.note || "") }
                HowRow { icon: "lightbulb"; label: root.t("Why this way"); text: root.whyText(pt.how, pt.by) }
            }
        }
    }

    // One fact about how a form installs: a label, its words, and any address, folder or
    // command in monospace (both can be selected and copied)
    component HowRow: RowLayout {
        id: hr
        property string icon: ""
        property string label: ""
        property string text: ""
        property string code: ""
        Layout.fillWidth: true
        spacing: 12
        Text {
            visible: root.hasIcons
            Layout.alignment: Qt.AlignTop
            text: hr.icon; font.family: root.icons; font.pixelSize: 18; color: root.primary
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
                text: hr.label
                font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold; color: root.dim
            }
            TextEdit {
                visible: hr.text !== ""
                Layout.fillWidth: true
                readOnly: true; selectByMouse: true
                wrapMode: TextEdit.Wrap; horizontalAlignment: Text.AlignLeft
                text: hr.text
                font.family: root.font; font.pixelSize: 13; color: root.ink
                selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
            }
            TextEdit {
                visible: hr.code !== ""
                Layout.fillWidth: true
                readOnly: true; selectByMouse: true
                wrapMode: TextEdit.WrapAnywhere; horizontalAlignment: Text.AlignLeft
                text: hr.code
                font.family: "monospace"; font.pixelSize: 12; color: root.ink
                selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
            }
        }
    }

    // One line about a tool, with its icon (what you need, where an assistant works, what runs in
    // the background; small: the notes about every tool at the bottom)
    component Fact: RowLayout {
        property string icon: ""
        property string text: ""
        property bool small: false
        Layout.fillWidth: true
        spacing: 12
        Text {
            visible: root.hasIcons
            Layout.alignment: Qt.AlignTop
            text: parent.icon; font.family: root.icons; font.pixelSize: parent.small ? 18 : 20; color: root.primary
        }
        Text {
            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
            text: parent.text
            font.family: root.font; font.pixelSize: parent.small ? 13 : 14; color: parent.small ? root.dim : root.ink
        }
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        property string icon: ""
        property string kind: "plain"   // plain or primary
        property bool small: false
        signal clicked()
        implicitHeight: small ? 36 : 40
        implicitWidth: bl.implicitWidth + (small ? 26 : 30)
        radius: implicitHeight / 2
        opacity: enabled ? 1 : 0.45
        color: {
            const base = kind === "primary" ? root.primary : root.cardHi
            return !enabled ? base : bm.pressed ? Qt.darker(base, 1.15) : bm.containsMouse ? Qt.lighter(base, 1.08) : base
        }
        border.width: activeFocus ? 2 : 0; border.color: root.ink
        activeFocusOnTab: true
        // A button that goes away (Install, once it's installed) hands the keys back to the search
        onVisibleChanged: if (!visible && activeFocus) search.focusIt()
        Accessible.role: Accessible.Button
        Accessible.name: text
        Keys.onSpacePressed: if (enabled) b.clicked()
        Keys.onReturnPressed: if (enabled) b.clicked()
        Keys.onEnterPressed: if (enabled) b.clicked()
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
                color: b.kind === "primary" ? root.inkOnPrimary : root.ink
            }
        }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; enabled: b.enabled; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }

    component Seg: Row {
        id: sg
        property var model: []
        property int current: 0
        signal picked(int i)
        spacing: 4
        Repeater {
            model: sg.model
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool on: sg.current === index
                implicitWidth: sl.implicitWidth + 28; implicitHeight: 36
                radius: 18
                color: on ? root.primaryContainer : sm.containsMouse ? root.alpha(root.ink, 0.06) : "transparent"
                border.width: activeFocus ? 2 : on ? 0 : 1; border.color: activeFocus ? root.primary : root.outline
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData
                Accessible.checked: on
                Keys.onSpacePressed: sg.picked(index)
                Keys.onReturnPressed: sg.picked(index)
                Text { id: sl; anchors.centerIn: parent; text: parent.modelData; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: parent.on ? root.inkOnPrimaryContainer : root.ink }
                MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sg.picked(parent.index) }
            }
        }
    }
}
