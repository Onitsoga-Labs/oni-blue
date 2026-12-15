//@ pragma AppId com.onitsoga.OniBlue.Tasks
// Oni Blue: Scheduled Tasks. Commands that run when you log in, when the computer
// starts, or on a schedule, as you or as the administrator; and every timer on the PC
// (yours, ONI BLUE's, Fedora's) to run now, switch off or on, or read its log. Fedora's
// atomic desktops have no cron: these are systemd timers. Everything goes through
// `oni-tasks` (JSON); administrator tasks are saved with pkexec (DMS's password prompt),
// and switching a system timer asks the same way (polkit).
// Opened by /usr/libexec/oni-blue/tasks-app (one window); runs nothing once closed.
// docs/MAINTAINING.md → Scheduled Tasks.
//
// Testing: ONI_TASKS_CMD swaps `oni-tasks`, ONI_TASKS_VIEW=mine|all picks the tab,
// ONI_TASKS_NEW=1 opens a new task, ONI_TASKS_SHOT=<png> saves a picture and quits.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    OniI18n { id: i18n }
    function t(s) { return i18n.tr(s) }

    // ---- what's there (oni-tasks list) ---------------------------------------------------------
    readonly property string helper: Quickshell.env("ONI_TASKS_CMD") || "/usr/libexec/oni-blue/oni-tasks"
    property var data: ({ linger: false, mine: [], timers: [] })
    property bool loaded: false
    property bool bad: false
    property string raw: ""
    Process {
        id: listProc
        command: [root.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim().split("\n").pop()
                if (root.loaded && line === root.raw) return
                try {
                    root.data = JSON.parse(line)
                    root.raw = line
                    root.bad = false
                } catch (e) { root.bad = !root.loaded }
                root.loaded = true
            }
        }
    }
    function refresh() { if (!listProc.running) listProc.running = true }
    Component.onCompleted: {
        refresh()
        if (Quickshell.env("ONI_TASKS_NEW")) newTask()
    }
    Timer { interval: 5000; repeat: true; running: true; onTriggered: root.refresh() }

    readonly property var mine: data.mine || []
    readonly property var timers: data.timers || []
    property string view: Quickshell.env("ONI_TASKS_VIEW") || "mine"

    // ---- doing ---------------------------------------------------------------------------------
    property string busy: ""        // the unit or task being changed
    function act(verb, scope, unit) {
        if (busy !== "") return
        busy = unit
        actProc.verb = verb
        actProc.command = [helper, verb, scope, unit]
        actProc.running = true
    }
    Process {
        id: actProc
        property string verb: ""
        stderr: StdioCollector { id: actErr }
        onExited: (code, status) => {
            root.busy = ""
            if (code === 0 && verb === "run") root.say(root.t("Started. Its log shows how it went."), false)
            else if (code !== 0 && !/dismissed|not authorized|Interactive authentication/i.test(actErr.text))
                root.say(root.t("That didn’t work: %1").arg(actErr.text.trim().split("\n").pop()), true)
            root.refresh()
        }
    }

    // The log of one unit, under its row
    property string logUnit: ""
    property string logText: ""
    function showLog(scope, unit) {
        if (logUnit === unit) { logUnit = ""; return }
        logUnit = unit
        logText = t("Reading…")
        logProc.command = [helper, "log", scope, unit]
        logProc.running = true
    }
    Process {
        id: logProc
        stdout: StdioCollector { onStreamFinished: root.logText = text.trim() || root.t("Nothing in its log yet.") }
    }

    // Saving and deleting one of ours; the administrator's go through pkexec
    function asScope(scope, args) { return scope === "system" ? ["pkexec", helper].concat(args) : [helper].concat(args) }
    property var editing: null      // the task being made or changed
    function newTask() {
        editing = { id: "", name: "", command: "", scope: "user", when: { kind: "login", every: 15, unit: "min", time: "09:00", day: "Mon", calendar: "" } }
    }
    function edit(task) {
        const w = Object.assign({ every: 15, unit: "min", time: "09:00", day: "Mon", calendar: "" }, task.when)
        editing = { id: task.id, name: task.name, command: task.command, scope: task.scope, when: w, enabled: task.enabled }
    }
    property string saveError: ""
    function save(task) {
        if (busy !== "") return
        saveError = ""
        busy = "save"
        saveProc.payload = JSON.stringify(task)
        saveProc.command = asScope(task.scope, ["save"])
        saveProc.running = true
    }
    Process {
        id: saveProc
        property string payload: ""
        stdinEnabled: true
        onStarted: { write(payload + "\n"); stdinEnabled = false }
        stderr: StdioCollector { id: saveErr }
        onExited: (code, status) => {
            stdinEnabled = true
            root.busy = ""
            if (code === 0) { root.editing = null; root.say(root.t("Saved."), false) }
            else if (code !== 126 && code !== 127) root.saveError = saveErr.text.trim().split("\n").pop() || root.t("That didn’t work.")
            root.refresh()
        }
    }
    function remove(task) {
        if (busy !== "") return
        busy = task.unit
        delProc.command = asScope(task.scope, ["delete", task.scope, task.id])
        delProc.running = true
    }
    Process {
        id: delProc
        onExited: (code, status) => {
            root.busy = ""
            if (code === 0) root.say(root.t("Deleted."), false)
            else if (code !== 126 && code !== 127) root.say(root.t("That didn’t work."), true)
            root.refresh()
        }
    }

    // ---- words ---------------------------------------------------------------------------------
    readonly property var loc: Qt.locale(i18n.locale === "en" ? "en_US" : i18n.locale)
    readonly property var dayKeys: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]   // Qt's order
    function dayName(d) { return loc.dayName(dayKeys.indexOf(d), Locale.LongFormat) }
    function count(n, one, many) { return n === 1 ? t(one) : t(many).arg(n) }
    function span(r) {
        switch (r.unit) {
        case "s": return count(r.n, "every second", "every %1 seconds")
        case "min": return count(r.n, "every minute", "every %1 minutes")
        case "h": return count(r.n, "every hour", "every %1 hours")
        case "d": return count(r.n, "every day", "every %1 days")
        case "w": return count(r.n, "every week", "every %1 weeks")
        }
        return r.text || ""
    }
    // A timer's rule (from oni-tasks list) in words
    function rule(r) {
        switch (r.k) {
        case "daily": return t("Every day at %1").arg(clock(r.time))
        case "weekly": return t("Every %1 at %2").arg(dayName(r.day)).arg(clock(r.time))
        case "monthly": return t("Every month on day %1 at %2").arg(r.day).arg(clock(r.time))
        case "every": return r.text ? r.text : cap(span(r))
        case "start": return t("Once, soon after start")
        }
        return r.text || ""
    }
    // "HH:MM" as this language writes the time of day
    function clock(hm) {
        const m = /^(\d{2}):(\d{2})$/.exec(hm || "")
        return m ? new Date(2000, 0, 1, Number(m[1]), Number(m[2])).toLocaleTimeString(loc, Locale.ShortFormat) : (hm || "")
    }
    function cap(s) { return s ? s.charAt(0).toLocaleUpperCase() + s.slice(1) : s }
    // One of our tasks' "when" in words
    function whenText(w) {
        switch (w.kind) {
        case "login": return t("When you log in")
        case "boot": return t("When the computer starts")
        case "every": return cap(span({ n: Number(w.every), unit: w.unit }))
        case "daily": return rule({ k: "daily", time: w.time })
        case "weekly": return rule({ k: "weekly", day: w.day, time: w.time })
        case "calendar": return w.calendar
        }
        return ""
    }
    function at(sec) {
        if (!sec) return ""
        const d = new Date(sec * 1000), now = new Date()
        const time = d.toLocaleTimeString(loc, Locale.ShortFormat)
        const day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime()
        const diff = Math.round((day(d) - day(now)) / 86400000)
        if (diff === 0) return t("today at %1").arg(time)
        if (diff === 1) return t("tomorrow at %1").arg(time)
        if (diff === -1) return t("yesterday at %1").arg(time)
        return d.toLocaleDateString(loc, Locale.ShortFormat) + " " + time
    }
    function times(x) {
        const parts = []
        if (x.running) parts.push(t("Running now"))
        else if (x.next) parts.push(t("Next %1").arg(at(x.next)))
        if (x.last) parts.push(t("Last ran %1").arg(at(x.last)))
        return parts.join(" · ")
    }
    function byText(b) {
        return ({ you: t("Yours"), oni: "ONI BLUE", admin: t("Added by an administrator"), system: t("Part of the system") })[b] || ""
    }

    // ---- a note at the bottom ------------------------------------------------------------------
    property string note: ""
    property bool noteBad: false
    function say(text, isBad) { note = text; noteBad = !!isBad; noteTimer.restart() }
    Timer { id: noteTimer; interval: 7000; onTriggered: root.note = "" }

    // ---- colors and fonts (DMS, with Oni Blue night as the fallback), like System Packages -----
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
    readonly property string mono: { try { return JSON.parse(typeFile.text()).monoFontFamily || "monospace" } catch (e) { return "monospace" } }
    FontLoader {
        id: iconFont
        source: "file:///usr/share/quickshell/dms/DCommon/assets/fonts/material-design-icons/variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
    }
    readonly property bool hasIcons: iconFont.status === FontLoader.Ready
    readonly property string icons: iconFont.name || "Material Symbols Rounded"
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ---- the window --------------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: "Scheduled Tasks"      // never translated: tasks-app finds the open window by it
        implicitWidth: 880
        implicitHeight: Math.min(820, Math.max(580, (screen ? screen.height : 1000) - 120))
        color: root.surface
        visible: true
        onVisibleChanged: if (!visible) Qt.quit()

        Rectangle {
            id: bg
            anchors.fill: parent
            color: root.surface
            focus: true
            LayoutMirroring.enabled: i18n.rtl
            LayoutMirroring.childrenInherit: true
            Keys.onEscapePressed: root.editing ? root.editing = null : Qt.quit()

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
                onCloseRequested: Qt.quit()
            }

            Flickable {
                id: page
                anchors { fill: parent; topMargin: 28 }
                contentWidth: width
                contentHeight: body.implicitHeight + 110
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: body
                    x: (page.width - width) / 2
                    width: Math.min(page.width - 64, 740)
                    spacing: 18

                    // What this is
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.rightMargin: 80
                        spacing: 16
                        Rectangle {
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: 48; implicitHeight: 48; radius: 14
                            color: root.primaryContainer
                            Text { anchors.centerIn: parent; visible: root.hasIcons; text: "schedule"; font.family: root.icons; font.pixelSize: 28; color: root.inkOnPrimaryContainer }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
                                text: root.t("Scheduled Tasks")
                                font.family: root.font; font.pixelSize: 24; font.weight: Font.DemiBold; color: root.ink
                            }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                text: root.t("Commands that run when you log in, when the computer starts, or on a schedule.")
                                font.family: root.font; font.pixelSize: 14; color: root.dim
                            }
                        }
                    }

                    // ── Making or changing a task ──
                    Editor { visible: root.editing !== null; Layout.fillWidth: true }

                    RowLayout {
                        visible: root.editing === null
                        Layout.fillWidth: true
                        spacing: 12
                        Seg {
                            model: [root.mine.length ? root.t("My tasks (%1)").arg(root.mine.length) : root.t("My tasks"),
                                    root.t("All timers (%1)").arg(root.timers.length)]
                            current: root.view === "all" ? 1 : 0
                            onPicked: i => root.view = i ? "all" : "mine"
                        }
                        Item { Layout.fillWidth: true }
                        Btn { kind: "primary"; text: root.t("New task"); onClicked: root.newTask() }
                    }

                    Text {
                        visible: root.loaded && root.bad
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                        text: root.t("Couldn’t read the list. Close this window and open it again.")
                        font.family: root.font; font.pixelSize: 15; color: root.dim
                    }

                    // ── My tasks ──
                    ColumnLayout {
                        visible: root.editing === null && root.view === "mine" && !root.bad
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: root.mine
                            TaskRow { required property var modelData; task: modelData; Layout.fillWidth: true }
                        }
                        Empty {
                            visible: root.loaded && !root.mine.length
                            icon: "event_repeat"
                            title: root.t("No tasks yet")
                            text: root.t("Run a command when you log in, when the computer starts, or every so often. New task makes one.")
                        }
                    }

                    // ── All timers ──
                    ColumnLayout {
                        visible: root.editing === null && root.view === "all" && !root.bad
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                            text: root.t("Every timer on this computer: yours, ONI BLUE’s and the system’s. Switching off a system one asks for your password.")
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                        Repeater {
                            model: root.timers
                            TimerRow { required property var modelData; tm: modelData; Layout.fillWidth: true }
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
                        text: root.noteBad ? "error" : "info"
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

    // ---- testing --------------------------------------------------------------------------------
    Timer {
        running: (Quickshell.env("ONI_TASKS_SHOT") || "") !== ""
        interval: Number(Quickshell.env("ONI_TASKS_SHOT_DELAY") || 2500)
        onTriggered: bg.grabToImage(r => { r.saveToFile(Quickshell.env("ONI_TASKS_SHOT")); Qt.quit() })
    }

    // ================= parts =================
    component DragStrip: MouseArea {
        height: 52
        property point p0
        onPressed: (m) => p0 = Qt.point(m.x, m.y)
        onPositionChanged: (m) => { if (pressed && Math.abs(m.x - p0.x) + Math.abs(m.y - p0.y) > 6) win.startSystemMove() }
        onDoubleClicked: win.maximized = !win.maximized
    }

    component Glyph: Rectangle {
        property string icon: ""
        property color ink: root.dim
        implicitWidth: 40; implicitHeight: 40; radius: 20
        color: root.cardHi
        Text { anchors.centerIn: parent; visible: root.hasIcons; text: parent.icon; font.family: root.icons; font.pixelSize: 22; color: parent.ink }
    }

    // A small tag: who runs it, or what state it's in
    component Tag: Rectangle {
        property string text: ""
        property bool warn: false
        implicitWidth: tl.implicitWidth + 18; implicitHeight: 24
        radius: 12
        color: warn ? root.alpha(root.errContainer, 0.6) : root.cardHi
        Text { id: tl; anchors.centerIn: parent; text: parent.text; font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.warn ? root.inkOnErrContainer : root.dim }
    }

    // A unit's log, under its row
    component LogBox: Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.min(lt.implicitHeight + 20, 260)
        radius: 12
        color: root.alpha(root.ink, 0.05)
        clip: true
        Flickable {
            anchors { fill: parent; margins: 10 }
            contentHeight: lt.implicitHeight
            contentWidth: width
            boundsBehavior: Flickable.StopAtBounds
            Component.onCompleted: contentY = Math.max(0, contentHeight - height)
            TextEdit {
                id: lt
                width: parent.width
                readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere
                text: root.logText
                font.family: root.mono; font.pixelSize: 12; color: root.dim
                selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
            }
        }
    }

    // One of our tasks: name, command, when, state, and what you can do with it
    component TaskRow: Rectangle {
        id: tr
        property var task: ({})
        property bool confirm: false
        readonly property bool working: root.busy === task.unit
        implicitHeight: trl.implicitHeight + 28
        radius: 18
        color: root.card
        ColumnLayout {
            id: trl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                Glyph {
                    Layout.alignment: Qt.AlignTop
                    icon: tr.task.when.kind === "login" ? "login" : tr.task.when.kind === "boot" ? "power_settings_new" : "schedule"
                    ink: tr.task.enabled ? root.primary : root.dim
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                        text: tr.task.name || ""
                        font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.ink
                    }
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                        text: (tr.task.command || "").split("\n")[0]
                        font.family: root.mono; font.pixelSize: 12; color: root.dim
                    }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                        text: [root.whenText(tr.task.when), tr.task.enabled ? root.times(tr.task) : root.t("Off")].filter(s => s).join(" · ")
                        font.family: root.font; font.pixelSize: 12; color: root.dim
                    }
                    Row {
                        Layout.topMargin: 4
                        spacing: 6
                        Tag { text: tr.task.scope === "system" ? root.t("As administrator") : root.t("As you") }
                        Tag { visible: tr.task.failed; warn: true; text: root.t("Last run failed") }
                    }
                }
                Switch {
                    Layout.alignment: Qt.AlignTop
                    on: tr.task.enabled
                    enabled: !tr.working
                    label: tr.task.name
                    onToggled: root.act(tr.task.enabled ? "off" : "on", tr.task.scope, tr.task.unit)
                }
            }
            Flow {
                Layout.fillWidth: true
                Layout.leftMargin: 54
                spacing: 8
                Btn { small: true; text: root.t("Run now"); enabled: !tr.working; onClicked: root.act("run", tr.task.scope, tr.task.unit) }
                Btn { small: true; text: root.logUnit === tr.task.unit ? root.t("Hide log") : root.t("Log"); onClicked: root.showLog(tr.task.scope, tr.task.unit) }
                Btn { small: true; text: root.t("Edit"); onClicked: root.edit(tr.task) }
                Btn {
                    small: true
                    text: tr.confirm ? root.t("Delete for good") : root.t("Delete")
                    kind: tr.confirm ? "danger" : "plain"
                    enabled: !tr.working
                    onClicked: tr.confirm ? root.remove(tr.task) : (tr.confirm = true, confirmTimer.restart())
                    Timer { id: confirmTimer; interval: 4000; onTriggered: tr.confirm = false }
                }
            }
            LogBox { visible: root.logUnit === tr.task.unit; Layout.leftMargin: 54 }
        }
    }

    // Any timer on the PC
    component TimerRow: Rectangle {
        id: rr
        property var tm: ({})
        readonly property bool working: root.busy === tm.unit
        implicitHeight: rrl.implicitHeight + 24
        radius: 18
        color: root.card
        ColumnLayout {
            id: rrl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                        text: rr.tm.description || rr.tm.unit
                        font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: root.ink
                    }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                        text: [(rr.tm.schedule || []).map(r => root.rule(r)).join(", "), rr.tm.enabled ? root.times(rr.tm) : root.t("Off")].filter(s => s).join(" · ")
                        font.family: root.font; font.pixelSize: 12; color: root.dim
                    }
                    Row {
                        Layout.topMargin: 4
                        spacing: 6
                        Tag { text: root.byText(rr.tm.by) }
                        Tag { text: rr.tm.scope === "system" ? root.t("System-wide") : root.t("For you") }
                        Tag { visible: rr.tm.failed; warn: true; text: root.t("Last run failed") }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: rr.tm.unit; font.family: root.mono; font.pixelSize: 11; color: root.alpha(root.dim, 0.8) }
                    }
                }
                Btn { Layout.alignment: Qt.AlignTop; small: true; text: root.t("Run now"); enabled: !rr.working; onClicked: root.act("run", rr.tm.scope, rr.tm.unit) }
                Btn { Layout.alignment: Qt.AlignTop; small: true; text: root.logUnit === rr.tm.unit ? root.t("Hide log") : root.t("Log"); onClicked: root.showLog(rr.tm.scope, rr.tm.unit) }
                Switch {
                    Layout.alignment: Qt.AlignTop
                    visible: !rr.tm.static
                    on: rr.tm.enabled
                    enabled: !rr.working
                    label: rr.tm.description || rr.tm.unit
                    onToggled: root.act(rr.tm.enabled ? "off" : "on", rr.tm.scope, rr.tm.unit)
                }
            }
            LogBox { visible: root.logUnit === rr.tm.unit }
        }
    }

    // Making or changing one of our tasks
    component Editor: Rectangle {
        id: ed
        readonly property var e: root.editing || ({ when: {} })
        readonly property bool isNew: !e.id
        implicitHeight: edl.implicitHeight + 40
        radius: 20
        color: root.card
        // Fresh fields each time the editor opens
        onEChanged: if (root.editing) {
            nameF.text = e.name; cmdF.text = e.command; everyF.text = String(e.when.every)
            timeF.text = e.when.time; calF.text = e.when.calendar; kind = e.when.kind; unit = e.when.unit
            day = e.when.day; scope = e.scope; root.saveError = ""
        }
        property string kind: "login"
        property string unit: "min"
        property string day: "Mon"
        property string scope: "user"
        readonly property var kinds: scope === "system" ? ["boot", "every", "daily", "weekly", "calendar"] : ["login", "boot", "every", "daily", "weekly", "calendar"]
        function pad(tm) { const m = tm.trim().match(/^(\d{1,2}):(\d{2})$/); return m ? (m[1].length === 1 ? "0" + tm.trim() : tm.trim()) : tm.trim() }
        function submit() {
            root.save({ id: e.id, name: nameF.text, command: cmdF.text, scope: scope, enabled: e.enabled !== false,
                        when: { kind: kind, every: Number(everyF.text) || 0, unit: unit, time: pad(timeF.text), day: day, calendar: calF.text } })
        }
        ColumnLayout {
            id: edl
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
            spacing: 14
            Text {
                text: ed.isNew ? root.t("New task") : root.t("Change task")
                font.family: root.font; font.pixelSize: 18; font.weight: Font.DemiBold; color: root.ink
            }
            Label { text: root.t("Name") }
            Field { id: nameF; hint: root.t("For example: Share my web app with Tailscale") }
            Label { text: root.t("Command") }
            Field { id: cmdF; multi: true; hint: "tailscale serve --bg 3000" }
            Label { text: root.t("When") }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: ed.kinds
                    Pick {
                        required property var modelData
                        on: ed.kind === modelData
                        text: ({ login: root.t("When I log in"), boot: root.t("When the computer starts"), every: root.t("Every…"),
                                 daily: root.t("Every day"), weekly: root.t("Every week"), calendar: root.t("Custom") })[modelData]
                        onPicked: ed.kind = modelData
                    }
                }
            }
            RowLayout {
                visible: ed.kind === "every"
                spacing: 10
                Field { id: everyF; digits: true; Layout.fillWidth: false; implicitWidth: 90 }
                Pick { on: ed.unit === "min"; text: root.t("minutes"); onPicked: ed.unit = "min" }
                Pick { on: ed.unit === "h"; text: root.t("hours"); onPicked: ed.unit = "h" }
            }
            Flow {
                visible: ed.kind === "weekly"
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
                    Pick {
                        required property var modelData
                        on: ed.day === modelData
                        text: root.loc.dayName(root.dayKeys.indexOf(modelData), Locale.ShortFormat)
                        onPicked: ed.day = modelData
                    }
                }
            }
            RowLayout {
                visible: ed.kind === "daily" || ed.kind === "weekly"
                spacing: 10
                Text { text: root.t("At"); font.family: root.font; font.pixelSize: 14; color: root.dim }
                Field { id: timeF; hint: "09:00"; Layout.fillWidth: false; implicitWidth: 110 }
            }
            ColumnLayout {
                visible: ed.kind === "calendar"
                Layout.fillWidth: true
                spacing: 6
                Field { id: calF; hint: "Mon..Fri 09:00" }
                Help { text: root.t("A systemd calendar line, such as Mon..Fri 09:00, *-*-01 06:00 (each month) or hourly.") }
            }
            Help {
                visible: ed.kind === "boot" && ed.scope === "user"
                text: root.t("Starts when the computer starts, before you log in. Your other background tasks start then too.")
            }
            Help {
                visible: ed.kind === "login"
                text: root.t("Starts with your desktop, so it can open windows and send notifications.")
            }
            Label { text: root.t("Run as") }
            Row {
                spacing: 6
                Pick { on: ed.scope === "user"; enabled: ed.isNew; text: root.t("Me"); onPicked: ed.scope = "user" }
                Pick {
                    on: ed.scope === "system"; enabled: ed.isNew; text: root.t("Administrator")
                    onPicked: { ed.scope = "system"; if (ed.kind === "login") ed.kind = "boot" }
                }
            }
            Help {
                text: ed.scope === "system" ? root.t("Runs as root, with full power over the system. Saving asks for your password.")
                                            : root.t("Runs as you, with your files and apps. No password needed.")
            }
            Text {
                visible: root.saveError !== ""
                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                text: root.saveError
                font.family: root.font; font.pixelSize: 13; color: root.err
            }
            RowLayout {
                Layout.topMargin: 4
                spacing: 10
                Item { Layout.fillWidth: true }
                Btn { text: root.t("Cancel"); onClicked: root.editing = null }
                Btn {
                    kind: "primary"
                    text: root.busy === "save" ? root.t("Saving…") : root.t("Save")
                    enabled: root.busy === "" && nameF.text.trim() !== "" && cmdF.text.trim() !== ""
                    onClicked: ed.submit()
                }
            }
        }
    }

    component Label: Text {
        Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
        font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: root.ink
    }
    component Help: Text {
        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
        font.family: root.font; font.pixelSize: 12; color: root.dim
    }

    // A text box; multi for a command over several lines
    component Field: Rectangle {
        id: fd
        property alias text: te.text
        property string hint: ""
        property bool multi: false
        property bool digits: false
        Layout.fillWidth: true
        implicitHeight: multi ? Math.max(96, te.contentHeight + 28) : 44
        radius: 12
        color: root.cardHi
        border.width: te.activeFocus ? 2 : 0
        border.color: root.primary
        TextEdit {
            id: te
            anchors { fill: parent; margins: 14 }
            verticalAlignment: fd.multi ? TextEdit.AlignTop : TextEdit.AlignVCenter
            wrapMode: fd.multi ? TextEdit.WrapAnywhere : TextEdit.NoWrap
            font.family: fd.multi ? root.mono : root.font; font.pixelSize: fd.multi ? 13 : 14; color: root.ink
            selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
            selectByMouse: true
            clip: true
            activeFocusOnTab: true
            inputMethodHints: fd.digits ? Qt.ImhDigitsOnly : Qt.ImhNone
            Keys.onReturnPressed: (ev) => { ev.accepted = !fd.multi }
            Keys.onEnterPressed: (ev) => { ev.accepted = !fd.multi }
            Keys.onTabPressed: (ev) => { nextItemInFocusChain().forceActiveFocus(); ev.accepted = true }
            Accessible.name: fd.hint
            Text {
                visible: te.text === "" && !te.activeFocus
                text: fd.hint
                font: te.font; color: root.alpha(root.dim, 0.7)
            }
        }
    }

    // One choice of several
    component Pick: Rectangle {
        id: pk
        property string text: ""
        property bool on: false
        signal picked()
        implicitWidth: pkl.implicitWidth + 26; implicitHeight: 34
        radius: 17
        opacity: enabled ? 1 : 0.5
        color: on ? root.primaryContainer : pm.containsMouse ? root.alpha(root.ink, 0.06) : "transparent"
        border.width: activeFocus ? 2 : on ? 0 : 1; border.color: activeFocus ? root.primary : root.outline
        activeFocusOnTab: true
        Accessible.role: Accessible.RadioButton
        Accessible.name: text
        Accessible.checked: on
        Keys.onSpacePressed: if (enabled) picked()
        Keys.onReturnPressed: if (enabled) picked()
        Text { id: pkl; anchors.centerIn: parent; text: pk.text; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: pk.on ? root.inkOnPrimaryContainer : root.ink }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; enabled: pk.enabled; cursorShape: Qt.PointingHandCursor; onClicked: pk.picked() }
    }

    component Switch: Rectangle {
        id: sw
        property bool on: false
        property string label: ""
        signal toggled()
        implicitWidth: 52; implicitHeight: 30
        radius: 15
        opacity: enabled ? 1 : 0.5
        color: on ? root.primary : root.cardHi
        border.width: activeFocus ? 2 : on ? 0 : 1; border.color: activeFocus ? root.ink : root.outline
        activeFocusOnTab: true
        Accessible.role: Accessible.CheckBox
        Accessible.name: label
        Accessible.checked: on
        Keys.onSpacePressed: if (enabled) toggled()
        Rectangle {
            width: 22; height: 22; radius: 11
            anchors.verticalCenter: parent.verticalCenter
            x: sw.on !== i18n.rtl ? parent.width - width - 4 : 4
            color: sw.on ? root.inkOnPrimary : root.dim
            Behavior on x { NumberAnimation { duration: 120 } }
        }
        MouseArea { anchors.fill: parent; enabled: sw.enabled; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled() }
    }

    component Empty: ColumnLayout {
        id: em
        property string icon: ""
        property string title: ""
        property string text: ""
        Layout.fillWidth: true
        Layout.topMargin: 28
        spacing: 8
        Text { Layout.alignment: Qt.AlignHCenter; visible: root.hasIcons; text: em.icon; font.family: root.icons; font.pixelSize: 40; color: root.primary }
        Text {
            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
            text: em.title
            font.family: root.font; font.pixelSize: 17; font.weight: Font.DemiBold; color: root.ink
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(implicitWidth, 460)
            wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
            text: em.text
            font.family: root.font; font.pixelSize: 14; color: root.dim
        }
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        property string kind: "plain"   // plain, primary or danger
        property bool small: false
        signal clicked()
        implicitHeight: small ? 34 : 40
        implicitWidth: lbl.implicitWidth + (small ? 24 : 30)
        radius: implicitHeight / 2
        opacity: enabled ? 1 : 0.45
        color: {
            const base = kind === "primary" ? root.primary : kind === "danger" ? root.errContainer : root.cardHi
            return !enabled ? base : bm.pressed ? Qt.darker(base, 1.15) : bm.containsMouse ? Qt.lighter(base, 1.08) : base
        }
        border.width: activeFocus ? 2 : 0; border.color: root.ink
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: text
        Keys.onSpacePressed: if (enabled) b.clicked()
        Keys.onReturnPressed: if (enabled) b.clicked()
        Keys.onEnterPressed: if (enabled) b.clicked()
        Text {
            id: lbl
            anchors.centerIn: parent
            text: b.text
            font.family: root.font; font.pixelSize: b.small ? 13 : 14; font.weight: Font.DemiBold
            color: b.kind === "primary" ? root.inkOnPrimary : b.kind === "danger" ? root.inkOnErrContainer : root.ink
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
