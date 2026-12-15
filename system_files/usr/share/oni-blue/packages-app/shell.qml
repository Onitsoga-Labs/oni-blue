//@ pragma AppId com.onitsoga.OniBlue.Packages
// Oni Blue: System Packages. What apps and the person added to the system with dnf
// (dnf-door), whether each one stays after a restart, what changed when and who did it,
// and the better way to install each kind of thing. Everything comes from
// `oni-packages status` (JSON); Remove runs dnf-door through pkexec (DMS's password
// prompt), Try again starts oni-packages-retry.service (no password, polkit rule).
// Opened by /usr/libexec/oni-blue/packages-app (one window) and by oni-packages'
// notifications; runs nothing once closed. docs/MAINTAINING.md → dnf on ONI BLUE.
//
// Testing: ONI_PKG_CMD swaps `oni-packages` (it gets "status"), ONI_PKG_REMOVE_CMD swaps
// the remove command (it gets the package name), ONI_PKG_VIEW=added|activity|how picks the
// tab, ONI_PKG_SHOT=<png> saves a picture and quits (ONI_PKG_SHOT_DELAY, ms).
// scripts/test-packages-app/run.sh shows each state.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    OniI18n { id: i18n }
    function t(s) { return i18n.tr(s) }

    // ---- what's there (oni-packages status) ------------------------------------------------
    readonly property string helper: Quickshell.env("ONI_PKG_CMD") || "/usr/libexec/oni-blue/oni-packages"
    property var data: ({ added: [], history: [], blocked: null })
    property bool loaded: false
    property bool bad: false
    property string raw: ""     // the last answer: the same again rebuilds nothing (focus and hover stay)
    Process {
        id: statusProc
        command: [root.helper, "status"]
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
    Component.onCompleted: statusProc.running = true
    // Keeping runs in the background: look again now and then while the window is open
    Timer { interval: 5000; repeat: true; running: true; onTriggered: if (!statusProc.running) statusProc.running = true }

    readonly property var added: data.added || []
    readonly property var failed: added.filter(a => a.state === "failed")
    readonly property var blocked: data.blocked && (data.blocked.pkgs || []).length ? data.blocked.pkgs : []
    property string view: Quickshell.env("ONI_PKG_VIEW") || "added"

    // ---- doing: one removal at a time --------------------------------------------------------
    property string removing: ""
    function remove(name) {
        if (removing !== "") return
        removing = name
        const custom = Quickshell.env("ONI_PKG_REMOVE_CMD")
        removeProc.command = custom ? [custom, name]
            : ["pkexec", "/usr/libexec/oni-blue/dnf-door", "--oni-caller=You", "--oni-kind=you", "remove", "-y", name]
        removeProc.running = true
    }
    Process {
        id: removeProc
        stdinEnabled: false
        onExited: (code, status) => {
            const n = root.removing
            root.removing = ""
            if (code === 0) root.say(root.t("%1 is removed now, and gone for good after the next restart.").arg(n), false)
            else if (code !== 126 && code !== 127) root.say(root.t("%1 couldn’t be removed.").arg(n), true)   // 126, 127: the password window was closed
            statusProc.running = true
        }
    }
    function tryAgain() {
        Quickshell.execDetached(["systemctl", "start", "--no-block", "oni-packages-retry.service"])
        say(t("Trying again in the background. This window shows how it went."), false)
    }
    function run(cmd, what) {
        Quickshell.execDetached(cmd)
        say(t("Opening %1…").arg(what), false)
    }

    // ---- words ---------------------------------------------------------------------------------
    function names(list, count) {
        const n = count || list.length
        return n <= 3 ? list.join(", ") : t("%1 packages").arg(n)
    }
    function when(sec) {
        if (!sec) return ""
        const d = new Date(sec * 1000), now = new Date(), loc = Qt.locale(i18n.locale === "en" ? "en_US" : i18n.locale)
        const time = d.toLocaleTimeString(loc, Locale.ShortFormat)
        const day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime()
        const ago = Math.round((day(now) - day(d)) / 86400000)
        if (ago === 0) return t("Today at %1").arg(time)
        if (ago === 1) return t("Yesterday at %1").arg(time)
        return d.toLocaleDateString(loc, Locale.ShortFormat)
    }
    function who(a) {
        if (a.kind === "you") return t("Added by you")
        if (a.by) return t("Added by %1").arg(a.by)
        return t("Added with rpm-ostree")
    }
    function story(e) {
        const list = names(e.pkgs || [], e.count)
        const you = e.kind === "you"
        switch (e.action) {
        case "add": return you ? t("You added %1").arg(list) : t("%1 added %2").arg(e.who).arg(list)
        case "remove": return you ? t("You removed %1").arg(list) : t("%1 removed %2").arg(e.who).arg(list)
        case "keep-failed": return t("ONI BLUE couldn’t keep %1 after a restart").arg(list)
        case "restore": return t("ONI BLUE brought back %1 after a restart").arg(list)
        case "restore-failed": return t("ONI BLUE couldn’t bring back %1 after a restart").arg(list)
        }
        return ""
    }

    // ---- a note at the bottom ------------------------------------------------------------------
    property string note: ""
    property bool noteBad: false
    function say(text, isBad) { note = text; noteBad = !!isBad; noteTimer.restart() }
    Timer { id: noteTimer; interval: 7000; onTriggered: root.note = "" }

    // ---- colors and fonts (DMS, with Oni Blue night as the fallback), like AI Tools --------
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
        title: "System Packages"      // never translated: packages-app finds the open window by it
        implicitWidth: 880
        implicitHeight: Math.min(780, Math.max(560, (screen ? screen.height : 1000) - 120))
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
            Keys.onEscapePressed: Qt.quit()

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
                contentHeight: body.implicitHeight + 110     // room for the note at the bottom
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: body
                    x: (page.width - width) / 2
                    width: Math.min(page.width - 64, 720)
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
                            Text { anchors.centerIn: parent; visible: root.hasIcons; text: "package_2"; font.family: root.icons; font.pixelSize: 28; color: root.inkOnPrimaryContainer }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
                                text: root.t("System Packages")
                                font.family: root.font; font.pixelSize: 24; font.weight: Font.DemiBold; color: root.ink
                            }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                text: root.t("What apps and you added to the system with dnf. Each one works right away and stays after a restart.")
                                font.family: root.font; font.pixelSize: 14; color: root.dim
                            }
                        }
                    }

                    // Problems first: updates on hold, then what couldn't be kept
                    Banner {
                        visible: root.blocked.length > 0
                        icon: "pause_circle"
                        title: root.t("Updates are on hold")
                        text: root.t("%1 doesn’t fit the next ONI BLUE update. Remove it, or wait for a fix: updates go on by themselves once it fits.").arg(root.names(root.blocked))
                    }
                    Banner {
                        visible: root.failed.length > 0
                        icon: "error"
                        title: root.failed.length === 1 ? root.t("%1 won’t stay after a restart").arg(root.failed[0].name)
                                                        : root.t("%1 packages won’t stay after a restart").arg(root.failed.length)
                        text: root.t("It works now, but ONI BLUE couldn’t keep it. Usually it needs a newer part of the system, and trying again after the next update works.")
                        button: root.t("Try again")
                        onAct: root.tryAgain()
                    }

                    Seg {
                        Layout.topMargin: 2
                        model: [root.added.length ? root.t("Added (%1)").arg(root.added.length) : root.t("Added"),
                                root.t("Activity"), root.t("How to install")]
                        current: ["added", "activity", "how"].indexOf(root.view)
                        onPicked: i => root.view = ["added", "activity", "how"][i]
                    }

                    Text {
                        visible: root.loaded && root.bad
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                        text: root.t("Couldn’t read the list. Close this window and open it again.")
                        font.family: root.font; font.pixelSize: 15; color: root.dim
                    }

                    // ── Added ──
                    ColumnLayout {
                        visible: root.view === "added" && !root.bad
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: root.added
                            PkgRow { required property var modelData; pkg: modelData; Layout.fillWidth: true }
                        }
                        Empty {
                            visible: root.loaded && !root.added.length
                            icon: "check_circle"
                            title: root.t("Nothing added")
                            text: root.t("ONI BLUE is just as it was installed. When an app or you add something with dnf, it shows up here.")
                        }
                    }

                    // ── Activity ──
                    ColumnLayout {
                        visible: root.view === "activity" && !root.bad
                        Layout.fillWidth: true
                        spacing: 12
                        Text {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                            text: root.t("When an app changes the system, ONI BLUE tells you once per app, so nothing changes without you knowing. What you type yourself shows in the terminal instead.")
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                        Rectangle {
                            visible: (root.data.history || []).length > 0
                            Layout.fillWidth: true
                            implicitHeight: events.implicitHeight + 12
                            radius: 20
                            color: root.card
                            ColumnLayout {
                                id: events
                                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 6 }
                                spacing: 0
                                Repeater {
                                    model: root.data.history || []
                                    EventRow { required property var modelData; required property int index; ev: modelData; first: index === 0; Layout.fillWidth: true }
                                }
                            }
                        }
                        Empty {
                            visible: root.loaded && !(root.data.history || []).length
                            icon: "history"
                            title: root.t("No changes yet")
                            text: root.t("Each change made with dnf shows here: who made it, what changed and when.")
                        }
                    }

                    // ── How to install ──
                    ColumnLayout {
                        visible: root.view === "how"
                        Layout.fillWidth: true
                        spacing: 12
                        Text {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                            text: root.t("dnf works for everything. The first three ways keep the system just as it is.")
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: ways.implicitHeight + 12
                            radius: 20
                            color: root.card
                            ColumnLayout {
                                id: ways
                                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 6 }
                                spacing: 0
                                Way {
                                    first: true
                                    icon: "storefront"
                                    title: root.t("Apps: Bazaar")
                                    text: root.t("Desktop apps from Flathub. They update by themselves and never change the system.")
                                    button: root.t("Open Bazaar")
                                    onAct: root.run(["gtk-launch", "io.github.kolunmi.Bazaar"], "Bazaar")
                                }
                                Way {
                                    icon: "terminal"
                                    title: root.t("Command-line tools: Homebrew")
                                    text: root.t("In a terminal: brew install, then the tool’s name. No password, and brew upgrade updates them.")
                                }
                                Way {
                                    icon: "deployed_code"
                                    title: root.t("A place to build and test: Toolbox")
                                    text: root.t("A Fedora, Ubuntu or Arch box with your home folder in it. Install anything there; the system stays as it is.")
                                    button: root.t("Open Toolbox")
                                    onAct: root.run(["/usr/libexec/oni-blue/toolbox-open", "--choose"], "Toolbox")
                                }
                                Way {
                                    icon: "memory"
                                    title: root.t("Parts of the system: dnf")
                                    text: root.t("Drivers, libraries and what an app needs from the system. Apps such as Hermes Agent install this way, and what they add shows here. In a terminal, dnf suggests a better way when there is one.")
                                }
                            }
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
        running: (Quickshell.env("ONI_PKG_SHOT") || "") !== ""
        interval: Number(Quickshell.env("ONI_PKG_SHOT_DELAY") || 2500)
        onTriggered: bg.grabToImage(r => { r.saveToFile(Quickshell.env("ONI_PKG_SHOT")); Qt.quit() })
    }

    // ================= parts =================
    component DragStrip: MouseArea {
        height: 52
        property point p0
        onPressed: (m) => p0 = Qt.point(m.x, m.y)
        onPositionChanged: (m) => { if (pressed && Math.abs(m.x - p0.x) + Math.abs(m.y - p0.y) > 6) win.startSystemMove() }
        onDoubleClicked: win.maximized = !win.maximized
    }

    // A round icon in its own color
    component Glyph: Rectangle {
        property string icon: ""
        property color ink: root.dim
        implicitWidth: 40; implicitHeight: 40; radius: 20
        color: root.cardHi
        Text { anchors.centerIn: parent; visible: root.hasIcons; text: parent.icon; font.family: root.icons; font.pixelSize: 22; color: parent.ink }
    }

    // A problem, at the top: what happened and what to do
    component Banner: Rectangle {
        id: bn
        property string icon: ""
        property string title: ""
        property string text: ""
        property string button: ""
        signal act()
        Layout.fillWidth: true
        implicitHeight: bl.implicitHeight + 36
        radius: 20
        color: root.alpha(root.errContainer, 0.45)
        RowLayout {
            id: bl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 20; rightMargin: 16 }
            spacing: 14
            Text { Layout.alignment: Qt.AlignTop; visible: root.hasIcons; text: bn.icon; font.family: root.icons; font.pixelSize: 24; color: root.err }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                    text: bn.title
                    font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.inkOnErrContainer
                }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                    text: bn.text
                    font.family: root.font; font.pixelSize: 13; color: root.inkOnErrContainer
                }
            }
            Btn { visible: bn.button !== ""; small: true; text: bn.button; onClicked: bn.act() }
        }
    }

    // One added package: what it is, who added it and when, how it stands, Remove
    component PkgRow: Rectangle {
        id: pr
        property var pkg: ({})
        readonly property bool going: root.removing === pkg.name
        implicitHeight: prl.implicitHeight + 28
        radius: 18
        color: root.card
        RowLayout {
            id: prl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
            spacing: 14
            Glyph {
                icon: pr.pkg.kind === "you" ? "person" : pr.pkg.kind === "app" ? "smart_toy" : "package_2"
                ink: pr.pkg.kind === "app" ? root.primary : root.dim
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                    text: pr.pkg.name || ""
                    font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.ink
                }
                Text {
                    visible: (pr.pkg.summary || "") !== ""
                    Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                    text: pr.pkg.summary || ""
                    font.family: root.font; font.pixelSize: 13; color: root.dim
                }
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                    text: [root.who(pr.pkg), root.when(pr.pkg.t)].filter(s => s).join(" · ")
                    font.family: root.font; font.pixelSize: 12; color: root.dim
                }
                Chip {
                    Layout.topMargin: 6
                    visible: pr.going || (pr.pkg.state || "kept") !== "kept"
                    state2: pr.going ? "working" : pr.pkg.state
                }
            }
            Btn {
                visible: !pr.going && pr.pkg.state !== "removing"
                enabled: root.removing === ""
                small: true
                text: root.t("Remove")
                onClicked: root.remove(pr.pkg.name)
            }
        }
    }

    // How a package stands, when that's not simply "here and kept"
    component Chip: Rectangle {
        id: ch
        property string state2: "kept"
        readonly property bool warn: state2 === "failed" || state2 === "blocked"
        readonly property bool busy: state2 === "keeping" || state2 === "working"
        implicitWidth: chl.implicitWidth + 22; implicitHeight: 30
        radius: 15
        color: warn ? root.alpha(root.errContainer, 0.6) : busy ? root.primaryContainer : root.cardHi
        Row {
            id: chl
            anchors.centerIn: parent
            spacing: 6
            Text {
                id: chIcon
                visible: root.hasIcons
                anchors.verticalCenter: parent.verticalCenter
                text: ch.busy ? "progress_activity" : ch.state2 === "removing" ? "schedule" : ch.state2 === "blocked" ? "pause_circle" : "error"
                font.family: root.icons; font.pixelSize: 16
                color: ch.warn ? root.inkOnErrContainer : ch.busy ? root.inkOnPrimaryContainer : root.dim
                RotationAnimation on rotation {
                    running: ch.busy && ch.visible
                    from: 0; to: 360; duration: 1100; loops: Animation.Infinite
                    onRunningChanged: if (!running) chIcon.rotation = 0
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ({ keeping: root.t("Saving so it stays…"), working: root.t("Removing…"),
                         removing: root.t("Goes at the next restart"), failed: root.t("Won’t stay after a restart"),
                         blocked: root.t("Holding back updates") })[ch.state2] || ""
                font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold
                color: chIcon.color
            }
        }
    }

    // One entry in the activity: who did what, when; a click shows every package
    component EventRow: Item {
        id: er
        property var ev: ({})
        property bool first: false
        property bool open: false
        readonly property bool many: (ev.count || 0) > 3
        implicitHeight: erl.implicitHeight + 24
        activeFocusOnTab: many
        Accessible.role: many ? Accessible.Button : Accessible.StaticText
        Accessible.name: root.story(ev)
        Keys.onSpacePressed: if (many) open = !open
        Keys.onReturnPressed: if (many) open = !open
        Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 14; color: "transparent"; border.width: er.activeFocus ? 2 : 0; border.color: root.primary }
        Rectangle { visible: !er.first; anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 70; rightMargin: 16 } height: 1; color: root.outline }
        RowLayout {
            id: erl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
            spacing: 14
            Glyph {
                Layout.alignment: Qt.AlignTop
                icon: ({ add: "add_circle", remove: "do_not_disturb_on", restore: "restart_alt" })[er.ev.action] || "error"
                ink: er.ev.action === "add" || er.ev.action === "restore" ? root.primary : er.ev.action === "remove" ? root.dim : root.err
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                    text: root.story(er.ev)
                    font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: root.ink
                }
                Text {
                    Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
                    text: root.when(er.ev.t)
                    font.family: root.font; font.pixelSize: 12; color: root.dim
                }
                Text {
                    visible: er.open
                    Layout.fillWidth: true; Layout.topMargin: 4; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                    text: (er.ev.pkgs || []).join(", ") + ((er.ev.count || 0) > (er.ev.pkgs || []).length ? " …" : "")
                    font.family: root.font; font.pixelSize: 13; color: root.dim
                }
            }
            Text {
                visible: er.many && root.hasIcons
                Layout.alignment: Qt.AlignTop
                text: er.open ? "expand_less" : "expand_more"
                font.family: root.icons; font.pixelSize: 22; color: root.dim
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: er.many
            cursorShape: er.many ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: er.open = !er.open
        }
    }

    // One way to install, with its button when it has one
    component Way: Item {
        id: wy
        property string icon: ""
        property string title: ""
        property string text: ""
        property string button: ""
        property bool first: false
        signal act()
        Layout.fillWidth: true
        implicitHeight: wl.implicitHeight + 28
        Rectangle { visible: !wy.first; anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 70; rightMargin: 16 } height: 1; color: root.outline }
        RowLayout {
            id: wl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
            spacing: 14
            Glyph { Layout.alignment: Qt.AlignTop; icon: wy.icon; ink: root.primary }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                    text: wy.title
                    font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.ink
                }
                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                    text: wy.text
                    font.family: root.font; font.pixelSize: 13; color: root.dim
                }
            }
            Btn { visible: wy.button !== ""; small: true; text: wy.button; onClicked: wy.act() }
        }
    }

    // Nothing to show: say why, and what will show here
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
        property string kind: "plain"   // plain or primary
        property bool small: false
        signal clicked()
        implicitHeight: small ? 36 : 40
        implicitWidth: lbl.implicitWidth + (small ? 26 : 30)
        radius: implicitHeight / 2
        opacity: enabled ? 1 : 0.45
        color: {
            const base = kind === "primary" ? root.primary : root.cardHi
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
            color: b.kind === "primary" ? root.inkOnPrimary : root.ink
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
