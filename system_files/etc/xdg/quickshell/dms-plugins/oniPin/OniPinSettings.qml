import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Login and PIN: turn the PIN on, change it, pick how long it works, turn it off. Every
// change runs /usr/libexec/oni-blue/oni-pin as the person (their own account only); it
// checks their password, so the PIN works at once. Nothing is kept in DMS's settings.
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

    Component.onCompleted: refresh()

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

    StyledText {
        width: parent.width
        text: root.t("Fingerprint: add one in a terminal with fprintd-enroll, then turn it on in Settings → Security → Lock screen. It unlocks the screen; after a restart, log in with your password.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StyledText {
        width: parent.width
        text: root.t("Each person sets their own PIN here. An administrator can turn off another account's PIN in a terminal: ujust pin off NAME. In a terminal: ujust pin.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
}
