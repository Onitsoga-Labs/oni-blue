// Oni Blue: Security. One window with a page per job, like Wallpapers: your password (and
// the disk's, for the main account), the PIN, fingerprints and security keys, logging in
// automatically, the accounts on this computer (admins) and the firewall.
// Opened by /usr/libexec/oni-blue/security-app [page] (one window). Runs nothing once closed.
//
// Who may do what (oni-pin checks it, not this window):
//   - The main account (/etc/oni-blue/main-account, the installer's): one password for the
//     account and the disk. Only it changes the disk's, the recovery key and the chip, and
//     only it may log in automatically (DMS's own Greeter setting, applied by DMS).
//   - Everyone: their own password (never the disk's), PIN, fingerprints and keys.
//   - Admins: reset another account's password (not the main one's), through oni-pin.
// Password changes run /usr/libexec/oni-blue/oni-pin as the person, who types their
// password here (like DMS's own forms); the firewall runs its helper through pkexec.
// DMS's settings change only through DMS (dms ipc). docs/MAINTAINING.md → Security app.
//
// Testing: ONI_PIN_CMD, ONI_AUTH_CMD, ONI_DMS_CMD and ONI_FIREWALL_CMD swap the helpers,
// ONI_GREETD_CONFIG the login screen's file, ONI_SECURITY_PAGE picks the page, ONI_SECURITY_SHOT=<png> saves a picture and quits
// (ONI_SECURITY_SHOT_DELAY, ms). scripts/test-security/run.sh shows every page.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    OniI18n { id: i18n }
    function t(s) { return i18n.tr(s) }
    // Port specs, addresses and names stay left to right inside right-to-left text
    function ltr(s) { return "⁦" + s + "⁩" }

    // ---- pages ---------------------------------------------------------------------------
    readonly property var pages: [
        { key: "password", icon: "key", name: t("Password") },
        { key: "pin", icon: "pin", name: t("PIN") },
        { key: "finger", icon: "fingerprint", name: t("Fingerprint and keys") },
        { key: "autologin", icon: "login", name: t("Auto-login") },
        { key: "accounts", icon: "group", name: t("Accounts"), admin: true },
        { key: "firewall", icon: "shield", name: t("Firewall") }
    ]
    property string view: pages.some(p => p.key === Quickshell.env("ONI_SECURITY_PAGE")) ? Quickshell.env("ONI_SECURITY_PAGE") : "password"
    onViewChanged: { note = ""; if (view === "firewall") refresh() }

    // ---- who I am, and the disk (oni-pin disk --json) --------------------------------------
    readonly property string me: Quickshell.env("USER") || ""
    readonly property string pinTool: Quickshell.env("ONI_PIN_CMD") || "/usr/libexec/oni-blue/oni-pin"
    readonly property string authTool: Quickshell.env("ONI_AUTH_CMD") || "/usr/libexec/oni-blue/oni-auth"
    readonly property string dmsCmd: Quickshell.env("ONI_DMS_CMD") || "dms"
    property var disk: ({})         // {encrypted, chip, chipHere, recovery, plain, admin, main, mainName, lockout}
    property var pinSt: ({})        // oni-pin status --json
    property var au: ({})           // oni-auth status
    property var people: []         // [{name, full, admin}]
    property string autoSet: ""     // DMS's greeterAutoLogin: "true", "false", or "" (unknown)
    property string greetdText: ""
    property int hours: 72
    readonly property var choices: [8, 24, 72, 168]
    // The rule the installer uses for the disk's password: 6 with the chip, 10 without
    readonly property int least: disk.encrypted && disk.main ? (disk.chip && !disk.plain ? 6 : 10) : 1
    readonly property bool autoApplied: {
        const m = /\[initial_session\]([^\[]*)/.exec(greetdText)
        return !!m && new RegExp('user\\s*=\\s*"' + me + '"').test(m[1])
    }
    // DMS's setting and greetd disagree until DMS applies it (Settings → Greeter)
    readonly property bool autoPending: greetdText !== "" && autoSet !== "" && (autoSet === "true") !== autoApplied
    // What the next start does: greetd's file, or DMS's setting when that file can't be read
    readonly property bool autoOn: greetdText !== "" ? autoApplied : autoSet === "true"

    function parse(text) {
        try { return JSON.parse(String(text).trim().split("\n").pop()) } catch (e) { return { ok: false, why: "error" } }
    }
    Process { id: diskProc; command: [root.pinTool, "disk", "--json"]; stdout: StdioCollector { onStreamFinished: root.disk = root.parse(text) } }
    Process {
        id: pinProc
        command: [root.pinTool, "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.pinSt = root.parse(text)
                if (root.pinSt.on && root.choices.includes(root.pinSt.hours)) root.hours = root.pinSt.hours
            }
        }
    }
    Process { id: auProc; command: [root.authTool, "status"]; stdout: StdioCollector { onStreamFinished: root.au = root.parse(text) } }
    Process {
        id: peopleProc
        command: ["sh", "-c", "getent passwd; echo ---; getent group wheel"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("---\n")
                const wheel = ((parts[1] || "").trim().split(":")[3] || "").split(",").filter(x => x)
                root.people = parts[0].split("\n").map(l => l.split(":"))
                    .filter(f => f.length >= 7 && +f[2] >= 1000 && +f[2] < 60000 && !/(nologin|false)$/.test(f[6]))
                    .map(f => ({ name: f[0], full: f[4].split(",")[0], admin: wheel.includes(f[0]) }))
            }
        }
    }
    Process {
        id: autoProc
        command: [root.dmsCmd, "ipc", "call", "settings", "get", "greeterAutoLogin"]
        stdout: StdioCollector { onStreamFinished: { const v = text.trim(); root.autoSet = v === "true" || v === "false" ? v : "" } }
    }
    FileView {
        path: Quickshell.env("ONI_GREETD_CONFIG") || "/etc/greetd/config.toml"
        blockLoading: true; printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: root.greetdText = text()
        onLoadFailed: root.greetdText = ""
    }
    function refreshAll() {
        for (const p of [diskProc, pinProc, auProc, peopleProc, autoProc]) if (!p.running) p.running = true
    }
    Component.onCompleted: { refreshAll(); refresh() }

    // ---- changes: one at a time, the secrets on stdin ---------------------------------------
    property bool busy: false
    property string note: ""
    property bool noteBad: false
    property string recoveryKey: ""
    property string auStep: ""      // the latest fingerprint touch, while adding one
    property string resetting: ""   // the account whose password an admin is resetting
    readonly property var why: ({
        "password": t("That password isn't right."),
        "new": t("Type a new password."),
        "disk": t("That password doesn't open the disk."),
        "recovery": t("That recovery key doesn't open the disk."),
        "account": t("Couldn't change the password. Nothing changed."),
        "admin": t("That needs an administrator's account."),
        "main": t("Only the main account, whose password opens the disk, can do that."),
        "target": t("That account's password can't be reset here."),
        "nochip": t("This computer has no TPM 2.0 chip, or it's off in the firmware settings."),
        "lockout": t("The chip's lockout password isn't on this computer, or the chip refused it."),
        "plain": t("A PIN needs an encrypted disk, and this one isn't encrypted."),
        "pin": t("The PIN must be 4 to 12 digits."),
        "hours": t("Pick how long the PIN works."),
        "noreader": t("No fingerprint reader found. Some readers need a driver ONI BLUE doesn't have yet."),
        "full": t("All ten fingers are added."),
        "finger": t("The finger wasn't added. Try again, and lift and touch the reader each time it asks."),
        "nosupport": t("Security keys aren't supported on this system."),
        "key": t("No key answered. Plug it in, press Add, then touch it when it blinks."),
        "error": t("Something went wrong. Nothing changed.")
    })
    function say(text, bad) { note = text; noteBad = !!bad; noteTimer.restart() }
    // cmd: the helper and its words; input: the secrets, one per line; done: what to say
    // (or {changed, other, none} by the disk's answer); onOk: clear the fields
    function job(cmd, input, done, onOk, busyText) {
        if (busy) return
        busy = true
        note = busyText || t("Working on it. This can take a minute…")
        noteBad = false
        recoveryKey = ""
        auStep = ""
        jobProc.done = done
        jobProc.onOk = onOk || null
        jobProc.input = input
        jobProc.stdinEnabled = true
        jobProc.command = cmd
        jobProc.running = true
    }
    Process {
        id: jobProc
        property string input: ""
        property var done: ""
        property var onOk: null
        onStarted: { write(input); input = ""; stdinEnabled = false }
        stderr: SplitParser {
            onRead: line => {
                if (line.indexOf("enroll-stage-passed") >= 0) root.auStep = root.t("Got it. Lift and touch again.")
                else if (/enroll-(retry|swipe-too-short|finger-not-centered)/.test(line)) root.auStep = root.t("Didn't catch that. Touch again, the whole fingertip.")
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const r = root.parse(text)
                root.busy = false
                root.auStep = ""
                if (r.ok) {
                    root.say(typeof jobProc.done === "string" ? jobProc.done : (jobProc.done[r.disk] || ""), false)
                    if (r.key) root.recoveryKey = r.key
                    if (jobProc.onOk) jobProc.onOk(r)
                } else {
                    root.say(r.why === "short" ? root.t("With this disk the password needs at least %1 characters.").arg(r.least)
                                               : (root.why[r.why] || root.why.error), true)
                }
                root.refreshAll()
            }
        }
    }
    Timer { id: noteTimer; interval: 10000; onTriggered: if (!root.busy) root.note = "" }

    // A DMS setting, the way DMS's own switch sets it (dms ipc), then look again
    Process {
        id: ipcProc
        property string done: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.indexOf("SUCCESS") >= 0) { if (ipcProc.done) root.say(ipcProc.done, false) }
                else root.say(root.t("DMS didn't take the change. Try it in DMS Settings."), true)
                root.refreshAll()
            }
        }
    }
    function dmsSet(key, value, done) {
        if (ipcProc.running) return
        ipcProc.done = done || ""
        ipcProc.command = [dmsCmd, "ipc", "call", "settings", "set", key, String(value)]
        ipcProc.running = true
    }
    function dmsOpen(tab) { Quickshell.execDetached([dmsCmd, "ipc", "call", "settings", "openWith", tab]) }

    function needed(field) {
        if (field.text !== "") return true
        field.error = true
        field.focusIt()
        return false
    }
    function changePassword() {
        if (!needed(curPw)) return
        if (newPw.text.length < Math.max(1, least)) {
            newPw.error = true
            say(least > 1 ? t("With this disk the password needs at least %1 characters.").arg(least) : why.new, true)
            return
        }
        if (newPw.text !== newPw2.text) {
            newPw2.error = true
            say(t("The two passwords don't match."), true)
            return
        }
        job([pinTool, "password", "--json"], curPw.text + "\n" + newPw.text + "\n", {
            "changed": t("Done: your password changed, for the disk too."),
            "other": t("Done: your account's password changed. The disk keeps its own password, which was different."),
            "none": t("Done: your password changed.")
        }, () => { curPw.text = ""; newPw.text = ""; newPw2.text = "" })
    }
    function savePin() {
        if (!needed(pinPw)) return
        if (!pinSt.on || pin1.text !== "" || pin2.text !== "") {
            if (!/^[0-9]{4,12}$/.test(pin1.text)) { pin1.error = true; say(why.pin, true); return }
            if (pin1.text !== pin2.text) { pin2.error = true; say(t("The two PINs don't match."), true); return }
            job([pinTool, "set", "--json"], pinPw.text + "\n" + pin1.text + "\n" + hours + "\n",
                pinSt.on ? t("PIN changed. It works now.") : t("PIN is on. It works now."),
                () => { pinPw.text = ""; pin1.text = ""; pin2.text = "" })
        } else {
            job([pinTool, "window", String(hours), "--json"], pinPw.text + "\n", t("Saved."), () => pinPw.text = "")
        }
    }
    function hoursText(h) { return h === 168 ? t("1 week") : t("%1 hours").arg(h) }
    function authJob(op, done, dmsKey) {
        job([authTool, op], "",
            done, () => { if (dmsKey) dmsSet(dmsKey, true) },   // DMS's own lock-screen setting follows, as asked
            op === "finger-add" ? t("Touch the reader, lift, and touch again until it's done.")
            : op === "key-add" ? t("Touch your security key when it blinks.") : "")
    }

    // ---- the firewall (its own helper, through pkexec) ---------------------------------------
    readonly property string helper: Quickshell.env("ONI_FIREWALL_CMD") || "/usr/libexec/oni-blue/firewall"

    // ---- what's there: firewall list, ss, ip --------------------------------------------
    property var st: ({})               // {state: on|firewalld|off|error, other, changes: [{open, spec}]}
    property var listening: []          // [{proto, port, local, prog}]
    property var addrs: []              // ["192.168.1.23"]
    property string host: ""
    readonly property bool isOn: st.state === "on"

    Process {
        id: listProc
        command: [root.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.st = JSON.parse(text) } catch (e) { root.st = { state: "error" } } }
        }
    }
    Process {
        id: ssProc
        command: ["ss", "-Htulnp"]
        stdout: StdioCollector { onStreamFinished: root.listening = root.parseSs(text) }
    }
    Process {
        id: addrProc
        command: ["sh", "-c", "cat /proc/sys/kernel/hostname; ip -j -4 addr show scope global"]
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n")
                root.host = text.slice(0, nl).trim()
                try {
                    // Bridges of VMs and containers aren't your network
                    root.addrs = JSON.parse(text.slice(nl + 1)).filter(i => !/^(virbr|podman|docker|br-|cni|veth|lo)/.test(i.ifname))
                        .reduce((all, i) => all.concat((i.addr_info || []).map(a => a.local)), [])
                } catch (e) { root.addrs = [] }
            }
        }
    }
    function refresh() {
        if (!listProc.running) listProc.running = true
        if (!ssProc.running) ssProc.running = true
        if (!addrProc.running) addrProc.running = true
    }
    // Looks again while open, so a server you just started shows up
    Timer { interval: 3000; repeat: true; running: win.visible && root.view === "firewall" && !change.running; onTriggered: root.refresh() }

    // Network basics the firewall always lets in (DHCP, mDNS, samba-client): not shown
    readonly property var basics: ["68/udp", "546/udp", "5353/udp", "138/udp"]
    function parseSs(text) {
        const seen = {}, out = []
        for (const line of text.split("\n")) {
            const f = line.trim().split(/\s+/)
            if (f.length < 5 || (f[0] !== "tcp" && f[0] !== "udp")) continue
            const i = f[4].lastIndexOf(":")
            const port = Number(f[4].slice(i + 1)), addr = f[4].slice(0, i)
            // shortcut: UDP in the ephemeral range is an app's own client socket, skipped; a
            // UDP server up there would be missed, upgrade to ss's own state if that matters
            if (!port || (f[0] === "udp" && port >= 32768) || basics.includes(port + "/" + f[0])) continue
            const local = /^(127\.|\[::1\]|::1|\[::ffff:127\.)/.test(addr) || addr.includes("%lo")
            const m = /users:\(\("([^"]+)"/.exec(line)
            const key = port + "/" + f[0]
            if (seen[key]) {
                seen[key].local = seen[key].local && local
                if (!seen[key].prog && m) seen[key].prog = m[1]
                continue
            }
            seen[key] = { proto: f[0], port: port, spec: key, local: local, prog: m ? m[1] : "" }
            out.push(seen[key])
        }
        return out.sort((a, b) => a.port - b.port || a.proto.localeCompare(b.proto))
    }

    // ---- ports: the default (1025-65535 open), then your lines in local.nft, in order ----
    function range(spec) {
        const m = /^(\d+)(?:-(\d+))?\/(tcp|udp)$/.exec(spec)
        return m ? { a: +m[1], b: +(m[2] || m[1]), p: m[3] } : null
    }
    function portOpen(port, p) {
        let open = port >= 1025
        for (const c of st.changes || []) {
            const r = range(c.spec)
            if (r && r.p === p && port >= r.a && port <= r.b) open = c.open
        }
        return open
    }
    function specOpen(spec) {
        const r = range(spec)
        return !!r && portOpen(r.a, r.p) && portOpen(r.b, r.p)
    }

    // Apps people open ports for. Names are product names; specs as the helper takes them.
    readonly property var apps: [
        { name: "SSH", icon: "terminal", what: i18n.tr("Log in from another computer. The SSH server must be on too."), specs: ["22/tcp"] },
        { name: "LocalSend", icon: "send", what: i18n.tr("Send files to phones and computers nearby"), specs: ["53317/tcp", "53317/udp"] },
        { name: "KDE Connect", icon: "smartphone", what: i18n.tr("Link your phone to this computer"), specs: ["1714-1764/tcp", "1714-1764/udp"] },
        { name: "Syncthing", icon: "sync", what: i18n.tr("Keep folders the same on your devices"), specs: ["22000/tcp", "22000/udp", "21027/udp"] },
        { name: "Minecraft", icon: "sports_esports", what: i18n.tr("Host a Minecraft world (Java Edition)"), specs: ["25565/tcp"] },
        { name: "Steam", icon: "stadia_controller", what: i18n.tr("Remote Play and game transfers between your computers"), specs: ["27031-27036/udp", "27036/tcp", "27037/tcp"] },
        { name: i18n.tr("Web server"), icon: "language", what: i18n.tr("Show a website from this computer"), specs: ["80/tcp", "443/tcp"] }
    ]
    // A port's name: a known app, else the program listening on it now
    function nameOf(spec) {
        const app = apps.find(a => a.specs.includes(spec)) || apps.find(a => a.specs.some(s => { const r = range(s), q = range(spec); return r && q && r.p === q.p && q.a >= r.a && q.b <= r.b }))
        if (app) return app.name
        const l = listening.find(x => x.spec === spec)
        return l && l.prog ? l.prog : ""
    }

    // ---- changes: pkexec, so DMS's password prompt asks ------------------------------------
    property string message: ""
    property bool bad: false
    function run(args, done) {
        if (change.running) return
        message = ""
        change.done = done
        change.command = ["pkexec", helper].concat(args)
        change.running = true
    }
    Process {
        id: change
        property string done: ""
        onExited: code => {
            // pkexec: 126 = the prompt was closed, 127 = not allowed
            root.bad = code !== 0 && code !== 126
            root.message = code === 0 ? change.done : code === 126 ? root.t("Nothing changed.") : root.t("That didn't work. In a terminal, ujust firewall shows why.")
            if (code === 0) portField.text = ""
            messageTimer.restart()
            root.refresh()
        }
    }
    Timer { id: messageTimer; interval: 8000; onTriggered: root.message = "" }

    function setSpecs(specs, open, label) {
        run([open ? "open" : "close"].concat(specs), (open ? t("%1 is open to your network.") : t("%1 is closed.")).arg(ltr(label)))
    }
    function addPort(open) {
        const m = /^(\d{1,5})(?:\s*-\s*(\d{1,5}))?$/.exec(portField.text.trim())
        const a = m ? +m[1] : 0, b = m ? +(m[2] || m[1]) : 0
        if (!m || a < 1 || b > 65535 || a > b) {
            bad = true
            message = t("Type a port from 1 to 65535, or a range like 6000-6010.")
            messageTimer.restart()
            portField.forceActiveFocus()
            return
        }
        const port = m[2] ? a + "-" + b : String(a)
        const specs = proto === "both" ? [port + "/tcp", port + "/udp"] : [port + "/" + proto]
        setSpecs(specs, open, specs.join(", "))
    }
    property string proto: "tcp"
    property bool showLocal: false

    // ---- colors and fonts (DMS, with Oni Blue night as the fallback) ---------------------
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
    readonly property color side: col("surface_container_low", "#12161F")

    // ---- the window ------------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: "Security"
        implicitWidth: 1040
        implicitHeight: Math.min(900, Math.max(600, (screen ? screen.height : 1000) - 120))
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

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ── The menu ──
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 248
                    color: root.side
                    // Moves the window too, like the top strip
                    MouseArea {
                        anchors { left: parent.left; right: parent.right; top: parent.top }
                        height: 52
                        property point p0
                        onPressed: (m) => p0 = Qt.point(m.x, m.y)
                        onPositionChanged: (m) => { if (pressed && Math.abs(m.x - p0.x) + Math.abs(m.y - p0.y) > 6) win.startSystemMove() }
                        onDoubleClicked: win.maximized = !win.maximized
                    }
                    ColumnLayout {
                        anchors { fill: parent; margins: 16; topMargin: 22 }
                        spacing: 4
                        RowLayout {
                            spacing: 12
                            Layout.bottomMargin: 14
                            Rectangle {
                                implicitWidth: 40; implicitHeight: 40; radius: 12
                                color: root.primaryContainer
                                Text { anchors.centerIn: parent; visible: root.hasIcons; text: "security"; font.family: root.icons; font.pixelSize: 24; color: root.inkOnPrimaryContainer }
                            }
                            Text { text: root.t("Security"); font.family: root.font; font.pixelSize: 21; font.weight: Font.DemiBold; color: root.ink }
                        }
                        Repeater {
                            model: root.pages.filter(p => !p.admin || root.disk.admin)
                            SideItem { required property var modelData; key: modelData.key; icon: modelData.icon; label: modelData.name }
                        }
                        Item { Layout.fillHeight: true }
                        // Who's here: what this account may change
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: who.implicitHeight + 28
                            radius: 16
                            color: root.card
                            ColumnLayout {
                                id: who
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                                    text: root.ltr(root.me)
                                    font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: root.ink
                                }
                                Text {
                                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                    text: root.disk.main ? root.t("Main account: your password opens the disk")
                                        : root.disk.admin ? root.t("Administrator") : root.disk.ok ? root.t("Standard account") : ""
                                    font.family: root.font; font.pixelSize: 12; color: root.dim
                                }
                            }
                        }
                    }
                }

                // ── The page ──
                Item {
                    id: main
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // The top strip holds the window buttons, moves the window and double-click
                    // maximizes, like DMS's headers.
                    MouseArea {
                        anchors { left: parent.left; right: parent.right; top: parent.top }
                        height: 52
                        // Move only once the pointer moves: a move started on press takes the pointer, so
                        // a double-click (maximize) would never arrive
                        property point p0
                        onPressed: (m) => p0 = Qt.point(m.x, m.y)
                        onPositionChanged: (m) => { if (pressed && Math.abs(m.x - p0.x) + Math.abs(m.y - p0.y) > 6) win.startSystemMove() }
                        onDoubleClicked: win.maximized = !win.maximized
                    }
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

                    // ── Password ──
                    Page {
                        key: "password"
                        title: root.t("Password")
                        intro: {
                            const d = root.disk
                            if (d.ok === undefined) return ""
                            if (!d.ok) return root.why.error
                            if (!d.encrypted) return root.t("Your password logs you in. The disk isn't encrypted.")
                            if (!d.main) return root.t("Your password logs you in. It never changes the disk: at start-up, the disk opens with the main account's password (%1).").arg(root.ltr(d.mainName))
                            let s = d.chip ? root.t("One password logs you in and unlocks the disk at start-up, through this computer's security chip, which stops anyone guessing it.")
                                           : root.t("One password logs you in and unlocks the disk at start-up.")
                            if (d.recovery) s += " " + root.t("Your recovery key opens the disk too.")
                            if (d.chip && !d.chipHere) s += " " + root.t("The security chip isn't answering: at start-up, use your recovery key, then set the chip up again below.")
                            return s
                        }
                        Card {
                            title: root.t("Change password")
                            Field { id: curPw; hint: root.t("Your password now") }
                            Field { id: newPw; hint: root.least > 1 ? root.t("New password, at least %1 characters").arg(root.least) : root.t("New password") }
                            Field { id: newPw2; hint: root.t("The new password again"); onAccepted: root.changePassword() }
                            Btn { kind: "primary"; icon: "key"; text: root.t("Change password"); enabled: !root.busy; onClicked: root.changePassword() }
                        }
                        Card {
                            visible: !!root.disk.encrypted && !!root.disk.main
                            title: root.t("Recovery key")
                            note: root.t("If your password is ever lost, the recovery key opens the disk at start-up. A new one replaces the old.")
                            Field { id: rcPw; hint: root.t("Your password, to confirm it's you") }
                            Btn {
                                icon: "restart_alt"; text: root.t("New recovery key"); enabled: !root.busy
                                onClicked: if (root.needed(rcPw)) root.job([root.pinTool, "recovery", "--json"], rcPw.text + "\n",
                                    root.t("Your new recovery key. The old one no longer works. Write it down or take a photo, and keep it away from this computer:"), () => rcPw.text = "")
                            }
                            TextEdit {
                                Layout.fillWidth: true
                                visible: root.recoveryKey !== ""
                                readOnly: true; selectByMouse: true
                                text: root.recoveryKey
                                font.family: "monospace"; font.pixelSize: 18; color: root.ink
                                selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
                                wrapMode: TextEdit.WrapAnywhere
                                LayoutMirroring.enabled: false
                            }
                        }
                        Card {
                            visible: !!root.disk.encrypted && !!root.disk.main && !!root.disk.chipHere
                            title: root.t("Security chip")
                            note: root.disk.chip ? root.t("The chip lets only your password open the disk, and stops anyone guessing it. After a new motherboard, or if the chip was reset, set it up again.")
                                                 : root.t("This computer has a security chip the disk doesn't use yet. With it, wrong guesses at start-up are stopped, and the password can be shorter.")
                            Field { id: chipPw; hint: root.t("Your password, to confirm it's you") }
                            Field { id: rkField; secret: false; hint: root.t("Recovery key, only if your password doesn't open the disk") }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Btn {
                                    icon: "memory"; text: root.disk.chip ? root.t("Set up the chip again") : root.t("Use the security chip"); enabled: !root.busy
                                    onClicked: if (root.needed(chipPw)) root.job([root.pinTool, "chip"].concat(rkField.text.trim() ? ["--recovery"] : []).concat(["--json"]),
                                        chipPw.text + "\n" + rkField.text.trim() + "\n", root.t("Done: your password goes through the chip from the next start."),
                                        () => { chipPw.text = ""; rkField.text = "" })
                                }
                                Btn {
                                    visible: !!root.disk.chip && !!root.disk.lockout && !!root.disk.admin
                                    icon: "lock_reset"; text: root.t("Forget wrong tries"); enabled: !root.busy
                                    onClicked: if (root.needed(chipPw)) root.job([root.pinTool, "chip-reset", "--json"], chipPw.text + "\n",
                                        root.t("Done: the chip forgot the wrong tries."), () => chipPw.text = "")
                                }
                            }
                        }
                        Hint { text: root.t("In a terminal: ujust password.") }
                    }

                    // ── PIN ──
                    Page {
                        key: "pin"
                        title: root.t("PIN")
                        intro: root.t("Like a phone: after you type your password, a short PIN logs you in and unlocks the screen. Your password is still needed after a restart and every 72 hours, or the time you pick below. After 5 wrong PINs, the password again. Your password always works.")
                        Card {
                            title: {
                                const s = root.pinSt
                                if (s.ok === undefined) return ""
                                if (!s.ok) return root.why.error
                                if (!s.encrypted && !s.on) return root.t("This computer's disk isn't encrypted, so the PIN is off. Log in with your password. (Encryption is picked when ONI BLUE is installed.)")
                                if (!s.on) return root.t("PIN: off. You log in and unlock with your password.")
                                if (s.open) return root.t("PIN: on. It works now, until %1.").arg(new Date(s.until * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat))
                                if (s.locked) return root.t("PIN: on. Too many wrong PINs: type your password once, then the PIN works again.")
                                return root.t("PIN: on. Type your password once (log in or unlock), then the PIN works.")
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                visible: !!root.pinSt.encrypted || !!root.pinSt.on
                                spacing: 12
                                Field { id: pinPw; hint: root.t("Your password, to confirm it's you") }
                                Field { id: pin1; digits: true; hint: root.pinSt.on ? root.t("New PIN, 4 to 12 digits (empty: keep it)") : root.t("PIN, 4 to 12 digits") }
                                Field { id: pin2; digits: true; hint: root.t("The PIN again"); onAccepted: root.savePin() }
                                Text {
                                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                    text: root.t("How long the PIN works after your password")
                                    font.family: root.font; font.pixelSize: 14; color: root.ink
                                }
                                Seg {
                                    model: root.choices.map(h => root.hoursText(h))
                                    current: root.choices.indexOf(root.hours)
                                    onPicked: i => root.hours = root.choices[i]
                                }
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Btn { kind: "primary"; icon: root.pinSt.on ? "check" : "pin"; text: root.pinSt.on ? root.t("Save") : root.t("Turn on PIN"); enabled: !root.busy; onClicked: root.savePin() }
                                    Btn {
                                        visible: !!root.pinSt.on
                                        icon: "block"; text: root.t("Turn off PIN"); enabled: !root.busy
                                        onClicked: root.job([root.pinTool, "off", "--json"], "", root.t("PIN is off. You log in and unlock with your password."))
                                    }
                                }
                            }
                        }
                        Hint { text: root.t("Each person sets their own PIN here. In a terminal: ujust pin.") }
                    }

                    // ── Fingerprint and security key ──
                    Page {
                        key: "finger"
                        title: root.t("Fingerprint and security key")
                        intro: root.t("They stay on this computer. For the login screen too, turn them on in Settings → Greeter. Keep \"Use system PAM authentication\" in Settings → Lock Screen off: when it's on, DMS leaves fingerprints and keys out.")
                        Card {
                            title: root.t("Fingerprint")
                            note: root.au.ok === undefined ? "" : root.au.finger === "ready" ? root.t("Fingerprint: %1 added. It unlocks the screen.").arg(root.au.fingers)
                                : root.au.finger === "noreader" ? root.why.noreader : root.au.finger === "nosupport" ? "" : root.t("Fingerprint: none added yet.")
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                visible: root.auStep !== ""
                                text: root.auStep
                                font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.primary
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Btn {
                                    visible: root.au.finger === "ready" || root.au.finger === "none"
                                    kind: "primary"; icon: "fingerprint"; enabled: !root.busy
                                    text: root.au.finger === "ready" ? root.t("Add another finger") : root.t("Add a fingerprint")
                                    onClicked: root.authJob("finger-add", root.t("Fingerprint added. It unlocks the screen now."), "enableFprint")
                                }
                                Btn {
                                    visible: root.au.finger === "ready"
                                    icon: "delete"; text: root.t("Remove fingerprints"); enabled: !root.busy
                                    onClicked: root.authJob("finger-remove", root.t("Fingerprints removed."), "")
                                }
                            }
                        }
                        Card {
                            visible: root.au.key === "ready" || root.au.key === "none"
                            title: root.t("Security key")
                            note: root.au.key === "ready" ? root.t("Security key: %1 added. It unlocks the screen.").arg(root.au.keys) : root.t("Security key: none added yet.")
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Btn {
                                    kind: "primary"; icon: "key"; enabled: !root.busy
                                    text: root.au.key === "ready" ? root.t("Add another key") : root.t("Add a security key")
                                    onClicked: root.authJob("key-add", root.t("Security key added. It unlocks the screen now."), "enableU2f")
                                }
                                Btn {
                                    visible: root.au.key === "ready"
                                    icon: "delete"; text: root.t("Remove security keys"); enabled: !root.busy
                                    onClicked: root.authJob("key-remove", root.t("Security keys removed."), "")
                                }
                            }
                        }
                    }

                    // ── Auto-login: the main account only ──
                    Page {
                        key: "autologin"
                        title: root.t("Auto-login")
                        intro: root.disk.main || root.disk.ok === undefined ? root.t("At start-up you type the disk password, then go straight to your desktop, like a phone after its PIN. The lock screen still asks for your password or PIN. Saved passwords (the keyring) stay locked until an app needs one: type your password once then.")
                            : root.t("Only the main account (%1) can log in automatically: its password opens the disk at start-up, so nothing is skipped.").arg(root.ltr(root.disk.mainName || ""))
                        Card {
                            visible: !!root.disk.main
                            title: root.t("Log in automatically")
                            Row2 {
                                icon: "login"
                                label: root.autoOn ? root.t("On: from the next start, you go straight to your desktop.")
                                                        : root.t("Off: the login screen asks for your password or PIN.")
                                detail: root.disk.encrypted ? "" : root.t("This disk isn't encrypted: anyone who turns on this computer gets your desktop.")
                                Switch {
                                    on: root.autoSet === "true"
                                    name: root.t("Log in automatically")
                                    enabled: root.autoSet !== "" && !ipcProc.running
                                    onToggled: v => root.dmsSet("greeterAutoLogin", v, root.t("DMS finishes this: press Apply changes in its Settings → Greeter. It asks for your password once."))
                                }
                            }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                visible: root.autoSet === ""
                                text: root.t("DMS isn't answering. Auto-login is in DMS Settings → Greeter.")
                                font.family: root.font; font.pixelSize: 13; color: root.dim
                            }
                            // DMS applies it with the administrator's password (its terminal or prompt)
                            Rectangle {
                                Layout.fillWidth: true
                                visible: root.autoPending
                                implicitHeight: pend.implicitHeight + 28
                                radius: 16
                                color: root.primaryContainer
                                ColumnLayout {
                                    id: pend
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 16 }
                                    spacing: 10
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                        text: root.t("One more step: DMS applies it. In DMS Settings → Greeter, press Apply changes. It asks for your password once.")
                                        font.family: root.font; font.pixelSize: 14; color: root.inkOnPrimaryContainer
                                    }
                                    Btn { kind: "primary"; icon: "open_in_new"; text: root.t("Open DMS Settings → Greeter"); onClicked: root.dmsOpen("greeter") }
                                }
                            }
                        }
                    }

                    // ── Accounts: admins ──
                    Page {
                        key: "accounts"
                        title: root.t("Accounts")
                        intro: root.t("Everyone has their own password, PIN and files. Only the main account's password opens the disk.")
                        Card {
                            title: root.t("Accounts on this computer")
                            Repeater {
                                model: root.people
                                ColumnLayout {
                                    id: acct
                                    required property var modelData
                                    readonly property bool isMe: modelData.name === root.me
                                    readonly property bool isMain: modelData.name === root.disk.mainName
                                    Layout.fillWidth: true
                                    spacing: 12
                                    Row2 {
                                        icon: acct.modelData.admin ? "shield_person" : "person"
                                        label: acct.modelData.full ? acct.modelData.full + "  ·  " + root.ltr(acct.modelData.name) : root.ltr(acct.modelData.name)
                                        detail: [acct.isMe ? root.t("You") : "", acct.isMain ? root.t("Main account: opens the disk") : "",
                                                 acct.modelData.admin ? root.t("Administrator") : root.t("Standard account")].filter(x => x).join("  ·  ")
                                        Btn {
                                            visible: !acct.isMe && !acct.isMain && !!root.disk.admin
                                            small: true; icon: "lock_reset"; text: root.t("Reset password")
                                            enabled: !root.busy
                                            onClicked: { root.resetting = root.resetting === acct.modelData.name ? "" : acct.modelData.name; rsNew.focusIt() }
                                        }
                                    }
                                    // Their new password, with what it means for them
                                    Rectangle {
                                        Layout.fillWidth: true
                                        visible: root.resetting === acct.modelData.name
                                        implicitHeight: rs.implicitHeight + 32
                                        radius: 18
                                        color: root.cardHi
                                        ColumnLayout {
                                            id: rs
                                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                                            spacing: 10
                                            Text {
                                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                                text: root.t("%1 gets a new password. Their files stay. Their PIN turns off, and their saved passwords (the keyring) start empty: the old ones are kept aside but can't be opened. Tell them the new password; they can change it here.").arg(root.ltr(acct.modelData.name))
                                                font.family: root.font; font.pixelSize: 13; color: root.ink
                                            }
                                            Field { id: rsNew; hint: root.t("Their new password") }
                                            Field { id: rsNew2; hint: root.t("Their new password again") }
                                            Field { id: rsMine; hint: root.t("Your password, to confirm it's you") }
                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: 8
                                                Btn {
                                                    kind: "primary"; icon: "lock_reset"; text: root.t("Reset password"); enabled: !root.busy
                                                    onClicked: {
                                                        if (!root.needed(rsNew) || !root.needed(rsMine)) return
                                                        if (rsNew.text !== rsNew2.text) { rsNew2.error = true; root.say(root.t("The two passwords don't match."), true); return }
                                                        root.job([root.pinTool, "reset", acct.modelData.name, "--json"], rsMine.text + "\n" + rsNew.text + "\n",
                                                            root.t("Done: %1's password changed. Their PIN is off and their saved passwords start empty.").arg(root.ltr(acct.modelData.name)),
                                                            () => { rsNew.text = ""; rsNew2.text = ""; rsMine.text = ""; root.resetting = "" })
                                                    }
                                                }
                                                Btn { icon: "close"; text: root.t("Cancel"); onClicked: { root.resetting = ""; rsNew.text = ""; rsNew2.text = ""; rsMine.text = "" } }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Card {
                            title: root.t("Add or remove accounts")
                            note: root.t("Adding and removing accounts, and choosing who's an administrator, is in DMS Settings → Users. New accounts never open the disk.")
                            Btn { icon: "open_in_new"; text: root.t("Open DMS Settings → Users"); onClicked: root.dmsOpen("users") }
                        }
                    }

                    // ── Firewall ──
                    Page {
                        key: "firewall"
                        title: root.t("Firewall")
                        intro: root.t("Who on your network may connect to this computer.")
                    // ── On or off ──
                    Rectangle {
                        id: hero
                        Layout.fillWidth: true
                        implicitHeight: head.implicitHeight + 40
                        radius: 24
                        color: root.st.state === "off" ? root.errContainer : root.primaryContainer
                        readonly property color inkHere: root.st.state === "off" ? root.inkOnErrContainer : root.inkOnPrimaryContainer
                        GridLayout {
                            id: head
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 20 }
                            columns: win.width < 560 ? 2 : 3
                            columnSpacing: 16; rowSpacing: 12
                            Text {
                                visible: root.hasIcons
                                text: root.st.state === "off" ? "gpp_bad" : "verified_user"
                                font.family: root.icons; font.pixelSize: 44; color: hero.inkHere
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Text {
                                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                    text: ({ on: root.t("The firewall is on"), firewalld: root.t("firewalld is in charge"), off: root.t("The firewall is off"),
                                             error: root.t("The firewall's state couldn't be read.") })[root.st.state] || root.t("Firewall")
                                    font.family: root.font; font.pixelSize: 22; font.weight: Font.DemiBold; color: hero.inkHere
                                }
                                Text {
                                    Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                    text: ({ on: root.t("Other computers on your network can reach ports 1025 to 65535, for games, file sharing and apps you run, like on Fedora Workstation. Ports 1 to 1024 are closed, SSH (22) among them. Your own connections out are never blocked."),
                                             firewalld: root.t("You switched to Fedora's firewalld. Change it with firewall-cmd, or go back to ONI BLUE's firewall."),
                                             off: root.t("Every port is open to everyone on your network. It stays off until you turn it on.") })[root.st.state] || ""
                                    font.family: root.font; font.pixelSize: 14; color: hero.inkHere; opacity: 0.9
                                }
                            }
                            Btn {
                                Layout.columnSpan: win.width < 560 ? 2 : 1
                                visible: ["on", "off", "firewalld"].includes(root.st.state)
                                kind: root.isOn ? "plain" : "primary"
                                icon: root.isOn ? "power_settings_new" : "shield"
                                text: root.isOn ? root.t("Turn off") : root.st.state === "off" ? root.t("Turn on") : root.t("Use ONI BLUE's firewall")
                                enabled: !change.running
                                onClicked: root.isOn ? root.run(["off"], root.t("The firewall is off.")) : root.run(["use-oni"], root.t("The firewall is on."))
                            }
                        }
                    }

                    // ── What just happened, or waiting for the password ──
                    Rectangle {
                        Layout.fillWidth: true
                        visible: change.running || root.message !== ""
                        implicitHeight: msg.implicitHeight + 24
                        radius: 16
                        color: root.bad ? root.errContainer : root.cardHi
                        RowLayout {
                            id: msg
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 16 }
                            spacing: 12
                            Text {
                                visible: root.hasIcons
                                text: change.running ? "lock" : root.bad ? "error" : "check_circle"
                                font.family: root.icons; font.pixelSize: 22; color: root.bad ? root.inkOnErrContainer : root.primary
                            }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                text: change.running ? root.t("Type your password in the window that opened.") : root.message
                                font.family: root.font; font.pixelSize: 14; color: root.bad ? root.inkOnErrContainer : root.ink
                            }
                        }
                    }

                    // ── Where other devices find this computer ──
                    Card {
                        visible: root.addrs.length > 0
                        title: root.t("This computer on your network")
                        Text {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                            text: root.t("To test from another device on the same network, use one of these addresses with the port, like %1.")
                                .arg(root.ltr((root.addrs[0] || "") + ":8080"))
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: root.addrs.concat(root.host ? [root.host + ".local"] : [])
                                Rectangle {
                                    required property string modelData
                                    implicitWidth: at.implicitWidth + 28; implicitHeight: 36; radius: 18
                                    color: root.cardHi
                                    TextInput {
                                        id: at; anchors.centerIn: parent
                                        text: parent.modelData
                                        readOnly: true; selectByMouse: true
                                        selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
                                        font.family: "monospace"; font.pixelSize: 14; color: root.ink
                                    }
                                    LayoutMirroring.enabled: false
                                }
                            }
                        }
                    }

                    // ── Apps ──
                    Card {
                        title: root.t("Apps")
                        note: root.t("On: other computers on your network can reach the app here.")
                        enabled: root.isOn && !change.running
                        Repeater {
                            model: root.apps
                            Row2 {
                                id: ar
                                required property var modelData
                                icon: modelData.icon
                                label: modelData.name
                                detail: modelData.what + "  ·  " + root.ltr(modelData.specs.join(", "))
                                Switch {
                                    on: ar.modelData.specs.every(s => root.specOpen(s))
                                    name: ar.modelData.name
                                    onToggled: v => root.setSpecs(ar.modelData.specs, v, ar.modelData.name)
                                }
                            }
                        }
                    }

                    // ── Listening now ──
                    Card {
                        title: root.t("Listening now")
                        note: root.t("Programs on this computer waiting for connections. Start a server and it shows up here.")
                        Text {
                            visible: root.listening.length === 0
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                            text: root.t("Nothing is listening right now.")
                            font.family: root.font; font.pixelSize: 14; color: root.dim
                        }
                        Repeater {
                            model: root.listening.filter(x => !x.local)
                            Row2 {
                                id: lr
                                required property var modelData
                                readonly property bool open: root.st.state !== "on" || root.specOpen(modelData.spec)
                                icon: open ? "lock_open" : "lock"
                                label: (modelData.prog || root.nameOf(modelData.spec) || root.t("System service")) + "  ·  " + root.ltr(modelData.spec)
                                detail: root.st.state === "firewalld" ? root.t("firewalld decides.")
                                      : open ? root.t("Other devices on your network can reach it.") : root.t("Blocked by the firewall.")
                                Btn {
                                    visible: root.isOn
                                    small: true
                                    kind: lr.open ? "plain" : "primary"
                                    text: lr.open ? root.t("Close") : root.t("Open")
                                    enabled: !change.running
                                    onClicked: root.setSpecs([lr.modelData.spec], !lr.open, lr.modelData.spec)
                                }
                            }
                        }
                        // Programs on localhost: the firewall plays no part, so they're folded away
                        Btn {
                            readonly property int n: root.listening.filter(x => x.local).length
                            visible: n > 0
                            small: true
                            icon: root.showLocal ? "expand_less" : "expand_more"
                            text: root.t("Only this computer can reach (%1)").arg(n)
                            onClicked: root.showLocal = !root.showLocal
                        }
                        Text {
                            visible: root.showLocal && root.listening.some(x => x.local)
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                            text: root.t("These listen on localhost, so other devices can't reach them, firewall or not. To test one from another device, start it on 0.0.0.0.")
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                        Repeater {
                            model: root.showLocal ? root.listening.filter(x => x.local) : []
                            Row2 {
                                required property var modelData
                                icon: "computer"
                                faded: true
                                label: (modelData.prog || root.t("System service")) + "  ·  " + root.ltr(modelData.spec)
                            }
                        }
                    }

                    // ── Any port ──
                    Card {
                        title: root.t("Ports")
                        enabled: root.isOn && !change.running
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 44; radius: 14
                                color: root.cardHi
                                border.width: portField.activeFocus ? 2 : 0; border.color: root.primary
                                TextInput {
                                    id: portField
                                    anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: root.font; font.pixelSize: 15; color: root.ink
                                    selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
                                    inputMethodHints: Qt.ImhPreferNumbers
                                    maximumLength: 11
                                    onAccepted: root.addPort(true)
                                    Keys.onEscapePressed: e => { if (text) { text = ""; e.accepted = true } else e.accepted = false }
                                    Accessible.name: root.t("Port, like 8080 or 6000-6010")
                                    Text {
                                        anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                        visible: !parent.text
                                        text: root.t("Port, like 8080 or 6000-6010")
                                        font.family: root.font; font.pixelSize: 15; color: root.dim
                                    }
                                }
                            }
                            Seg {
                                model: ["TCP", "UDP", root.t("Both")]
                                current: ["tcp", "udp", "both"].indexOf(root.proto)
                                onPicked: i => root.proto = ["tcp", "udp", "both"][i]
                            }
                        }
                        RowLayout {
                            spacing: 8
                            Btn { kind: "primary"; icon: "lock_open"; text: root.t("Open"); onClicked: root.addPort(true) }
                            Btn { icon: "lock"; text: root.t("Close"); onClicked: root.addPort(false) }
                        }
                        Text {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                            text: (root.st.changes || []).length === 0 ? root.t("You haven't changed any port. The default above is in use.") : root.t("Your changes. Reset puts a port back to the default.")
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                        Repeater {
                            model: root.st.changes || []
                            Row2 {
                                id: cr
                                required property var modelData
                                icon: modelData.open ? "lock_open" : "lock"
                                label: (root.nameOf(modelData.spec) ? root.nameOf(modelData.spec) + "  ·  " : "") + root.ltr(modelData.spec)
                                detail: modelData.open ? root.t("Open to your network") : root.t("Closed")
                                Btn {
                                    small: true
                                    text: root.t("Reset")
                                    // The opposite of your line drops it: the port is back to the default
                                    onClicked: root.run([cr.modelData.open ? "close" : "open", cr.modelData.spec], root.t("%1 is back to the default.").arg(root.ltr(cr.modelData.spec)))
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                        text: (root.st.other ? root.t("You also have rules of your own in /etc/oni-blue/firewall.d. This page leaves them as they are.") + " " : "")
                            + root.t("Changes ask for your password and stay after restarts and updates. In a terminal: ujust firewall.")
                        font.family: root.font; font.pixelSize: 13; color: root.dim
                    }
                    }

                    // ── What just happened: a note at the bottom, over every page ──
                    Rectangle {
                        z: 3
                        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 20 }
                        width: Math.min(parent.width - 48, 640)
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
                                text: root.busy ? "hourglass_top" : root.noteBad ? "error" : "check_circle"
                                font.family: root.icons; font.pixelSize: 22; color: root.noteBad ? root.inkOnErrContainer : root.primary
                            }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                text: root.note
                                font.family: root.font; font.pixelSize: 14; color: root.noteBad ? root.inkOnErrContainer : root.ink
                            }
                            Text {
                                visible: root.hasIcons && !root.busy
                                text: "close"
                                font.family: root.icons; font.pixelSize: 20; color: root.dim
                                MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: root.note = "" }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- testing: ONI_SECURITY_SHOT=/path.png saves a picture of the window, then quits
    Timer {
        running: (Quickshell.env("ONI_SECURITY_SHOT") || "") !== ""
        interval: Number(Quickshell.env("ONI_SECURITY_SHOT_DELAY") || 2500)
        onTriggered: bg.grabToImage(r => { r.saveToFile(Quickshell.env("ONI_SECURITY_SHOT")); Qt.quit() })
    }

    // ================= parts =================
    // A page: its title and what it's for, then its cards; scrolls when it's long
    component Page: Flickable {
        id: pg
        default property alias content: col.data
        property string key: ""
        property string title: ""
        property string intro: ""
        anchors { fill: parent; topMargin: 52 }
        visible: root.view === key
        contentWidth: width
        contentHeight: col.implicitHeight + 120   // room for the note at the bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: col
            x: (pg.width - width) / 2
            width: Math.min(pg.width - 48, 720)
            spacing: 16
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
                text: pg.title
                font.family: root.font; font.pixelSize: 28; font.weight: Font.DemiBold; color: root.ink
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                visible: text !== ""
                text: pg.intro
                font.family: root.font; font.pixelSize: 14; color: root.dim
                Layout.bottomMargin: 4
            }
        }
    }

    component SideItem: Rectangle {
        id: si
        property string key: ""
        property string icon: ""
        property string label: ""
        readonly property bool on: root.view === key
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 12
        color: on ? root.primaryContainer : sm.containsMouse ? root.alpha(root.ink, 0.06) : "transparent"
        activeFocusOnTab: true
        border.width: activeFocus ? 2 : 0; border.color: root.primary
        Accessible.role: Accessible.PageTab
        Accessible.name: label
        Keys.onSpacePressed: root.view = key
        Keys.onReturnPressed: root.view = key
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            spacing: 12
            Text { visible: root.hasIcons; text: si.icon; font.family: root.icons; font.pixelSize: 20; color: si.on ? root.inkOnPrimaryContainer : root.dim }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                text: si.label
                font.family: root.font; font.pixelSize: 14; font.weight: si.on ? Font.DemiBold : Font.Normal
                color: si.on ? root.inkOnPrimaryContainer : root.ink
            }
        }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.view = si.key }
    }

    // A text field: a password unless secret is false (the eye shows it), or digits (PIN)
    component Field: Rectangle {
        id: fd
        property alias text: ti.text
        property string hint: ""
        property bool secret: true
        property bool digits: false
        property bool error: false
        property bool shown: false
        signal accepted()
        function focusIt() { ti.forceActiveFocus() }
        Layout.fillWidth: true
        implicitHeight: 48
        radius: 14
        color: root.cardHi
        border.width: error || ti.activeFocus ? 2 : 0
        border.color: error ? root.err : root.primary
        TextInput {
            id: ti
            anchors { left: parent.left; right: fd.secret ? eye.left : parent.right; leftMargin: 16; rightMargin: fd.secret ? 8 : 16; verticalCenter: parent.verticalCenter }
            echoMode: (fd.secret || fd.digits) && !fd.shown ? TextInput.Password : TextInput.Normal
            inputMethodHints: fd.digits ? Qt.ImhDigitsOnly : (fd.secret ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText : Qt.ImhNone)
            maximumLength: fd.digits ? 12 : 512
            font.family: root.font; font.pixelSize: 15; color: root.ink
            selectionColor: root.primary; selectedTextColor: root.inkOnPrimary
            clip: true
            activeFocusOnTab: true
            onTextEdited: fd.error = false
            onAccepted: fd.accepted()
            Accessible.name: fd.hint
            Text {
                anchors.fill: parent; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignLeft
                visible: !parent.text
                text: fd.hint
                elide: Text.ElideRight
                font.family: root.font; font.pixelSize: 15; color: root.dim
            }
        }
        Text {
            id: eye
            visible: fd.secret && root.hasIcons
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            text: fd.shown ? "visibility_off" : "visibility"
            font.family: root.icons; font.pixelSize: 20; color: root.dim
            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: fd.shown = !fd.shown }
        }
    }

    // A quiet line under the cards
    component Hint: Text {
        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
        font.family: root.font; font.pixelSize: 13; color: root.dim
    }

    // ================= parts =================
    component Card: Rectangle {
        id: cd
        default property alias content: inner.data
        property string title: ""
        property string note: ""
        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + 40
        radius: 24
        color: root.card
        opacity: enabled ? 1 : 0.5
        ColumnLayout {
            id: inner
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
            spacing: 12
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
                text: cd.title
                font.family: root.font; font.pixelSize: 18; font.weight: Font.DemiBold; color: root.ink
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                visible: text !== ""
                text: cd.note
                font.family: root.font; font.pixelSize: 13; color: root.dim
            }
        }
    }

    // A row: icon, name and one line, then whatever goes on the end (a switch, a button)
    component Row2: RowLayout {
        id: r2
        default property alias end: tail.data
        property string icon: ""
        property string label: ""
        property string detail: ""
        property bool faded: false
        Layout.fillWidth: true
        spacing: 14
        Rectangle {
            visible: root.hasIcons
            implicitWidth: 40; implicitHeight: 40; radius: 20
            color: root.cardHi
            Text { anchors.centerIn: parent; text: r2.icon; font.family: root.icons; font.pixelSize: 22; color: r2.faded ? root.dim : root.primary }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
                text: r2.label
                font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: r2.faded ? root.dim : root.ink
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                visible: text !== ""
                text: r2.detail
                font.family: root.font; font.pixelSize: 13; color: root.dim
            }
        }
        Item { id: tail; implicitWidth: childrenRect.width; implicitHeight: childrenRect.height }
    }

    component Switch: Rectangle {
        id: sw
        property bool on: false
        property string name: ""
        signal toggled(bool v)
        implicitWidth: 56; implicitHeight: 32; radius: 16
        color: on ? root.primary : root.cardHi
        border.width: on ? 0 : 2; border.color: activeFocus ? root.primary : root.outline
        activeFocusOnTab: true
        Accessible.role: Accessible.CheckBox
        Accessible.name: name
        Accessible.checked: on
        Keys.onSpacePressed: sw.toggled(!sw.on)
        Keys.onReturnPressed: sw.toggled(!sw.on)
        Rectangle {
            anchors { verticalCenter: parent.verticalCenter; left: sw.on ? undefined : parent.left; right: sw.on ? parent.right : undefined; margins: sw.on ? 4 : 8 }
            width: sw.on ? 24 : 16; height: width; radius: width / 2
            color: sw.on ? root.inkOnPrimary : root.dim
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled(!sw.on) }
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        property string icon: ""
        property string kind: "plain"   // plain or primary
        property bool small: false
        signal clicked()
        implicitHeight: small ? 36 : 44
        implicitWidth: bl.implicitWidth + (small ? 26 : 34)
        radius: implicitHeight / 2
        opacity: enabled ? 1 : 0.45
        color: {
            const base = kind === "primary" ? root.primary : root.cardHi
            return bm.pressed ? Qt.darker(base, 1.15) : bm.containsMouse ? Qt.lighter(base, 1.08) : base
        }
        border.width: activeFocus ? 2 : 0; border.color: root.ink
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: text
        Keys.onSpacePressed: b.clicked()
        Keys.onReturnPressed: b.clicked()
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
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }

    component Seg: Row {
        id: sg
        property var model: []
        property int current: 0
        signal picked(int i)
        spacing: 2
        Repeater {
            model: sg.model
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool on: sg.current === index
                implicitWidth: sl.implicitWidth + 28; implicitHeight: 44
                radius: 14
                color: on ? root.primary : root.cardHi
                activeFocusOnTab: true
                border.width: activeFocus ? 2 : 0; border.color: root.ink
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData
                Accessible.checked: on
                Keys.onSpacePressed: sg.picked(index)
                Text { id: sl; anchors.centerIn: parent; text: parent.modelData; font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: parent.on ? root.inkOnPrimary : root.ink }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sg.picked(parent.index) }
            }
        }
    }
}
