// Oni Blue: Firewall. See and change who on your network may connect to this computer.
// Opened by /usr/libexec/oni-blue/firewall-app (one window). A normal window, so it can
// sit next to the app you're testing; it looks again every few seconds while it's open
// and runs nothing once it's closed.
// Reading needs no root: `/usr/libexec/oni-blue/firewall list` (on/off and your changes),
// `ss` (what's listening) and `ip` (this computer's address). Every change runs the same
// helper through pkexec, so DMS's own password prompt asks (polkit action
// com.onitsoga.oniblue.firewall); this window never has a password field.
// Colors and fonts come from DMS (~/.cache/dms). docs/MAINTAINING.md → Firewall app.
//
// Testing: ONI_FIREWALL_CMD swaps the helper, ONI_FIREWALL_SHOT=<png> saves a picture of
// the window and quits (ONI_FIREWALL_SHOT_DELAY, ms; ONI_FIREWALL_SHOT_FULL=1: the whole page).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    OniI18n { id: i18n }
    function t(s) { return i18n.tr(s) }
    // Port specs and addresses stay left to right inside right-to-left text
    function ltr(s) { return "\u2066" + s + "\u2069" }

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
    Component.onCompleted: refresh()
    // Looks again while open, so a server you just started shows up
    Timer { interval: 3000; repeat: true; running: win.visible && !change.running; onTriggered: root.refresh() }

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

    // ---- the window ------------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: "Firewall"
        implicitWidth: 720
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
                z: 1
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
                id: flick
                anchors { fill: parent; topMargin: 52 }
                contentWidth: width
                contentHeight: page.implicitHeight + 24
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: page
                    x: (parent.width - width) / 2
                    y: 0
                    width: Math.min(flick.width - 40, 760)
                    spacing: 16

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
                                             firewalld: root.t("You switched to Fedora's firewalld. Change it with firewall-cmd, or go back to Oni Blue's firewall."),
                                             off: root.t("Every port is open to everyone on your network. It stays off until you turn it on.") })[root.st.state] || ""
                                    font.family: root.font; font.pixelSize: 14; color: hero.inkHere; opacity: 0.9
                                }
                            }
                            Btn {
                                Layout.columnSpan: win.width < 560 ? 2 : 1
                                visible: ["on", "off", "firewalld"].includes(root.st.state)
                                kind: root.isOn ? "plain" : "primary"
                                icon: root.isOn ? "power_settings_new" : "shield"
                                text: root.isOn ? root.t("Turn off") : root.st.state === "off" ? root.t("Turn on") : root.t("Use Oni Blue's firewall")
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
            }
        }
    }

    // ---- testing: ONI_FIREWALL_SHOT=/path.png saves a picture of the window, then quits
    Timer {
        running: (Quickshell.env("ONI_FIREWALL_SHOT") || "") !== ""
        interval: Number(Quickshell.env("ONI_FIREWALL_SHOT_DELAY") || 2500)
        onTriggered: (Quickshell.env("ONI_FIREWALL_SHOT_FULL") ? page : bg).grabToImage(r => { r.saveToFile(Quickshell.env("ONI_FIREWALL_SHOT")); Qt.quit() })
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
