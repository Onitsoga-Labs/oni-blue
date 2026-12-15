//@ pragma AppId com.onitsoga.OniBlue.Security
// Oni Blue: Security. One window with a page per job, like Wallpapers: your password (and
// the disk's, for the main account), the PIN, fingerprints and security keys, logging in
// automatically, saved passwords (the keyring, a password manager, SSH keys), the accounts
// on this computer (admins) and the firewall.
// Opened by /usr/libexec/oni-blue/security-app [page] (one window). Runs nothing once closed.
//
// Who may do what (oni-pin checks it, not this window):
//   - The main account (/etc/oni-blue/main-account, the installer's): one password for the
//     account and the disk. Only it changes the disk's, the recovery key and the chip, and
//     only it may log in automatically (DMS's own Greeter setting, applied by DMS).
//   - Everyone: their own password (never the disk's), PIN, fingerprints and keys.
//   - Admins: reset another account's password (not the main one's), through oni-pin.
// Password changes run /usr/libexec/oni-blue/oni-pin as the person, who types their
// password here (like DMS's own forms); the keyring follows (oni-pin runs `passwords
// rekey`). Saved passwords runs /usr/libexec/oni-blue/passwords as the person; the
// firewall runs its helper through pkexec.
// DMS's settings change only through DMS (dms ipc). docs/MAINTAINING.md → Security app.
//
// Testing: ONI_PIN_CMD, ONI_AUTH_CMD, ONI_DMS_CMD, ONI_PASSWORDS_CMD and ONI_FIREWALL_CMD swap the helpers,
// ONI_GREETD_CONFIG the login screen's file, ONI_SECURITY_PAGE picks the page, ONI_SECURITY_SHOT=<png> saves a picture and quits
// (ONI_SECURITY_SHOT_DELAY, ms; ONI_SECURITY_SCROLL, px down). scripts/test-security/run.sh shows every page.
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
        { key: "passwords", icon: "password", name: t("Saved passwords") },
        { key: "accounts", icon: "group", name: t("Accounts"), admin: true },
        { key: "firewall", icon: "shield", name: t("Firewall") }
    ]
    property string view: pages.some(p => p.key === Quickshell.env("ONI_SECURITY_PAGE")) ? Quickshell.env("ONI_SECURITY_PAGE") : "password"
    onViewChanged: {
        note = ""
        if (view === "firewall") refresh()
        if (view === "passwords" && !krProc.running) krProc.running = true
    }

    // ---- who I am, and the disk (oni-pin disk --json) --------------------------------------
    readonly property string me: Quickshell.env("USER") || ""
    readonly property string pinTool: Quickshell.env("ONI_PIN_CMD") || "/usr/libexec/oni-blue/oni-pin"
    readonly property string authTool: Quickshell.env("ONI_AUTH_CMD") || "/usr/libexec/oni-blue/oni-auth"
    readonly property string dmsCmd: Quickshell.env("ONI_DMS_CMD") || "dms"
    readonly property string pwTool: Quickshell.env("ONI_PASSWORDS_CMD") || "/usr/libexec/oni-blue/passwords"
    property var disk: ({})         // {encrypted, chip, chipHere, recovery, plain, admin, main, mainName, lockout}
    property var kr: ({})           // passwords status: {service, login: open|locked|none, autologin, ssh, sshReady, managers}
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
    Process { id: krProc; command: [root.pwTool, "status"]; stdout: StdioCollector { onStreamFinished: root.kr = root.parse(text) } }
    Process {
        id: peopleProc
        property string last: ""
        command: ["sh", "-c", "getent passwd; echo ---; getent group wheel"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Every job looks again: only a change rebuilds the rows, so a reset that
                // failed keeps what was typed
                if (text === peopleProc.last) return
                peopleProc.last = text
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
        for (const p of [diskProc, pinProc, auProc, peopleProc, autoProc, krProc]) if (!p.running) p.running = true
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
        "norecovery": t("Make a recovery key first, above: with the chip, it's the only way into the disk if the chip is ever reset."),
        "kargs": t("Couldn't change the start-up settings. Nothing changed. Try again after updates finish."),
        "lockout": t("The chip's lockout password isn't on this computer, or the chip refused it."),
        "plain": t("A PIN needs an encrypted disk, and this one isn't encrypted."),
        "pin": t("The PIN must be 4 to 12 digits."),
        "hours": t("Pick how long the PIN works."),
        "noreader": t("No fingerprint reader found. Some readers need a driver ONI BLUE doesn't have yet."),
        "full": t("All ten fingers are added."),
        "finger": t("The finger wasn't added. Try again, and lift and touch the reader each time it asks."),
        "nosupport": t("Security keys aren't supported on this system."),
        "key": t("No key answered. Plug it in, press Add, then touch it when it blinks."),
        "timeout": t("Time ran out, so nothing was added. Try again."),
        "old": t("That's not the password they open with."),
        "login": t("That's not your login password."),
        "service": t("The keyring isn't running. Log out and back in, then try again."),
        "error": t("Something went wrong. Nothing changed.")
    })
    function say(text, bad) { note = text; noteBad = !!bad; noteTimer.restart() }
    // Quitting kills the helper while root may still be at work: a new recovery key would never
    // show, a new password would leave the keyring on the old one. So not while a change runs.
    // The job's own line stays ("Touch your security key when it blinks." still matters).
    function quit() { if (busy) say(t("Wait until this finishes.") + "\n" + jobProc.doing, false); else Qt.quit() }
    // cmd: the helper and its words; input: the secrets, one per line; done: what to say
    // (or {changed, other, none} by the disk's answer); onOk: clear the fields
    function job(cmd, input, done, onOk, busyText) {
        if (busy) return
        busy = true
        note = busyText || t("Working on it. This can take a minute…")
        jobProc.doing = note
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
        property string doing: ""   // the busy line, for quit()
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
    Timer { id: noteTimer; interval: 10000; onTriggered: if (!root.busy && !change.running) root.note = "" }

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
        }, r => {
            curPw.text = ""; newPw.text = ""; newPw2.text = ""
            // oni-pin moved the keyring to the new password, unless it was on another one already
            if (r.keyring === "old") say(t("Your password changed, but your saved passwords still open with an older one. Fix it on the Saved passwords page."), true)
        })
    }

    // ---- saved passwords: the keyring, a password manager, who answers ssh ---------------
    property bool krFix: false      // the older-password form, with auto-login (else it shows when locked)
    property bool krSure: false     // Start over asks twice
    readonly property var managers: [
        { id: "1password", name: "1Password", about: t("From 1Password's own repository, with its SSH agent and command line. It's added to the system, so system updates take a little longer. Installs in a terminal.") },
        { id: "bitwarden", name: "Bitwarden", about: t("From Flathub, published by Bitwarden.") },
        { id: "protonpass", name: "Proton Pass", about: t("From Proton's own download, with its command line, into your home folder. System updates stay the same. Installs in a terminal.") },
        { id: "keepassxc", name: "KeePassXC", about: t("From Flathub. Your passwords stay in one file on this computer, with no account.") },
        { id: "secrets", name: "GNOME Secrets", about: t("From Flathub. A simpler app for the same kind of file as KeePassXC.") }
    ]
    // Others, from their makers' sites: no Flatpak by them, no signed repository for us to use
    readonly property var otherManagers: [
        { name: "Dashlane", url: "https://www.dashlane.com/download", app: false },
        { name: "Keeper", url: "https://www.keepersecurity.com/download.html?t=d&p=linux", app: true },
        { name: "NordPass", url: "https://support.nordpass.com/hc/en-us/articles/40176839614225-Installing-NordPass-desktop-application-on-Linux", app: false },
        { name: "Enpass", url: "https://www.enpass.io/downloads/", app: true },
        { name: "LastPass", url: "https://www.lastpass.com/download", app: false },
        { name: "RoboForm", url: "https://www.roboform.com/download-linux", app: false }
    ]
    // The command lines apps and AI agents use (passwords status -> clis). get: what installs it
    readonly property var cliRows: [
        { cmds: ["op"], who: "1Password", get: "1password" },
        { cmds: ["bw"], who: "Bitwarden", get: "bitwarden" },
        { cmds: ["rbw"], who: t("Bitwarden, unofficial. Works without the app.") },
        { cmds: ["pass-cli"], who: "Proton Pass", get: "protonpass" },
        { cmds: ["keepassxc-cli"], who: t("KeePassXC and GNOME Secrets files"), get: "keepassxc" },
        { cmds: ["pass", "gopass"], who: t("The Unix password store") },
        { cmds: ["lpass"], who: "LastPass" },
        { cmds: ["secret-tool"], who: t("This computer's keyring") }
    ]
    function cliReady(row) { return row.cmds.every(c => !!(kr.clis || {})[c]) }
    // A desktop app always comes with its command line (owner, 2026-12-08): each row installs both
    function cliGet(row) { mgrGet(managers.find(m => m.id === row.get)) }
    function mgr(id) { return (kr.managers || []).find(m => m.id === id) || {} }
    function mgrOpen(m) { Quickshell.execDetached(["uwsm", "app", "--", mgr(m.id).desktop]) }
    // ujust installs in a terminal (rpm-ostree and polkit need the person there; a shell stays
    // open to read what it said). The page looks again every few seconds for 10 minutes.
    property double watchUntil: 0
    function inTerminal(title, recipe) {
        Quickshell.execDetached(["xdg-terminal-exec", "--title=" + title, "--", "sh", "-c", "ujust " + recipe + "; exec \"${SHELL:-bash}\""])
        watchUntil = Date.now() + 600000
    }
    Timer {
        interval: 3000; repeat: true
        running: root.view === "passwords" && root.watchUntil > 0
        onTriggered: { if (Date.now() > root.watchUntil) root.watchUntil = 0; else if (!krProc.running) krProc.running = true }
    }
    function mgrGet(m) {
        if (m.id === "protonpass") inTerminal("Proton Pass", "install-proton-pass")
        else if (m.id === "1password") inTerminal("1Password", "install-1password")
        else job([pwTool, "install", m.id], "", t("%1 is installed. Open it here or from the launcher.").arg(m.name), null,
                 t("Installing %1 from Flathub. This can take a few minutes…").arg(m.name))
    }
    // 1Password from Flathub (Bazaar): its SSH agent stays in its sandbox (passwords: ssh_state)
    readonly property bool opFlatpak: mgr("1password").here === "flatpak"
    // Who hands your SSH keys to ssh and git: the keyring, or a manager that's here
    readonly property var sshOpts: [{ id: "keyring", name: t("Keyring") }, { id: "1password", name: "1Password" }, { id: "bitwarden", name: "Bitwarden" }]
        .filter(o => o.id === "keyring" || o.id === kr.ssh || !!mgr(o.id).here)
    function krUnlock() {
        if (needed(krPw)) job([pwTool, "unlock"], krPw.text + "\n", t("They're open. Apps can sign in now."), () => krPw.text = "")
    }
    function krRepair() {
        if (!needed(krOld) || !needed(krNow)) return
        job([pwTool, "repair"], krOld.text + "\n" + krNow.text + "\n", t("Fixed: they open with your login password now, and each time you log in."),
            () => { krOld.text = ""; krNow.text = ""; krFix = false; krSure = false })
    }
    function krStartOver() {
        if (!needed(krNow)) return
        job([pwTool, "start-over"], krNow.text + "\n", t("Done: a new, empty keyring opens with your login password. Apps ask you to sign in again, once."),
            () => { krOld.text = ""; krNow.text = ""; krFix = false; krSure = false })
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
    // pw: the field with the login password (security keys), sent on stdin
    function authJob(op, done, dmsKey, pw) {
        job([authTool, op], pw ? pw.text + "\n" : "",
            done, () => { if (pw) pw.text = ""; if (dmsKey) dmsSet(dmsKey, true) },   // DMS's own lock-screen setting follows, as asked
            op === "finger-add" ? t("Touch the reader, lift, and touch again until it's done.")
            : op === "key-add" ? t("Touch your security key when it blinks.") : "")
    }

    // ---- the firewall (its own helper, through pkexec) ---------------------------------------
    readonly property string helper: Quickshell.env("ONI_FIREWALL_CMD") || "/usr/libexec/oni-blue/firewall"

    // ---- what's there: firewall list, ss, ip --------------------------------------------
    property var st: ({})               // {state: on|firewalld|off|error, other, rules: [{id, name, ports, proto, on, icon, about}]}
    property var listening: []          // [{proto, port, local, prog}]
    property var addrs: []              // ["192.168.1.23"]
    property string host: ""
    readonly property bool isOn: st.state === "on"

    // Each is read every 3 s; only a change replaces the lists, so the rows (and an open
    // editor with what you typed) aren't rebuilt for nothing
    Process {
        id: listProc
        property string last: ""
        command: [root.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === listProc.last && root.st.state) return
                listProc.last = text
                try { root.st = JSON.parse(text) } catch (e) { root.st = { state: "error" } }
            }
        }
    }
    Process {
        id: ssProc
        property string last: ""
        command: ["ss", "-Htulnp"]
        stdout: StdioCollector {
            onStreamFinished: { if (text === ssProc.last) return; ssProc.last = text; root.listening = root.parseSs(text) }
        }
    }
    Process {
        id: addrProc
        command: ["sh", "-c", "cat /proc/sys/kernel/hostname; ip -j -4 addr show scope global"]
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n")
                root.host = text.slice(0, nl).trim()
                let got = []
                try {
                    // Bridges of VMs and containers aren't your network
                    got = JSON.parse(text.slice(nl + 1)).filter(i => !/^(virbr|podman|docker|br-|cni|veth|lo)/.test(i.ifname))
                        .reduce((all, i) => all.concat((i.addr_info || []).map(a => a.local)), [])
                } catch (e) {}
                // Only new addresses replace the chips, so a selected one stays selected (ip's
                // text changes every time: its lifetimes count down)
                if (got.join() !== root.addrs.join()) root.addrs = got
            }
        }
    }
    function refresh() {
        if (!listProc.running) listProc.running = true
        if (!ssProc.running) ssProc.running = true
        if (!addrProc.running) addrProc.running = true
    }
    // Looks again while the window has focus, so a server you just started shows up (at once
    // when you come back to it); nothing runs while it's behind or on another workspace
    Timer { interval: 3000; repeat: true; triggeredOnStart: true; running: bg.Window.active && root.view === "firewall" && !change.running; onTriggered: root.refresh() }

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

    // ---- rules: each a name, ports, TCP/UDP/both, on or off (/etc/oni-blue/firewall-rules.json,
    // written by the helper). On opens its ports, off closes them, on wins where two overlap;
    // ports no rule names keep the default: 1025-65535 open, 1-1024 closed.
    readonly property var rules: st.rules || []
    // Like the helper's iv: a range nft can't take (a typo in a hand-edited file) counts for nothing
    function ivs(ports) {
        return String(ports).split(",").map(s => /^\s*(\d+)\s*(?:-\s*(\d+))?\s*$/.exec(s)).filter(m => m).map(m => [+m[1], +(m[2] || m[1])])
            .filter(v => v[0] >= 1 && v[0] <= v[1] && v[1] <= 65535)
    }
    function covers(r, port, p) { return (r.proto === p || r.proto === "both") && ivs(r.ports).some(v => port >= v[0] && port <= v[1]) }
    function portOpen(port, p) {
        if (rules.some(r => r.on && covers(r, port, p))) return true
        if (rules.some(r => !r.on && covers(r, port, p))) return false
        return port >= 1025
    }
    function specOpen(spec) {
        const m = /^(\d+)(?:-(\d+))?\/(tcp|udp)$/.exec(spec)
        return !!m && portOpen(+m[1], m[3]) && portOpen(+(m[2] || m[1]), m[3])
    }
    // A listening port's name: the rule that decides it, else the program on it now
    function nameOf(spec) {
        const m = /^(\d+)\/(tcp|udp)$/.exec(spec)
        const r = m && (rules.find(x => x.on && covers(x, +m[1], m[2])) || rules.find(x => covers(x, +m[1], m[2])))
        if (r) return t(r.name)
        const l = listening.find(x => x.spec === spec)
        return l && l.prog ? l.prog : ""
    }
    function protoText(p) { return p === "both" ? t("TCP and UDP") : p.toUpperCase() }
    // "22", "80, 443" or "1714-1764", each 1-65535, low to high; "" when it isn't one
    function normPorts(text) {
        const parts = String(text).split(",").map(s => s.trim()).filter(s => s)
        const out = []
        for (const s of parts) {
            const m = /^(\d{1,5})\s*(?:-\s*(\d{1,5}))?$/.exec(s)
            if (!m) return ""
            const a = +m[1], b = +(m[2] || m[1])
            if (a < 1 || b > 65535 || a > b) return ""
            out.push(a === b ? String(a) : a + "-" + b)
        }
        return out.join(", ")
    }

    // ---- changes: pkexec, so DMS's password prompt asks ------------------------------------
    // What happened shows in the note at the bottom, so it's seen wherever you've scrolled to
    property string editing: ""     // the rule being edited: its id, "new", or none
    function run(args, done, closeEditor) {
        if (change.running) return
        note = t("Type your password in the window that opened.")
        noteBad = false
        noteTimer.stop()
        change.done = done
        change.closeEditor = !!closeEditor
        change.command = ["pkexec", helper].concat(args)
        change.running = true
    }
    Process {
        id: change
        property string done: ""
        property bool closeEditor: false
        onExited: code => {
            // pkexec: 126 = the prompt was closed, 127 = not allowed
            root.say(code === 0 ? change.done : code === 126 ? root.t("Nothing changed.") : root.t("That didn't work. In a terminal, ujust firewall shows why."),
                     code !== 0 && code !== 126)
            if (code === 0 && change.closeEditor) root.editing = ""
            root.refresh()
        }
    }

    function ruleOn(r, v) {
        run(["rule-on", r.id, v ? "on" : "off"],
            (v ? t("%1 is on: other devices on your network can reach it.") : t("%1 is off: its ports are closed.")).arg(ltr(t(r.name))))
    }
    // From the editor: "" when it's saving, else the field that's wrong ("name" or "ports").
    // A default rule's name shows translated; saved unchanged, it stays as it was.
    function saveRule(r, name, portsText, proto) {
        const n = name.trim()
        const ports = normPorts(portsText)
        if (n === "" || n.length > 40 || /[\x00-\x1f\x7f]/.test(n)) return "name"
        if (ports === "") return "ports"
        run(["rule-save", r ? r.id : "new", r && n === t(r.name) ? r.name : n, ports, proto, !r || r.on ? "on" : "off"],
            t("Saved: %1.").arg(ltr(n)), true)
        return ""
    }
    function deleteRule(r) { run(["rule-delete", r.id], t("%1 is deleted.").arg(ltr(t(r.name))), true) }
    // Open or Close on a program that's listening: the rule that decides its port turns
    // over; with none, a new rule named after the program. On wins, so when two rules open
    // the port, turning one off wouldn't close it: say which ones instead.
    function listenSet(l, open) {
        const by = rules.filter(x => x.on !== open && covers(x, l.port, l.proto))
        const label = l.prog || t("Port %1").arg(l.port)
        if (!open && by.length > 1)
            say(t("Several rules open %1: %2. Turn them off to close it.").arg(ltr(label + " · " + l.spec))
                    .arg(by.map(x => ltr(t(x.name))).join(", ")), true)
        else if (by.length) ruleOn(by[0], open)
        else run(["rule-save", "new", label, String(l.port), l.proto, open ? "on" : "off"],
                 (open ? t("%1 is open to your network.") : t("%1 is closed.")).arg(ltr(label + " · " + l.spec)))
    }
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
        // Closed by the compositor (Super+Q): Quickshell can't refuse that, so while a change
        // runs the window comes straight back (false, then true: true alone doesn't show it again)
        onVisibleChanged: if (!visible) { if (root.busy) Qt.callLater(() => { win.visible = false; win.visible = true }); root.quit() }

        Rectangle {
            id: bg
            anchors.fill: parent
            color: root.surface
            focus: true
            LayoutMirroring.enabled: i18n.rtl
            LayoutMirroring.childrenInherit: true
            Keys.onEscapePressed: root.quit()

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
                                    // Without encryption no password opens the disk: the main account is then just an administrator
                                    text: root.disk.main && root.disk.encrypted ? root.t("Main account: your password opens the disk")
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
                        onCloseRequested: root.quit()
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
                                if (s.open) return root.t("PIN: on. It works now, until %1.").arg(new Date(s.until * 1000).toLocaleString(Qt.locale(i18n.locale), Locale.ShortFormat))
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
                            // A key unlocks the screen and sudo: the password first (fprintd asks it for a finger)
                            Field { id: keyPw; hint: root.t("Your password, to confirm it's you") }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Btn {
                                    kind: "primary"; icon: "key"; enabled: !root.busy
                                    text: root.au.key === "ready" ? root.t("Add another key") : root.t("Add a security key")
                                    onClicked: if (root.needed(keyPw)) root.authJob("key-add", root.t("Security key added. It unlocks the screen now."), "enableU2f", keyPw)
                                }
                                Btn {
                                    visible: root.au.key === "ready"
                                    icon: "delete"; text: root.t("Remove security keys"); enabled: !root.busy
                                    onClicked: if (root.needed(keyPw)) root.authJob("key-remove", root.t("Security keys removed."), "", keyPw)
                                }
                            }
                        }
                    }

                    // ── Auto-login: the main account only ──
                    Page {
                        key: "autologin"
                        title: root.t("Auto-login")
                        // Not encrypted: no disk password to talk about; the switch's own line warns the main account
                        intro: root.disk.encrypted === false
                            ? (root.disk.main ? "" : root.t("Only the main account (%1) can log in automatically.").arg(root.ltr(root.disk.mainName || "")))
                            : root.disk.main || root.disk.ok === undefined ? root.t("At start-up you type the disk password, then go straight to your desktop, like a phone after its PIN. The lock screen still asks for your password or PIN. Saved passwords (the keyring) open with the disk password too.")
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

                    // ── Saved passwords: the keyring, a password manager, SSH keys ──
                    Page {
                        key: "passwords"
                        title: root.t("Saved passwords")
                        intro: root.t("Apps like Claude and VS Code keep their sign-ins in the keyring. It opens with your login password when you log in, so they sign in by themselves.")
                        // ── Open, locked, or no keyring ──
                        Rectangle {
                            id: krHero
                            readonly property string s: root.kr.ok === false ? "error" : (root.kr.login || "")
                            readonly property string other: root.kr.service && root.kr.service !== "oo7-daemon" ? root.kr.service : ""
                            readonly property bool bad: s === "error" || (s === "none" && !other) || (s === "locked" && !root.kr.autologin)
                            readonly property color inkHere: bad ? root.inkOnErrContainer : root.inkOnPrimaryContainer
                            visible: s !== ""
                            Layout.fillWidth: true
                            implicitHeight: krHead.implicitHeight + 40
                            radius: 24
                            color: bad ? root.errContainer : root.primaryContainer
                            RowLayout {
                                id: krHead
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 20 }
                                spacing: 16
                                Text {
                                    visible: root.hasIcons
                                    text: krHero.s === "open" || krHero.other ? "lock_open" : krHero.s === "locked" ? "lock" : "key_off"
                                    font.family: root.icons; font.pixelSize: 44; color: krHero.inkHere
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                        text: krHero.other ? root.t("%1 keeps your saved passwords").arg(root.ltr(krHero.other))
                                            : ({ open: root.t("Your saved passwords are open"), locked: root.t("Your saved passwords are locked"),
                                                 none: root.t("The keyring isn't running"), error: root.t("The keyring's state couldn't be read.") })[krHero.s] || ""
                                        font.family: root.font; font.pixelSize: 22; font.weight: Font.DemiBold; color: krHero.inkHere
                                    }
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                        visible: text !== ""
                                        text: krHero.other ? root.t("Apps ask it for their sign-ins instead of the keyring.")
                                            : krHero.s === "open" ? root.t("They opened with your login password. When you change it on the Password page, or with passwd in a terminal, they follow.")
                                            : krHero.s === "locked" && root.kr.autologin ? root.t("Auto-login skips your password, so they stay locked until you type it: below, or when an app asks.")
                                            : krHero.s === "locked" ? root.t("They didn't open with your login password, so apps like Claude ask for an older one. That happens when your password changed somewhere they couldn't follow. Fix it below.")
                                            : krHero.s === "none" ? root.t("Apps can't save sign-ins until it runs. Log out and back in.") : ""
                                        font.family: root.font; font.pixelSize: 14; color: krHero.inkHere; opacity: 0.9
                                    }
                                }
                            }
                        }
                        // With auto-login, nobody typed the password at start-up
                        Card {
                            visible: root.kr.login === "locked" && !!root.kr.autologin
                            title: root.t("Open them")
                            Field { id: krPw; hint: root.t("Your login password"); onAccepted: root.krUnlock() }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Btn { kind: "primary"; icon: "lock_open"; text: root.t("Open"); enabled: !root.busy; onClicked: root.krUnlock() }
                                Btn { visible: !root.krFix; icon: "help"; text: root.t("They open with an older password"); onClicked: root.krFix = true }
                            }
                        }
                        // They open with an older password: move them to the login password, or start over
                        Card {
                            visible: root.kr.login === "locked" && (!root.kr.autologin || root.krFix)
                            title: root.t("Make them open with your login password")
                            note: root.t("Type the older password they open with, then your login password. From then on they open when you log in.")
                            Field { id: krOld; hint: root.t("The older password") }
                            Field { id: krNow; hint: root.t("Your login password"); onAccepted: root.krRepair() }
                            Btn { kind: "primary"; icon: "build"; text: root.t("Fix it"); enabled: !root.busy; onClicked: root.krRepair() }
                            Text {
                                Layout.fillWidth: true; Layout.topMargin: 8; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                text: root.t("Don't know the older password?")
                                font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.ink
                            }
                            Text {
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                text: root.krSure ? root.t("Sure? The sign-ins saved in the old keyring stay in a file, but nobody can read them without the older password.")
                                    : root.t("Start over: a new, empty keyring opens with your login password (type it above). Apps ask you to sign in again, once. The old one is kept aside, never deleted.")
                                font.family: root.font; font.pixelSize: 13; color: root.krSure ? root.err : root.dim
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Btn {
                                    icon: "restart_alt"; enabled: !root.busy
                                    text: root.krSure ? root.t("Yes, start over") : root.t("Start over")
                                    onClicked: root.krSure ? root.krStartOver() : root.krSure = true
                                }
                                Btn { visible: root.krSure; text: root.t("Cancel"); onClicked: root.krSure = false }
                            }
                        }
                        Card {
                            title: root.t("Password manager")
                            note: root.t("For the passwords you use on websites. Each one has a browser extension: add it to your browser too.")
                            Repeater {
                                model: root.managers
                                Row2 {
                                    id: mr
                                    required property var modelData
                                    readonly property bool here: !!root.mgr(modelData.id).here
                                    readonly property bool sandboxed: modelData.id === "1password" && root.opFlatpak
                                    icon: "password"
                                    faded: !here
                                    label: modelData.name
                                    detail: sandboxed ? root.t("From Flathub, where its SSH agent and command line can't reach other apps. Switch to 1Password's own package: your vaults stay in your account.")
                                        : here ? root.t("Installed") : modelData.about
                                    RowLayout {
                                        spacing: 8
                                        Btn {
                                            visible: mr.sandboxed
                                            small: true; icon: "swap_horiz"; text: root.t("Switch")
                                            enabled: !root.busy
                                            onClicked: root.mgrGet(mr.modelData)
                                        }
                                        Btn {
                                            small: true
                                            icon: mr.here ? "open_in_new" : "download"
                                            text: mr.here ? root.t("Open") : root.t("Install")
                                            enabled: !root.busy && root.kr.managers !== undefined
                                            onClicked: mr.here ? root.mgrOpen(mr.modelData) : root.mgrGet(mr.modelData)
                                        }
                                    }
                                }
                            }
                        }
                        Card {
                            title: root.t("Other password managers")
                            note: root.t("These work in your browser, through their extension. Get it from their website.")
                            Repeater {
                                model: root.otherManagers
                                Row2 {
                                    id: om
                                    required property var modelData
                                    icon: "password"
                                    label: modelData.name
                                    detail: modelData.app ? root.t("Browser extension, and a Linux app on its website.") : root.t("Works through its browser extension.")
                                    Btn { small: true; icon: "open_in_new"; text: root.t("Get it"); onClicked: Quickshell.execDetached(["xdg-open", om.modelData.url]) }
                                }
                            }
                        }
                        Card {
                            title: root.t("For apps and AI agents")
                            note: root.t("Apps and AI agents read passwords with these commands, so you don't paste them.")
                            Repeater {
                                model: root.cliRows
                                Row2 {
                                    id: cr
                                    required property var modelData
                                    readonly property bool ready: root.cliReady(modelData)
                                    icon: "terminal"
                                    faded: !ready
                                    label: modelData.cmds.join(" · ")
                                    detail: modelData.who
                                    RowLayout {
                                        Text {
                                            visible: cr.ready
                                            text: root.t("Ready")
                                            font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: root.primary
                                        }
                                        Btn {
                                            visible: !cr.ready && !!cr.modelData.get
                                            small: true; icon: "download"; text: root.t("Install")
                                            enabled: !root.busy && root.kr.managers !== undefined
                                            onClicked: root.cliGet(cr.modelData)
                                        }
                                    }
                                }
                            }
                            Hint { text: root.t("Agents can hand a secret to a command without showing it: op run, pass-cli run, gopass env.") }
                        }
                        Card {
                            title: root.t("SSH keys")
                            note: root.t("Which app hands your keys to ssh and git.")
                            Seg {
                                visible: root.sshOpts.length > 1
                                model: root.sshOpts.map(o => o.name)
                                current: root.sshOpts.findIndex(o => o.id === (root.kr.ssh || "keyring"))
                                onPicked: i => {
                                    const o = root.sshOpts[i]
                                    if (o.id !== root.kr.ssh && !root.busy)
                                        root.job([root.pwTool, "ssh-agent", o.id], "", root.t("SSH keys: %1. New terminals use it; apps already open keep the old one until you log out.").arg(o.name))
                                }
                            }
                            // What answers ssh right now (passwords: ssh_state): ok, closed (the
                            // app isn't running), off (its agent is off) or sandbox (1Password
                            // from Flathub). "1Password says it's set up" isn't enough: ssh must reach it.
                            Text {
                                id: sshSays
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                                readonly property string ssh: root.kr.ssh || "keyring"
                                readonly property string agentSt: (root.kr.sshState || {})[ssh] || ((root.kr.sshReady || {})[ssh] ? "ok" : "off")
                                readonly property bool ready: ssh === "keyring" || agentSt === "ok"
                                text: ssh === "1password" ? (
                                        agentSt === "ok" ? root.t("1Password hands out the keys in your vaults.")
                                        : agentSt === "sandbox" ? root.t("ssh and git can't reach 1Password's agent. This 1Password is from Flathub, which keeps its agent inside its sandbox, even when 1Password says it's set up. Switch to 1Password's own package to use it.")
                                        : agentSt === "closed" ? root.t("1Password isn't running, so ssh and git get no keys. Open 1Password: its agent answers while it runs.")
                                        : root.t("ssh and git can't reach 1Password's agent: it's off. In 1Password, Settings → Developer → Use the SSH agent."))
                                    : ssh === "bitwarden" ? (
                                        agentSt === "ok" ? root.t("Bitwarden hands out the keys in your vault.")
                                        : agentSt === "closed" ? root.t("Bitwarden isn't running, so ssh and git get no keys. Open Bitwarden: its agent answers while it runs.")
                                        : root.t("ssh and git can't reach Bitwarden's agent: it's off. In Bitwarden, Settings → Enable SSH agent."))
                                    : root.t("The keyring hands out the keys in ~/.ssh. A key with a passphrase asks for it the first time.")
                                    + (root.sshOpts.length > 1 ? "" : " " + root.t("With 1Password or Bitwarden installed, you can pick it here instead."))
                                font.family: root.font; font.pixelSize: 13; color: ready ? root.dim : root.err
                            }
                            Flow {
                                visible: !sshSays.ready
                                Layout.fillWidth: true
                                spacing: 8
                                Btn {
                                    visible: sshSays.agentSt === "sandbox"
                                    kind: "primary"; icon: "swap_horiz"; text: root.t("Switch to 1Password's package")
                                    enabled: !root.busy
                                    onClicked: root.mgrGet(root.managers.find(m => m.id === "1password"))
                                }
                                Btn {
                                    visible: sshSays.agentSt === "closed"
                                    icon: "open_in_new"; text: root.t("Open %1").arg(sshSays.ssh === "1password" ? "1Password" : "Bitwarden")
                                    onClicked: root.mgrOpen({ id: sshSays.ssh })
                                }
                                Btn {
                                    icon: "refresh"; text: root.t("Check again")
                                    enabled: !krProc.running
                                    onClicked: krProc.running = true
                                }
                            }
                        }
                        Hint { text: root.t("In a terminal: ujust passwords.") }
                    }

                    // ── Accounts: admins ──
                    Page {
                        key: "accounts"
                        title: root.t("Accounts")
                        intro: root.disk.encrypted === false ? root.t("Everyone has their own password and files.")
                            : root.t("Everyone has their own password, PIN and files. Only the main account's password opens the disk.")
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
                                        detail: [acct.isMe ? root.t("You") : "", acct.isMain && root.disk.encrypted ? root.t("Main account: opens the disk") : "",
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
                            note: root.disk.encrypted === false ? root.t("Adding and removing accounts, and choosing who's an administrator, is in DMS Settings → Users.")
                                : root.t("Adding and removing accounts, and choosing who's an administrator, is in DMS Settings → Users. New accounts never open the disk.")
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
                                    text: ({ on: root.t("Your rules below decide which ports other computers on your network can reach. Ports no rule names follow Fedora Workstation: 1025 to 65535 open, for games and apps you run, and 1 to 1024 closed. Your own connections out are never blocked."),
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

                    // ── Rules: name, ports, TCP/UDP, on or off; edit, delete, add ──
                    Card {
                        title: root.t("Rules")
                        note: root.t("On: other devices on your network can reach the rule's ports. Off: they're closed.")
                        enabled: root.isOn && !change.running
                        Repeater {
                            model: root.rules
                            ColumnLayout {
                                id: rr
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 0
                                Row2 {
                                    visible: root.editing !== rr.modelData.id
                                    icon: rr.modelData.icon || "lan"
                                    faded: !rr.modelData.on
                                    label: root.t(rr.modelData.name)
                                    detail: (rr.modelData.about ? root.t(rr.modelData.about) + "  ·  " : "")
                                        + root.ltr(rr.modelData.ports) + "  ·  " + root.protoText(rr.modelData.proto)
                                    Row {
                                        spacing: 10
                                        Btn {
                                            anchors.verticalCenter: parent.verticalCenter
                                            small: true
                                            icon: "edit"
                                            text: root.t("Edit")
                                            onClicked: root.editing = rr.modelData.id
                                        }
                                        Switch {
                                            anchors.verticalCenter: parent.verticalCenter
                                            on: rr.modelData.on
                                            name: root.t(rr.modelData.name)
                                            onToggled: v => root.ruleOn(rr.modelData, v)
                                        }
                                    }
                                }
                                Loader {
                                    Layout.fillWidth: true
                                    active: root.editing === rr.modelData.id
                                    visible: active
                                    sourceComponent: RuleEditor { rule: rr.modelData }
                                }
                            }
                        }
                        Loader {
                            Layout.fillWidth: true
                            active: root.editing === "new"
                            visible: active
                            sourceComponent: RuleEditor { rule: null }
                        }
                        Btn {
                            visible: root.editing !== "new"
                            icon: "add"
                            text: root.t("Add a rule")
                            onClicked: root.editing = "new"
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
                                    onClicked: root.listenSet(lr.modelData, !lr.open)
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
                                text: change.running ? "lock" : root.busy ? "hourglass_top" : root.noteBad ? "error" : "check_circle"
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
        // testing: ONI_SECURITY_SCROLL=<px> starts the page scrolled down, for pictures of its lower cards
        onContentHeightChanged: {
            const s = Number(Quickshell.env("ONI_SECURITY_SCROLL") || 0)
            if (s > 0) contentY = Math.max(0, Math.min(contentHeight - height, s))
        }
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

    // A firewall rule's editor, in place of its row; rule: null makes a new one
    component RuleEditor: Rectangle {
        id: ed
        property var rule: null
        property int proto: !rule ? 2 : rule.proto === "tcp" ? 0 : rule.proto === "udp" ? 1 : 2
        property string wrong: ""       // "name" or "ports" after a Save that didn't go
        property bool sure: false       // Delete asks twice
        // Ports above 1024 are open when no rule names them, so an off rule there is what keeps
        // them closed: the helper won't delete it (deleting would open them)
        readonly property bool keeps: !!rule && !rule.on && root.ivs(rule.ports).some(v => v[1] > 1024)
        Layout.fillWidth: true
        implicitHeight: eb.implicitHeight + 32
        radius: 18
        color: "transparent"
        border.width: 1; border.color: root.outline
        function save() {
            wrong = root.saveRule(rule, nameF.text, portsF.text, ["tcp", "udp", "both"][proto])
            nameF.error = wrong === "name"
            portsF.error = wrong === "ports"
            if (wrong === "name") nameF.focusIt()
            else if (wrong === "ports") portsF.focusIt()
        }
        Component.onCompleted: {
            nameF.text = rule ? root.t(rule.name) : ""
            portsF.text = rule ? rule.ports : ""
            nameF.focusIt()
        }
        ColumnLayout {
            id: eb
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
            spacing: 8
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft
                text: ed.rule ? root.t("Edit rule") : root.t("New rule")
                font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.ink
            }
            Hint { text: root.t("Name") }
            Field { id: nameF; secret: false; hint: root.t("Like Minecraft server"); onAccepted: ed.save() }
            Hint { text: root.t("Ports"); Layout.topMargin: 4 }
            Field { id: portsF; secret: false; hint: root.t("Like 25565, 6000-6010 or 80, 443"); onAccepted: ed.save() }
            Hint { text: root.t("Protocol. Not sure? Pick TCP and UDP."); Layout.topMargin: 4 }
            Seg { model: ["TCP", "UDP", root.t("TCP and UDP")]; current: ed.proto; onPicked: i => ed.proto = i }
            Text {
                visible: ed.wrong !== ""
                Layout.fillWidth: true; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignLeft
                text: ed.wrong === "name" ? root.t("Give the rule a name, up to 40 characters.")
                    : root.t("Ports: a number from 1 to 65535, a range like 6000-6010, or several with commas.")
                font.family: root.font; font.pixelSize: 13; color: root.err
            }
            Hint {
                visible: ed.keeps
                text: root.t("This rule can't be deleted: without it, its ports above 1024 would be open to your network. Off keeps them closed.")
            }
            RowLayout {
                Layout.fillWidth: true; Layout.topMargin: 8
                spacing: 8
                Btn { kind: "primary"; icon: "check"; text: root.t("Save"); onClicked: ed.save() }
                Btn { text: root.t("Cancel"); onClicked: root.editing = "" }
                Item { Layout.fillWidth: true }
                Btn {
                    visible: !!ed.rule && !ed.keeps
                    icon: "delete"
                    text: ed.sure ? root.t("Yes, delete it") : root.t("Delete")
                    onClicked: ed.sure ? root.deleteRule(ed.rule) : ed.sure = true
                }
            }
        }
    }
}
