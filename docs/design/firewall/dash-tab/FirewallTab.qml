import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash

// Firewall: a dash tab (also "Firewall" in the launcher). Shows whether the firewall is
// on, lets apps and ports be opened or closed, and turns it on or off. Reading runs
// `/usr/libexec/oni-blue/firewall list` as you; every change runs the same helper
// through pkexec, so DMS's own password prompt asks (polkit action
// com.onitsoga.oniblue.firewall). No rules of its own: the helper writes local.nft.
// Nothing runs while the tab is closed. docs/MAINTAINING.md -> Firewall app.
DashTabComponent {
    id: root

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniFirewall", s);
    }

    readonly property string helper: "/usr/libexec/oni-blue/firewall"
    property var st: ({})               // firewall list: state, other, changes
    property string message: ""
    property bool bad: false
    readonly property bool busy: change.running
    readonly property bool isOn: st.state === "on"
    property string proto: "tcp"

    // Apps people open ports for. Names are product names; specs as the helper takes them.
    readonly property var apps: [
        { name: "SSH", what: t("Log in from another computer. The SSH server must be on too."), specs: ["22/tcp"] },
        { name: "LocalSend", what: t("Send files to phones and computers nearby"), specs: ["53317/tcp", "53317/udp"] },
        { name: "KDE Connect", what: t("Link your phone to this computer"), specs: ["1714-1764/tcp", "1714-1764/udp"] },
        { name: "Syncthing", what: t("Keep folders the same on your devices"), specs: ["22000/tcp", "22000/udp", "21027/udp"] },
        { name: "Minecraft", what: t("Host a Minecraft world (Java Edition)"), specs: ["25565/tcp"] },
        { name: "Steam", what: t("Remote Play and game transfers between your computers"), specs: ["27031-27036/udp", "27036/tcp", "27037/tcp"] },
        { name: t("Web server"), what: t("Show a website from this computer"), specs: ["80/tcp", "443/tcp"] }
    ]

    implicitHeight: Math.max(DashMetrics.tabMinHeight, column.implicitHeight + Theme.spacingL * 2)

    onLiveChanged: {
        if (live)
            refresh();
        else
            message = "";
    }
    Component.onCompleted: refresh()

    function refresh() {
        listProc.running = true;
    }

    // ── Ports: the default (1025-65535 open), then your lines in local.nft, in order ──

    function range(spec) {
        const m = /^(\d+)(?:-(\d+))?\/(tcp|udp)$/.exec(spec);
        return m ? { a: +m[1], b: +(m[2] || m[1]), p: m[3] } : null;
    }

    function portOpen(port, p) {
        let open = port >= 1025;
        for (const c of st.changes || []) {
            const r = range(c.spec);
            if (r && r.p === p && port >= r.a && port <= r.b)
                open = c.open;
        }
        return open;
    }

    function specOpen(spec) {
        const r = range(spec);
        return !!r && portOpen(r.a, r.p) && portOpen(r.b, r.p);
    }

    function appOf(spec) {
        return apps.find(a => a.specs.includes(spec)) || null;
    }

    // ── Changes: pkexec, so DMS's password prompt asks ──

    function run(args, done) {
        if (change.running)
            return;
        // DMS's password window opens under the dash: close it, and come back to the result
        PopoutService.closeDankDash();
        message = "";
        change.done = done;
        change.command = ["pkexec", helper].concat(args);
        change.running = true;
    }

    function setApp(app, open) {
        run([open ? "open" : "close"].concat(app.specs), (open ? t("%1 is open to your network.") : t("%1 is closed.")).arg(app.name));
    }

    function setPort(open) {
        const m = /^(\d{1,5})(?:-(\d{1,5}))?$/.exec(portField.text.trim());
        const a = m ? +m[1] : 0, b = m ? +(m[2] || m[1]) : 0;
        if (!m || a < 1 || b > 65535 || a > b) {
            portField.isError = true;
            portField.shake();
            bad = true;
            message = t("Type a port from 1 to 65535, or a range like 6000-6010.");
            return;
        }
        const port = m[2] ? a + "-" + b : String(a);
        const specs = proto === "both" ? [port + "/tcp", port + "/udp"] : [port + "/" + proto];
        run([open ? "open" : "close"].concat(specs), (open ? t("%1 is open to your network.") : t("%1 is closed.")).arg(specs.join(", ")));
    }

    Process {
        id: listProc
        command: [root.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.st = JSON.parse(text);
                } catch (e) {
                    root.st = { state: "error" };
                }
            }
        }
    }

    Process {
        id: change
        property string done: ""
        onExited: code => {
            // pkexec: 126 = the prompt was closed, 127 = not allowed
            root.bad = code !== 0 && code !== 126;
            root.message = code === 0 ? done : (code === 126 ? root.t("Nothing changed.") : root.t("That didn't work. In a terminal, ujust firewall shows why."));
            if (code === 0)
                portField.text = "";
            root.refresh();
            Quickshell.execDetached(["dms", "ipc", "call", "dash", "open", "plugin_oniFirewall"]);
        }
    }

    // ── Pieces ──

    component Card: Rectangle {
        default property alias content: inner.data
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
            Column {
                width: parent.width
                spacing: Theme.spacingXS
                StyledText {
                    text: root.t("Firewall")
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeXXLarge
                    font.weight: 600
                }
                Note {
                    text: root.t("It decides which other computers on your network may connect to this one. Your own connections out are never blocked.")
                    font.pixelSize: Theme.fontSizeMedium
                }
            }

            // ── What just happened ──
            Rectangle {
                width: parent.width
                visible: root.message !== ""
                height: visible ? messageText.implicitHeight + Theme.spacingM * 2 : 0
                radius: Theme.cornerRadiusL
                color: root.bad ? Theme.errorContainer : Theme.primaryContainer
                StyledText {
                    id: messageText
                    x: Theme.spacingL
                    width: parent.width - Theme.spacingL * 2
                    anchors.verticalCenter: parent.verticalCenter
                    wrapMode: Text.WordWrap
                    text: root.message
                    color: root.bad ? Theme.surfaceText : Theme.onPrimaryContainer
                    font.pixelSize: Theme.fontSizeMedium
                }
            }

            // ── On or off ──
            Card {
                Item {
                    width: parent.width
                    height: Math.max(stateText.implicitHeight, stateButton.height)

                    DIcon {
                        id: stateIcon
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.st.state === "off" ? "gpp_bad" : "verified_user"
                        size: 32
                        color: root.st.state === "off" ? Theme.error : Theme.primary
                    }
                    Column {
                        id: stateText
                        anchors.left: stateIcon.right
                        anchors.leftMargin: Theme.spacingM
                        anchors.right: stateButton.left
                        anchors.rightMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Heading {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: ({
                                    on: root.t("The firewall is on"),
                                    firewalld: root.t("firewalld is in charge"),
                                    off: root.t("The firewall is off"),
                                    error: root.t("The firewall's state couldn't be read.")
                                })[root.st.state] || ""
                        }
                        Note {
                            text: ({
                                    on: root.t("Like Fedora Workstation: ports 1025 to 65535 are open to your network, for games, file sharing and apps you run. Ports 1 to 1024 are closed, SSH (22) among them."),
                                    firewalld: root.t("You switched to Fedora's firewalld. Change it with firewall-cmd, or go back to Oni Blue's firewall."),
                                    off: root.t("Every port is open to everyone on your network. It stays off until you turn it on.")
                                })[root.st.state] || ""
                        }
                    }
                    DButton {
                        id: stateButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.st.state === "on" || root.st.state === "off" || root.st.state === "firewalld"
                        variant: root.isOn ? "tonal" : "filled"
                        text: root.isOn ? root.t("Turn off") : (root.st.state === "off" ? root.t("Turn on") : root.t("Use Oni Blue's firewall"))
                        enabled: !root.busy
                        onClicked: root.isOn ? root.run(["off"], root.t("The firewall is off.")) : root.run(["use-oni"], root.t("The firewall is on."))
                    }
                }
                Note {
                    visible: !!root.st.other
                    text: root.t("You also have rules of your own in /etc/oni-blue/firewall.d. This page leaves them as they are.")
                }
            }

            // ── Apps ──
            Card {
                enabled: root.isOn && !root.busy
                opacity: root.isOn ? 1 : 0.5
                Heading {
                    text: root.t("Apps")
                }
                Note {
                    text: root.t("On: other computers on your network can reach the app here.")
                }
                Repeater {
                    model: root.apps
                    DToggle {
                        required property var modelData
                        width: parent.width
                        text: modelData.name
                        description: modelData.what + "  ·  " + modelData.specs.join(", ")
                        checked: modelData.specs.every(s => root.specOpen(s))
                        onToggled: open => root.setApp(modelData, open)
                    }
                }
            }

            // ── Any port ──
            Card {
                enabled: root.isOn && !root.busy
                opacity: root.isOn ? 1 : 0.5
                Heading {
                    text: root.t("Ports")
                }
                Row {
                    width: parent.width
                    spacing: Theme.spacingS
                    DTextField {
                        id: portField
                        width: parent.width - protoGroup.width - parent.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        placeholderText: root.t("Port, like 8080 or 6000-6010")
                        onTextEdited: isError = false
                        onAccepted: root.setPort(true)
                    }
                    DButtonGroup {
                        id: protoGroup
                        anchors.verticalCenter: parent.verticalCenter
                        arrowKeysSelect: false
                        model: ["TCP", "UDP", root.t("Both")]
                        currentIndex: ["tcp", "udp", "both"].indexOf(root.proto)
                        onSelectionChanged: (index, selected) => {
                            if (selected)
                                root.proto = ["tcp", "udp", "both"][index];
                        }
                    }
                }
                Row {
                    spacing: Theme.spacingS
                    DButton {
                        text: root.t("Open")
                        iconName: "lock_open"
                        onClicked: root.setPort(true)
                    }
                    DButton {
                        text: root.t("Close")
                        iconName: "lock"
                        variant: "tonal"
                        onClicked: root.setPort(false)
                    }
                }
                Note {
                    text: (root.st.changes || []).length === 0 ? root.t("You haven't changed any port. The default above is in use.") : root.t("Your changes. Reset puts a port back to the default.")
                }
                Repeater {
                    model: root.st.changes || []
                    Item {
                        id: changeRow
                        required property var modelData
                        readonly property var app: root.appOf(modelData.spec)
                        width: parent.width
                        height: Math.max(changeText.implicitHeight, resetButton.height)

                        DIcon {
                            id: changeIcon
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            name: changeRow.modelData.open ? "lock_open" : "lock"
                            size: 20
                            color: changeRow.modelData.open ? Theme.primary : Theme.surfaceTextMedium
                        }
                        StyledText {
                            id: changeText
                            anchors.left: changeIcon.right
                            anchors.leftMargin: Theme.spacingM
                            anchors.right: resetButton.left
                            anchors.rightMargin: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: (changeRow.app ? changeRow.app.name + "  ·  " : "") + changeRow.modelData.spec + "  ·  " + (changeRow.modelData.open ? root.t("Open to your network") : root.t("Closed"))
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeMedium
                        }
                        DButton {
                            id: resetButton
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            variant: "outlined"
                            text: root.t("Reset")
                            // The opposite of your line drops it: the port is back to the default
                            onClicked: root.run([changeRow.modelData.open ? "close" : "open", changeRow.modelData.spec], root.t("%1 is back to the default.").arg(changeRow.modelData.spec))
                        }
                    }
                }
            }

            Note {
                text: root.t("Changes ask for your password and stay after restarts and updates. In a terminal: ujust firewall.")
            }
        }
    }
}
