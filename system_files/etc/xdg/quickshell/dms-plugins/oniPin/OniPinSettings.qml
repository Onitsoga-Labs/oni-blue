import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Password and PIN. The password: change it (the account's and, when it's the same, the
// disk's, through the TPM chip if there is one), a new recovery key, the chip set up
// again or its wrong tries forgotten. The PIN: turn it on, change it, pick how long it
// works, turn it off. Every change runs /usr/libexec/oni-blue/oni-pin as the person
// (their own account only), which checks their password. Nothing is kept in DMS's
// settings. docs/MAINTAINING.md -> PIN and TPM.
PluginSettings {
    id: root
    pluginId: "oniPin"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniPin", s);
    }

    readonly property string tool: "/usr/libexec/oni-blue/oni-pin"
    property var st: ({})          // oni-pin status --json
    property bool busy: false
    property int hours: 72
    property string message: ""
    property bool messageBad: false
    readonly property var choices: [8, 24, 72, 168]

    readonly property var why: ({
            "plain": root.t("A PIN needs an encrypted disk, and this one isn't encrypted."),
            "pin": root.t("The PIN must be 4 to 12 digits."),
            "password": root.t("That password isn't right."),
            "hours": root.t("Pick how long the PIN works."),
            "error": root.t("The PIN service didn't answer. Your password still works.")
        })

    function hoursText(h) {
        return h === 168 ? root.t("1 week") : root.t("%1 hours").arg(h);
    }

    function refresh() {
        statusProc.running = true;
    }

    function run(args, input, done) {
        if (busy)
            return;
        busy = true;
        message = "";
        changeProc.input = input;
        changeProc.done = done;
        changeProc.command = [root.tool].concat(args).concat(["--json"]);
        changeProc.running = true;
    }

    function finished(text) {
        let r = {};
        try {
            r = JSON.parse(text);
        } catch (e) {
            r = { "ok": false, "why": "error" };
        }
        busy = false;
        if (r.ok) {
            password.text = "";
            pin1.text = "";
            pin2.text = "";
            messageBad = false;
            message = changeProc.done;
        } else {
            messageBad = true;
            message = why[r.why] || why.error;
            if (r.why === "password") {
                password.isError = true;
                password.shake();
            }
        }
        refresh();
    }

    function save() {
        const on = !!st.on;
        if (password.text === "") {
            password.isError = true;
            password.shake();
            return;
        }
        if (!on || pin1.text !== "" || pin2.text !== "") {
            if (!/^[0-9]{4,12}$/.test(pin1.text)) {
                pin1.isError = true;
                pin1.shake();
                messageBad = true;
                message = why.pin;
                return;
            }
            if (pin1.text !== pin2.text) {
                pin2.isError = true;
                pin2.shake();
                messageBad = true;
                message = root.t("The two PINs don't match.");
                return;
            }
            run(["set"], password.text + "\n" + pin1.text + "\n" + hours + "\n", on ? root.t("PIN changed. It works now.") : root.t("PIN is on. It works now."));
        } else {
            run(["window", String(hours)], password.text + "\n", root.t("Saved."));
        }
    }

    // ---- Password, disk and chip (oni-pin password|recovery|chip|chip-reset|disk) ----
    property var disk: ({})         // oni-pin disk --json
    property bool pwBusy: false
    property string pwMessage: ""
    property bool pwBad: false
    property string recoveryKey: ""
    readonly property int least: disk.encrypted && disk.admin ? (disk.chip && !disk.plain ? 6 : 10) : 1
    readonly property var pwWhy: ({
            "password": root.t("That password isn't right."),
            "new": root.t("Type a new password."),
            "disk": root.t("That password doesn't open the disk."),
            "recovery": root.t("That recovery key doesn't open the disk."),
            "account": root.t("Couldn't change the password. Nothing changed."),
            "admin": root.t("That needs an administrator's account."),
            "nochip": root.t("This computer has no TPM 2.0 chip, or it's off in the firmware settings."),
            "lockout": root.t("The chip's lockout password isn't on this computer, or the chip refused it."),
            "error": root.t("The password service didn't answer. Nothing changed.")
        })

    function pwRun(op, input, done) {
        if (pwBusy)
            return;
        pwBusy = true;
        pwMessage = root.t("Working on it. This can take a minute…");
        pwBad = false;
        recoveryKey = "";
        pwProc.done = done;
        pwProc.input = input;
        pwProc.command = [root.tool, op].concat(op === "chip" && rkField.text.trim() !== "" ? ["--recovery"] : []).concat(["--json"]);
        pwProc.running = true;
    }

    function pwFinished(text) {
        let r = {};
        try {
            r = JSON.parse(text);
        } catch (e) {
            r = { "ok": false, "why": "error" };
        }
        pwBusy = false;
        if (r.ok) {
            pwBad = false;
            pwMessage = typeof pwProc.done === "string" ? pwProc.done : pwProc.done[r.disk] || "";
            if (r.key)
                recoveryKey = r.key;
            curPw.text = "";
            newPw.text = "";
            newPw2.text = "";
            rkField.text = "";
        } else {
            pwBad = true;
            pwMessage = r.why === "short" ? root.t("With this disk the password needs at least %1 characters.").arg(r.least) : (pwWhy[r.why] || pwWhy.error);
            if (r.why === "password") {
                curPw.isError = true;
                curPw.shake();
            }
        }
        diskProc.running = true;
    }

    function needCurrent() {
        if (curPw.text !== "")
            return true;
        curPw.isError = true;
        curPw.shake();
        return false;
    }

    function changePassword() {
        if (!needCurrent())
            return;
        if (newPw.text.length < root.least) {
            newPw.isError = true;
            newPw.shake();
            pwBad = true;
            pwMessage = root.t("With this disk the password needs at least %1 characters.").arg(root.least);
            return;
        }
        if (newPw.text !== newPw2.text) {
            newPw2.isError = true;
            newPw2.shake();
            pwBad = true;
            pwMessage = root.t("The two passwords don't match.");
            return;
        }
        pwRun("password", curPw.text + "\n" + newPw.text + "\n", {
            "changed": root.t("Done: your password changed, for the disk too."),
            "other": root.t("Done: your account's password changed. The disk keeps its own password, which was different."),
            "none": root.t("Done: your password changed.")
        });
    }

    Component.onCompleted: {
        refresh();
        diskProc.running = true;
    }

    Process {
        id: diskProc
        command: [root.tool, "disk", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.disk = JSON.parse(text);
                } catch (e) {
                    root.disk = { "ok": false };
                }
            }
        }
    }

    Process {
        id: pwProc
        property string input: ""
        property var done: ""
        stdinEnabled: true
        onStarted: {
            write(input);
            input = "";
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: root.pwFinished(text)
        }
    }

    StyledText {
        width: parent.width
        text: root.t("Password")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: {
            const d = root.disk;
            if (d.ok === undefined)
                return "";
            if (!d.ok)
                return root.pwWhy.error;
            if (!d.encrypted)
                return root.t("One password logs you in. The disk isn't encrypted.");
            let s = d.chip ? root.t("One password logs you in and unlocks the disk at start-up, through this computer's security chip, which stops anyone guessing it.") : root.t("One password logs you in and unlocks the disk at start-up.");
            if (d.recovery)
                s += " " + root.t("Your recovery key opens the disk too.");
            if (d.chip && !d.chipHere)
                s += " " + root.t("The security chip isn't answering: at start-up, use your recovery key, then set the chip up again below.");
            return s;
        }
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Column {
        width: parent.width
        spacing: Theme.spacingS

        DTextField {
            id: curPw
            width: parent.width
            echoMode: TextInput.Password
            showPasswordToggle: true
            placeholderText: root.t("Your password now")
            onTextEdited: isError = false
        }

        DTextField {
            id: newPw
            width: parent.width
            echoMode: TextInput.Password
            showPasswordToggle: true
            placeholderText: root.least > 1 ? root.t("New password, at least %1 characters").arg(root.least) : root.t("New password")
            onTextEdited: isError = false
        }

        DTextField {
            id: newPw2
            width: parent.width
            echoMode: TextInput.Password
            placeholderText: root.t("The new password again")
            onTextEdited: isError = false
            onAccepted: root.changePassword()
        }

        Row {
            spacing: Theme.spacingS
            DButton {
                text: root.t("Change password")
                iconName: "key"
                enabled: !root.pwBusy
                onClicked: root.changePassword()
            }
            DButton {
                visible: !!root.disk.encrypted && !!root.disk.admin
                text: root.t("New recovery key")
                iconName: "restart_alt"
                variant: "tonal"
                enabled: !root.pwBusy
                onClicked: if (root.needCurrent()) root.pwRun("recovery", curPw.text + "\n", root.t("Your new recovery key. The old one no longer works. Write it down or take a photo, and keep it away from this computer:"))
            }
        }

        // The chip: set up (a computer that had none, or a new motherboard), or forget
        // the wrong tries
        Column {
            width: parent.width
            spacing: Theme.spacingS
            visible: !!root.disk.encrypted && !!root.disk.admin && !!root.disk.chipHere

            StyledText {
                width: parent.width
                visible: !root.disk.chip
                text: root.t("This computer has a security chip the disk doesn't use yet. With it, wrong guesses at start-up are stopped, and the password can be shorter.")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
            }

            DTextField {
                id: rkField
                width: parent.width
                placeholderText: root.t("Recovery key, only if your password doesn't open the disk")
            }

            Row {
                spacing: Theme.spacingS
                DButton {
                    text: root.disk.chip ? root.t("Set up the chip again") : root.t("Use the security chip")
                    iconName: "memory"
                    variant: "tonal"
                    enabled: !root.pwBusy
                    onClicked: if (root.needCurrent()) root.pwRun("chip", curPw.text + "\n" + rkField.text.trim() + "\n", root.t("Done: your password goes through the chip from the next start."))
                }
                DButton {
                    visible: !!root.disk.chip && !!root.disk.lockout
                    text: root.t("Forget wrong tries")
                    iconName: "lock_reset"
                    variant: "tonal"
                    enabled: !root.pwBusy
                    onClicked: if (root.needCurrent()) root.pwRun("chip-reset", curPw.text + "\n", root.t("Done: the chip forgot the wrong tries."))
                }
            }
        }

        StyledText {
            width: parent.width
            visible: root.pwMessage !== ""
            text: root.pwMessage
            font.pixelSize: Theme.fontSizeSmall
            color: root.pwBad ? Theme.error : Theme.primary
            wrapMode: Text.WordWrap
        }

        TextEdit {
            width: parent.width
            visible: root.recoveryKey !== ""
            readOnly: true
            selectByMouse: true
            text: root.recoveryKey
            font.family: "monospace"
            font.pixelSize: Theme.fontSizeLarge
            color: Theme.surfaceText
            wrapMode: TextEdit.WrapAnywhere
        }
    }

    StyledText {
        width: parent.width
        topPadding: Theme.spacingL
        text: root.t("PIN")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    Process {
        id: statusProc
        command: [root.tool, "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.st = JSON.parse(text);
                } catch (e) {
                    root.st = { "ok": false };
                }
                if (root.st.on && root.choices.indexOf(root.st.hours) >= 0)
                    root.hours = root.st.hours;
            }
        }
    }

    Process {
        id: changeProc
        property string input: ""
        property string done: ""
        stdinEnabled: true
        onStarted: {
            write(input);
            input = "";
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: root.finished(text)
        }
    }

    StyledText {
        width: parent.width
        text: root.t("Like a phone: after you type your password, a short PIN logs you in and unlocks the screen. Your password is still needed after a restart and every 72 hours, or the time you pick below. After 5 wrong PINs, the password again. Your password always works.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StyledText {
        width: parent.width
        text: {
            const s = root.st;
            if (s.ok === undefined)
                return "";
            if (!s.ok)
                return root.why.error;
            if (!s.encrypted && !s.on)
                return root.t("This computer's disk isn't encrypted, so the PIN is off. Log in with your password. (Encryption is picked when Oni Blue is installed.)");
            if (!s.on)
                return root.t("PIN: off. You log in and unlock with your password.");
            if (s.open)
                return root.t("PIN: on. It works now, until %1.").arg(new Date(s.until * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat));
            if (s.locked)
                return root.t("PIN: on. Too many wrong PINs: type your password once, then the PIN works again.");
            return root.t("PIN: on. Type your password once (log in or unlock), then the PIN works.");
        }
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
        wrapMode: Text.WordWrap
    }

    Column {
        width: parent.width
        spacing: Theme.spacingS
        visible: !!root.st.encrypted || !!root.st.on

        DTextField {
            id: password
            width: parent.width
            echoMode: TextInput.Password
            showPasswordToggle: true
            placeholderText: root.t("Your password, to confirm it's you")
            onTextEdited: isError = false
        }

        DTextField {
            id: pin1
            width: parent.width
            echoMode: TextInput.Password
            maximumLength: 12
            placeholderText: root.st.on ? root.t("New PIN, 4 to 12 digits (empty: keep it)") : root.t("PIN, 4 to 12 digits")
            onTextEdited: isError = false
        }

        DTextField {
            id: pin2
            width: parent.width
            echoMode: TextInput.Password
            maximumLength: 12
            placeholderText: root.t("The PIN again")
            onTextEdited: isError = false
            onAccepted: root.save()
        }

        StyledText {
            width: parent.width
            text: root.t("How long the PIN works after your password")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
        }

        Row {
            spacing: Theme.spacingS
            Repeater {
                model: root.choices
                DButton {
                    required property int modelData
                    text: root.hoursText(modelData)
                    variant: root.hours === modelData ? "filled" : "tonal"
                    onClicked: root.hours = modelData
                }
            }
        }

        Row {
            spacing: Theme.spacingS
            DButton {
                text: root.st.on ? root.t("Save") : root.t("Turn on PIN")
                iconName: root.st.on ? "check" : "pin"
                enabled: !root.busy
                onClicked: root.save()
            }
            DButton {
                visible: !!root.st.on
                text: root.t("Turn off PIN")
                iconName: "block"
                variant: "tonal"
                enabled: !root.busy
                onClicked: root.run(["off"], "", root.t("PIN is off. You log in and unlock with your password."))
            }
        }

        StyledText {
            width: parent.width
            visible: root.message !== ""
            text: root.message
            font.pixelSize: Theme.fontSizeSmall
            color: root.messageBad ? Theme.error : Theme.primary
            wrapMode: Text.WordWrap
        }
    }

    // ---- Fingerprint and security key (oni-auth). DMS finds and uses them (its own
    // enableFprint / enableU2f settings and PAM files) but can't add one: this page does,
    // then turns DMS's lock-screen setting on, as the person asked ----
    property var au: ({})           // oni-auth status
    property bool auBusy: false
    property string auMessage: ""
    property bool auBad: false
    property string auStep: ""      // the latest fingerprint touch, while adding one
    readonly property var auWhy: ({
            "noreader": root.t("No fingerprint reader found. Some readers need a driver Oni Blue doesn't have yet."),
            "full": root.t("All ten fingers are added."),
            "finger": root.t("The finger wasn't added. Try again, and lift and touch the reader each time it asks."),
            "nosupport": root.t("Security keys aren't supported on this system."),
            "key": root.t("No key answered. Plug it in, press Add, then touch it when it blinks."),
            "error": root.t("Something went wrong. Nothing changed.")
        })

    function auRun(op, done, dmsKey) {
        if (auBusy)
            return;
        auBusy = true;
        auBad = false;
        auStep = "";
        auMessage = op === "finger-add" ? root.t("Touch the reader, lift, and touch again until it's done.") : op === "key-add" ? root.t("Touch your security key when it blinks.") : "";
        auProc.done = done;
        auProc.dmsKey = dmsKey || "";
        auProc.command = ["/usr/libexec/oni-blue/oni-auth", op];
        auProc.running = true;
    }

    Process {
        id: auStatus
        running: true
        command: ["/usr/libexec/oni-blue/oni-auth", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.au = JSON.parse(text);
                } catch (e) {
                    root.au = { "ok": false };
                }
            }
        }
    }

    Process {
        id: auProc
        property string done: ""
        property string dmsKey: ""
        stderr: SplitParser {
            onRead: line => {
                if (line.indexOf("enroll-stage-passed") >= 0)
                    root.auStep = root.t("Got it. Lift and touch again.");
                else if (line.indexOf("enroll-retry") >= 0 || line.indexOf("enroll-swipe-too-short") >= 0 || line.indexOf("enroll-finger-not-centered") >= 0)
                    root.auStep = root.t("Didn't catch that. Touch again, the whole fingertip.");
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {};
                try {
                    r = JSON.parse(text.trim().split("\n").pop());
                } catch (e) {
                    r = { "ok": false, "why": "error" };
                }
                root.auBusy = false;
                root.auStep = "";
                root.auBad = !r.ok;
                root.auMessage = r.ok ? auProc.done : (root.auWhy[r.why] || root.auWhy.error);
                // Asked for by the person's click: DMS's own lock-screen setting follows
                if (r.ok && auProc.dmsKey !== "")
                    SettingsData.set(auProc.dmsKey, true);
                auStatus.running = true;
            }
        }
    }

    StyledText {
        width: parent.width
        topPadding: Theme.spacingL
        text: root.t("Fingerprint and security key")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: {
            const a = root.au;
            if (a.ok === undefined)
                return "";
            const f = a.finger === "ready" ? root.t("Fingerprint: %1 added. It unlocks the screen.").arg(a.fingers) : a.finger === "noreader" ? root.auWhy.noreader : a.finger === "nosupport" ? "" : root.t("Fingerprint: none added yet.");
            const k = a.key === "ready" ? root.t("Security key: %1 added. It unlocks the screen.").arg(a.keys) : a.key === "none" ? root.t("Security key: none added yet.") : "";
            return [f, k].filter(x => x !== "").join("\n");
        }
        font.pixelSize: Theme.fontSizeMedium
        color: Theme.surfaceText
        wrapMode: Text.WordWrap
    }

    Flow {
        width: parent.width
        spacing: Theme.spacingS
        DButton {
            visible: root.au.finger === "ready" || root.au.finger === "none"
            text: root.au.finger === "ready" ? root.t("Add another finger") : root.t("Add a fingerprint")
            iconName: "fingerprint"
            enabled: !root.auBusy
            onClicked: root.auRun("finger-add", root.t("Fingerprint added. It unlocks the screen now."), "enableFprint")
        }
        DButton {
            visible: root.au.finger === "ready"
            text: root.t("Remove fingerprints")
            iconName: "delete"
            variant: "tonal"
            enabled: !root.auBusy
            onClicked: root.auRun("finger-remove", root.t("Fingerprints removed."), "")
        }
        DButton {
            visible: root.au.key === "ready" || root.au.key === "none"
            text: root.au.key === "ready" ? root.t("Add another key") : root.t("Add a security key")
            iconName: "key"
            variant: "tonal"
            enabled: !root.auBusy
            onClicked: root.auRun("key-add", root.t("Security key added. It unlocks the screen now."), "enableU2f")
        }
        DButton {
            visible: root.au.key === "ready"
            text: root.t("Remove security keys")
            iconName: "delete"
            variant: "tonal"
            enabled: !root.auBusy
            onClicked: root.auRun("key-remove", root.t("Security keys removed."), "")
        }
    }

    StyledText {
        width: parent.width
        visible: root.auMessage !== "" || root.auStep !== ""
        text: root.auStep !== "" ? root.auStep : root.auMessage
        font.pixelSize: Theme.fontSizeSmall
        color: root.auBad ? Theme.error : Theme.primary
        wrapMode: Text.WordWrap
    }

    StyledText {
        width: parent.width
        text: root.t("They stay on this computer. For the login screen too, turn them on in Settings → Greeter. Keep \"Use system PAM authentication\" in Settings → Lock Screen off: when it's on, DMS leaves fingerprints and keys out.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StyledText {
        width: parent.width
        text: root.t("Each person sets their own password and PIN here. An administrator can turn off another account's PIN in a terminal: ujust pin off NAME. In a terminal: ujust password and ujust pin.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
}
