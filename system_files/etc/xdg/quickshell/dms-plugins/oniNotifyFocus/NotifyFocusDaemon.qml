import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Plugins
import "NotifyMatch.js" as NotifyMatch

// Oni Blue Bring apps forward. A button like Open or Show tells the app to come to
// the front. The app asks Hyprland, which needs proof that you just used that app (an
// xdg-activation token). Quickshell, under DMS, never hands the app one (the
// ActivationToken signal), so an app with no recent input of its own, and any X11 app,
// only turns urgent. This plugin sees the click (the ActionInvoked signal on the session
// bus) and, if a window of that same app turns urgent in the next few seconds, focuses
// it. Tray icons too (2026-12-20): a click on an app's icon whose window is already open
// often did nothing, the window staying on another workspace or screen. The helper
// /usr/libexec/oni-blue/tray-focus sees the click and names that app's window if it still
// isn't in front a moment later; this focuses it. Nothing else ever moves focus.
// docs/MAINTAINING.md -> Notifications.
PluginComponent {
    id: root

    readonly property int windowMs: 5000   // a Flatpak app started again can take a moment
    property string subscription: ""
    property var known: ({})               // notification id -> { app, entry, at }
    property var armed: null               // { note, until } after a button click

    // Remember who sent what: by the time the click reaches us, DMS may have dropped it
    Connections {
        target: NotificationService
        function onAllWrappersChanged() {
            const now = Date.now();
            const k = {};
            for (const id in root.known) {
                if (now - root.known[id].at < 86400000)
                    k[id] = root.known[id];
            }
            for (const w of NotificationService.allWrappers) {
                const n = w?.notification;
                if (n && !(n.id in k))
                    k[n.id] = { app: w.appName, entry: w.desktopEntry, at: now };
            }
            root.known = k;
        }
    }

    function subscribe() {
        if (subscription || !DMSService.isConnected || !DMSService.capabilities.includes("dbus"))
            return;
        DMSService.dbusSubscribe("session", "", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "ActionInvoked", r => {
            if (!r?.error && r?.result?.subscriptionId)
                root.subscription = r.result.subscriptionId;
        });
    }

    Connections {
        target: DMSService
        function onDbusSignalReceived(subscriptionId, data) {
            if (!root.subscription || subscriptionId !== root.subscription)
                return;
            const note = root.known[data?.body?.[0]];
            if (note)
                root.armed = { note: note, until: Date.now() + root.windowMs };
        }
        function onCapabilitiesReceived() {
            root.subscribe();
        }
        function onIsConnectedChanged() {
            root.subscription = "";   // a new backend connection has no subscriptions
            root.subscribe();
        }
    }

    Connections {
        target: CompositorService.isHyprland ? Hyprland : null
        function onRawEvent(event) {
            if (event.name !== "urgent" || !root.armed)
                return;
            if (Date.now() > root.armed.until) {
                root.armed = null;
                return;
            }
            if (SessionService.locked)
                return;
            const address = "0x" + String(event.data).replace(/^0x/, "");
            const note = root.armed.note;
            Proc.runCommand("oniNotifyFocus.clients", ["hyprctl", "-j", "clients"], (out, code) => {
                if (code !== 0 || !root.armed || root.armed.note !== note)
                    return;
                let win = null;
                try {
                    win = JSON.parse(out).find(c => c.address === address);
                } catch (e) {
                    return;
                }
                if (!NotifyMatch.matches(win, note))
                    return;   // another app turned urgent: not what you clicked
                root.armed = null;
                HyprlandService.focusWindow(address);
            }, 0, 3000, root);
        }
    }

    // Tray clicks: the helper prints the address of the window to focus, one per line
    Process {
        id: trayFocus
        running: CompositorService.isHyprland
        command: ["/usr/libexec/oni-blue/tray-focus"]
        stdout: SplitParser {
            onRead: line => {
                const address = String(line).trim();
                if (/^0x[0-9a-f]+$/i.test(address) && !SessionService.locked)
                    HyprlandService.focusWindow(address);
            }
        }
        // Started again if it stops (a D-Bus restart), but not in a loop
        onRunningChanged: {
            if (!running && CompositorService.isHyprland)
                trayRestart.restart();
        }
    }

    Timer {
        id: trayRestart
        interval: 10000
        onTriggered: trayFocus.running = true
    }

    Component.onCompleted: subscribe()

    Component.onDestruction: {
        if (subscription)
            DMSService.dbusUnsubscribe(subscription);
    }
}
