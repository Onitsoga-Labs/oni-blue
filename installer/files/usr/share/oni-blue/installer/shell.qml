// Oni Blue installer. Runs full screen in the live session (oni-installer.service)
// and drives /usr/libexec/oni-blue/oni-install (as root, through sudo -n).
//
// Screens: Welcome (keyboard) -> Disk (+ encryption) -> Confirm erase ->
// Account (the copy already runs here) -> Installing -> Done.
// The copy starts the moment the erase is confirmed, so most of it happens while
// the person types their name and password.
// Brand colors only: night #0A1020, cream #F3ECE0, Onibi blue #4F8DF5.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property string backend: "/usr/libexec/oni-blue/oni-install"
    readonly property color night: "#0A1020"
    readonly property color panel: "#121A2E"
    readonly property color line: "#25314F"
    readonly property color cream: "#F3ECE0"
    readonly property color muted: "#A9B0C2"
    readonly property color blue: "#4F8DF5"
    readonly property color warn: "#F5B44F"
    readonly property string font: "Inter"

    // ---- state --------------------------------------------------------------
    property int page: 0            // 0 welcome, 1 disk, 2 confirm, 3 account, 4 installing, 5 done, 6 error
    property var disks: []
    property var disk: null
    property bool encrypt: true
    property string keymap: "us"
    property string fullName: ""
    property string userName: ""
    property bool userNameEdited: false
    property string password: ""
    property string password2: ""
    property bool showPassword: false
    property string hostName: ""
    property bool hostEdited: false
    property string timezone: "UTC"
    property string tzFilter: ""
    property var timezones: []
    property string copyState: "idle"   // idle, running, done, failed
    property string stepText: ""
    property var finishSteps: []
    property string errorText: ""
    property int started: 0             // seconds since the erase was confirmed
    property int elapsed: 0

    readonly property var keymaps: [
        { k: "us", t: "English (US)" }, { k: "gb", t: "English (UK)" }, { k: "de", t: "Deutsch" },
        { k: "fr", t: "Français" }, { k: "es", t: "Español" }, { k: "latam", t: "Español (Latinoamérica)" },
        { k: "it", t: "Italiano" }, { k: "pt", t: "Português" }, { k: "br", t: "Português (Brasil)" },
        { k: "ch", t: "Schweiz" }, { k: "nl", t: "Nederlands (US layout)" }, { k: "se", t: "Svenska" },
        { k: "no", t: "Norsk" }, { k: "dk", t: "Dansk" }, { k: "fi", t: "Suomi" },
        { k: "pl", t: "Polski" }, { k: "cz", t: "Čeština" }, { k: "jp", t: "日本語" }
    ]

    function human(bytes) {
        const gb = bytes / 1e9
        return gb >= 1000 ? (gb / 1000).toFixed(1) + " TB" : Math.round(gb) + " GB"
    }
    function slug(s) {
        return s.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
                .replace(/[^a-z0-9]+/g, "").slice(0, 24)
    }
    readonly property bool userOk: /^[a-z_][a-z0-9_-]{0,31}$/.test(userName)
    readonly property bool passOk: password.length >= 1 && password === password2
    readonly property bool accountOk: fullName.trim() !== "" && userOk && passOk
    function mmss(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

    function setKeymap(k) {
        keymap = k
        // Type in the chosen layout right away (the password too)
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ input = { kb_layout = \"" + k.split("-")[0] + "\" } })"])
    }

    // ---- backend ------------------------------------------------------------
    Process {
        id: listDisks
        command: ["sudo", "-n", root.backend, "disks"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { root.disks = JSON.parse(text) } catch (e) { root.disks = [] } } }
    }
    Process {
        id: listZones
        command: ["timedatectl", "list-timezones"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.timezones = text.split("\n").filter(z => z !== "") }
    }
    Process {
        id: startCopy
        command: ["sudo", "-n", root.backend, "start", root.disk ? root.disk.path : "/dev/null"].concat(root.encrypt ? ["--encrypt"] : [])
        stdout: SplitParser {
            onRead: l => {
                if (l.startsWith("STEP ")) root.stepText = l.split(" ").slice(2).join(" ")
                else if (l.startsWith("ERROR ")) root.errorText += l.slice(6) + "\n"
            }
        }
        onExited: code => {
            root.copyState = code === 0 ? "done" : "failed"
            if (code !== 0 && root.page !== 6) root.page = 6
        }
    }
    FileView { id: accountFile; path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/oni-account.json" }
    Process {
        id: finish
        command: ["sh", "-c", "sudo -n \"$0\" finish < \"$1\"; rc=$?; rm -f \"$1\"; exit $rc", root.backend, accountFile.path]
        stdout: SplitParser {
            onRead: l => {
                if (l.startsWith("STEP ")) {
                    const parts = l.split(" ")
                    root.finishSteps = root.finishSteps.concat([{ id: parts[1], t: parts.slice(2).join(" ") }])
                } else if (l.startsWith("ERROR ")) root.errorText += l.slice(6) + "\n"
            }
        }
        onExited: code => { root.page = code === 0 ? 5 : 6 }
    }
    function confirmErase() {
        copyState = "running"
        started = 0; elapsed = 0
        startCopy.running = true
        page = 3
    }
    function install() {
        accountFile.setText(JSON.stringify({
            username: userName, fullname: fullName.trim(), password: password,
            hostname: hostName || (userName + "-oni-blue"), timezone: timezone, keymap: keymap
        }))
        password = ""; password2 = ""
        page = 4
        finish.running = true
    }
    Timer { interval: 1000; repeat: true; running: root.copyState === "running" || root.page === 4; onTriggered: root.elapsed++ }

    // ---- window -------------------------------------------------------------
    PanelWindow {
        id: win
        anchors { top: true; bottom: true; left: true; right: true }
        color: root.night
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "oni-installer"

        // Soft glow behind the content (flat brand blue, very faint)
        Rectangle {
            width: parent.width * 0.9; height: width
            radius: width / 2
            x: parent.width * 0.55; y: -height * 0.55
            color: root.blue; opacity: 0.07
        }

        // Header: logo, name, steps
        RowLayout {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 36 }
            spacing: 14
            Image {
                source: "file:///usr/share/oni-blue/logo/oni-blue-mark-on-dark.svg"
                sourceSize.width: 40; sourceSize.height: 40
                Layout.preferredWidth: 40; Layout.preferredHeight: 40
            }
            Text { text: "Oni Blue"; color: root.cream; font.family: root.font; font.pixelSize: 22; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            Repeater {
                model: ["Welcome", "Disk", "Account", "Install"]
                delegate: RowLayout {
                    required property int index
                    required property string modelData
                    readonly property int stepOf: root.page <= 0 ? 0 : root.page <= 2 ? 1 : root.page === 3 ? 2 : 3
                    spacing: 8
                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: index < stepOf ? root.blue : "transparent"
                        border.color: index <= stepOf ? root.blue : root.line; border.width: 2
                        Text {
                            anchors.centerIn: parent
                            text: index < stepOf ? "✓" : (index + 1)
                            color: index < stepOf ? root.night : (index === stepOf ? root.cream : root.muted)
                            font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold
                        }
                    }
                    Text { text: modelData; color: index === stepOf ? root.cream : root.muted; font.family: root.font; font.pixelSize: 14 }
                    Rectangle { visible: index < 3; width: 28; height: 2; color: root.line }
                }
            }
        }

        // Pages
        Item {
            anchors { top: header.bottom; bottom: footer.top; left: parent.left; right: parent.right }
            Item {
                id: stage
                anchors.centerIn: parent
                width: Math.min(parent.width - 80, 760)
                height: Math.min(parent.height - 40, 620)

                // 0 — Welcome
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.page === 0
                    spacing: 18
                    Item { Layout.fillHeight: true }
                    Image {
                        Layout.alignment: Qt.AlignHCenter
                        source: "file:///usr/share/oni-blue/logo/oni-blue-mark-on-dark.svg"
                        sourceSize.width: 150; sourceSize.height: 150
                    }
                    Title { text: "Welcome to Oni Blue"; Layout.alignment: Qt.AlignHCenter }
                    Sub { text: "A calm, fast desktop that looks after itself. Installing takes a few minutes and needs no internet."; Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560 }
                    Item { height: 6 }
                    Label { text: "Keyboard"; Layout.alignment: Qt.AlignHCenter }
                    Flow {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 640
                        spacing: 8
                        Repeater {
                            model: root.keymaps
                            delegate: Chip { required property var modelData; text: modelData.t; on: root.keymap === modelData.k; onPicked: root.setKeymap(modelData.k) }
                        }
                    }
                    Field { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 360; placeholder: "Try your keyboard here" }
                    Item { Layout.fillHeight: true }
                }

                // 1 — Disk
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.page === 1
                    spacing: 16
                    Title { text: "Where should Oni Blue go?" }
                    Sub { text: "Pick the disk inside this computer. The USB stick you started from isn't listed." }
                    Repeater {
                        model: root.disks
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            height: 84; radius: 16
                            color: root.disk && root.disk.path === modelData.path ? Qt.rgba(0.31, 0.55, 0.96, 0.16) : root.panel
                            border.color: root.disk && root.disk.path === modelData.path ? root.blue : root.line
                            border.width: 2
                            RowLayout {
                                anchors { fill: parent; leftMargin: 22; rightMargin: 22 }
                                spacing: 18
                                Text { text: modelData.removable ? "⏏" : "▤"; color: root.blue; font.pixelSize: 30 }
                                ColumnLayout {
                                    spacing: 2
                                    Text { text: modelData.model; color: root.cream; font.family: root.font; font.pixelSize: 18; font.weight: Font.DemiBold }
                                    Text { text: root.human(modelData.size) + "  ·  " + modelData.path + (modelData.removable ? "  ·  external" : ""); color: root.muted; font.family: root.font; font.pixelSize: 14 }
                                }
                                Item { Layout.fillWidth: true }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.disk = modelData }
                        }
                    }
                    Text {
                        visible: root.disks.length === 0
                        text: listDisks.running ? "Looking for disks…" : "No disk of 30 GB or more was found."
                        color: root.muted; font.family: root.font; font.pixelSize: 16
                    }
                    Item { height: 4 }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16
                        Toggle { on: root.encrypt; onPicked: root.encrypt = !root.encrypt }
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Encrypt the disk"; color: root.cream; font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Text { text: "Recommended. Your password unlocks it each time the computer starts, so a lost laptop keeps your files private."; color: root.muted; font.family: root.font; font.pixelSize: 14; wrapMode: Text.WordWrap; Layout.maximumWidth: 600 }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }

                // 2 — Confirm
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.page === 2
                    spacing: 18
                    Item { Layout.fillHeight: true }
                    Text { text: "⚠"; color: root.warn; font.pixelSize: 56; Layout.alignment: Qt.AlignHCenter }
                    Title { text: "Erase " + (root.disk ? root.disk.model : "") + "?"; Layout.alignment: Qt.AlignHCenter }
                    Sub {
                        Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560
                        text: "Everything on this " + (root.disk ? root.human(root.disk.size) : "") + " disk will be deleted, including any other system on it. This can't be undone."
                    }
                    Sub {
                        Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter
                        text: root.encrypt ? "The disk will be encrypted with the password you choose next." : "The disk won't be encrypted."
                    }
                    Item { Layout.fillHeight: true }
                }

                // 3 — Account
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.page === 3
                    spacing: 12
                    Title { text: "Make your account" }
                    Sub { text: "This account is the computer's administrator." + (root.encrypt ? " Its password also unlocks the disk." : "") }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2; columnSpacing: 18; rowSpacing: 10
                        Label { text: "Your name" }
                        Field {
                            id: nameField
                            Layout.fillWidth: true
                            placeholder: "Ada Lovelace"
                            onEdited: t => {
                                root.fullName = t
                                if (!root.userNameEdited) root.userName = root.slug(t.split(" ")[0] || "")
                                if (!root.hostEdited) root.hostName = ""
                            }
                        }
                        Label { text: "Username" }
                        Field {
                            Layout.fillWidth: true
                            text: root.userName
                            placeholder: "ada"
                            bad: root.userName !== "" && !root.userOk
                            onEdited: t => { root.userName = t; root.userNameEdited = true }
                        }
                        Label { text: "Password" }
                        RowLayout {
                            Layout.fillWidth: true
                            Field { Layout.fillWidth: true; secret: !root.showPassword; placeholder: "Choose a password"; onEdited: t => root.password = t }
                            Chip { text: root.showPassword ? "Hide" : "Show"; on: root.showPassword; onPicked: root.showPassword = !root.showPassword }
                        }
                        Label { text: "Again" }
                        Field {
                            Layout.fillWidth: true; secret: !root.showPassword; placeholder: "Type it once more"
                            bad: root.password2 !== "" && root.password2 !== root.password
                            onEdited: t => root.password2 = t
                        }
                        Label { text: "Computer name" }
                        Field {
                            Layout.fillWidth: true
                            text: root.hostName
                            placeholder: (root.userName || "my") + "-oni-blue"
                            onEdited: t => { root.hostName = t.replace(/[^A-Za-z0-9-]/g, "-"); root.hostEdited = true }
                        }
                        Label { text: "Time zone" }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Field { Layout.fillWidth: true; placeholder: "Search: Tokyo, London, New York… (now " + root.timezone + ")"; onEdited: t => root.tzFilter = t }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 6
                                visible: root.tzFilter.length >= 2
                                Repeater {
                                    model: root.tzFilter.length < 2 ? [] : root.timezones.filter(z => z.toLowerCase().replace(/_/g, " ").indexOf(root.tzFilter.toLowerCase()) >= 0).slice(0, 8)
                                    delegate: Chip { required property string modelData; text: modelData.replace(/_/g, " "); on: root.timezone === modelData; onPicked: { root.timezone = modelData } }
                                }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                    CopyBar { Layout.fillWidth: true }
                }

                // 4 — Installing
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.page === 4
                    spacing: 14
                    Item { Layout.fillHeight: true }
                    Spinner { Layout.alignment: Qt.AlignHCenter }
                    Title { text: "Installing Oni Blue"; Layout.alignment: Qt.AlignHCenter }
                    Sub { text: root.mmss(root.elapsed) + " so far"; Layout.alignment: Qt.AlignHCenter }
                    Item { height: 8 }
                    CopyBar { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 520 }
                    Repeater {
                        model: root.finishSteps
                        delegate: Text {
                            required property var modelData
                            Layout.alignment: Qt.AlignHCenter
                            text: "✓  " + modelData.t
                            color: root.muted; font.family: root.font; font.pixelSize: 15
                        }
                    }
                    Item { Layout.fillHeight: true }
                }

                // 5 — Done
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.page === 5
                    spacing: 18
                    Item { Layout.fillHeight: true }
                    Image {
                        Layout.alignment: Qt.AlignHCenter
                        source: "file:///usr/share/oni-blue/logo/oni-blue-mark-on-dark.svg"
                        sourceSize.width: 120; sourceSize.height: 120
                    }
                    Title { text: "All set, " + (root.fullName.split(" ")[0] || "friend") + "."; Layout.alignment: Qt.AlignHCenter }
                    Sub {
                        Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560
                        text: "Oni Blue is installed. Restart, and take out the USB stick when the screen goes dark." + (root.encrypt ? " Type your password when Oni Blue asks to unlock the disk." : "")
                    }
                    Item { Layout.fillHeight: true }
                }

                // 6 — Error
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.page === 6
                    spacing: 14
                    Item { Layout.fillHeight: true }
                    Title { text: "Something went wrong"; Layout.alignment: Qt.AlignHCenter }
                    Sub { text: "Nothing else on your computer was changed beyond the disk you picked. You can try again or restart."; Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560 }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 160
                        radius: 12; color: root.panel; border.color: root.line
                        Text {
                            anchors { fill: parent; margins: 14 }
                            text: root.errorText || "No details."
                            color: root.cream; font.family: "JetBrains Mono"; font.pixelSize: 13; wrapMode: Text.WrapAnywhere
                        }
                    }
                    Sub { text: "The full log is in /run/oni-install/bootc.log"; Layout.alignment: Qt.AlignHCenter }
                    Item { Layout.fillHeight: true }
                }
            }
        }

        // Footer: back / next
        RowLayout {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 36 }
            spacing: 12
            Btn {
                visible: root.page === 0
                text: "Try Oni Blue first"
                ghost: true
                onPicked: Qt.quit()
            }
            Btn {
                visible: root.page === 1 || root.page === 2
                text: "Back"
                ghost: true
                onPicked: root.page = root.page - 1
            }
            Item { Layout.fillWidth: true }
            Text {
                visible: root.page === 3 && !root.accountOk
                text: root.password2 !== "" && !root.passOk ? "The passwords don't match" : (root.userName !== "" && !root.userOk ? "Usernames use small letters and numbers" : "")
                color: root.warn; font.family: root.font; font.pixelSize: 14
            }
            Btn {
                visible: root.page === 0
                text: "Install Oni Blue"
                onPicked: root.page = 1
            }
            Btn {
                visible: root.page === 1
                text: "Next"
                enabled: root.disk !== null
                onPicked: root.page = 2
            }
            Btn {
                visible: root.page === 2
                text: "Erase and install"
                danger: true
                onPicked: root.confirmErase()
            }
            Btn {
                visible: root.page === 3
                text: "Install"
                enabled: root.accountOk
                onPicked: root.install()
            }
            Btn {
                visible: root.page === 5 || root.page === 6
                text: "Restart"
                onPicked: Quickshell.execDetached(["systemctl", "reboot"])
            }
        }
    }

    // ---- components ---------------------------------------------------------
    component Title: Text {
        color: root.cream; font.family: root.font; font.pixelSize: 34; font.weight: Font.Bold
        wrapMode: Text.WordWrap
    }
    component Sub: Text {
        color: root.muted; font.family: root.font; font.pixelSize: 16; wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
    component Label: Text {
        color: root.cream; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold
    }
    component Btn: Rectangle {
        id: b
        property string text: ""
        property bool ghost: false
        property bool danger: false
        signal picked()
        implicitWidth: bl.implicitWidth + 48; implicitHeight: 48; radius: 24
        opacity: enabled ? 1 : 0.4
        color: ghost ? "transparent" : (danger ? root.warn : root.blue)
        border.color: ghost ? root.line : "transparent"; border.width: 2
        scale: ba.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Text { id: bl; anchors.centerIn: parent; text: b.text; color: b.ghost ? root.cream : root.night; font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold }
        MouseArea { id: ba; anchors.fill: parent; enabled: b.enabled; cursorShape: Qt.PointingHandCursor; onClicked: b.picked() }
    }
    component Chip: Rectangle {
        id: c
        property string text: ""
        property bool on: false
        signal picked()
        implicitWidth: cl.implicitWidth + 28; implicitHeight: 36; radius: 18
        color: on ? root.blue : root.panel
        border.color: on ? root.blue : root.line; border.width: 1
        Text { id: cl; anchors.centerIn: parent; text: c.text; color: c.on ? root.night : root.cream; font.family: root.font; font.pixelSize: 14 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: c.picked() }
    }
    component Toggle: Rectangle {
        id: t
        property bool on: false
        signal picked()
        width: 52; height: 30; radius: 15
        color: on ? root.blue : root.line
        Rectangle {
            width: 24; height: 24; radius: 12; y: 3
            x: t.on ? t.width - width - 3 : 3
            color: root.cream
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.picked() }
    }
    component Field: Rectangle {
        id: f
        property alias text: input.text
        property string placeholder: ""
        property bool secret: false
        property bool bad: false
        signal edited(string t)
        implicitHeight: 46; radius: 12
        color: root.panel
        border.color: bad ? root.warn : (input.activeFocus ? root.blue : root.line); border.width: 2
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            verticalAlignment: TextInput.AlignVCenter
            color: root.cream; font.family: root.font; font.pixelSize: 16
            selectionColor: root.blue
            echoMode: f.secret ? TextInput.Password : TextInput.Normal
            clip: true
            onTextEdited: f.edited(text)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: f.placeholder; color: root.muted; font: input.font
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: input.forceActiveFocus(); propagateComposedEvents: true }
    }
    component Spinner: Item {
        width: 64; height: 64
        Rectangle {
            anchors.fill: parent; radius: 32; color: "transparent"
            border.color: root.line; border.width: 5
        }
        Rectangle {
            width: 14; height: 14; radius: 7; color: root.blue
            x: parent.width / 2 - 7 + 25 * Math.cos(rot.angle); y: parent.height / 2 - 7 + 25 * Math.sin(rot.angle)
            QtObject { id: rot; property real angle: 0 }
            NumberAnimation on x { running: false }
        }
        Timer { interval: 16; repeat: true; running: parent.visible; onTriggered: rot.angle += 0.08 }
    }
    component CopyBar: Rectangle {
        implicitHeight: 54; radius: 14
        color: root.panel; border.color: root.line
        visible: root.copyState !== "idle"
        RowLayout {
            anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
            spacing: 12
            Rectangle {
                width: 10; height: 10; radius: 5
                color: root.copyState === "done" ? root.blue : root.warn
                SequentialAnimation on opacity {
                    running: root.copyState === "running"; loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 600 } NumberAnimation { to: 1; duration: 600 }
                }
            }
            Text {
                Layout.fillWidth: true
                text: root.copyState === "done" ? "Oni Blue is copied to the disk" : (root.stepText || "Starting") + "…"
                color: root.cream; font.family: root.font; font.pixelSize: 15
            }
            Text { text: root.mmss(root.elapsed); color: root.muted; font.family: "JetBrains Mono"; font.pixelSize: 14 }
        }
    }
}
