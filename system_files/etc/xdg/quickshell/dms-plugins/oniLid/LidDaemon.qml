import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Common
import qs.Services
import qs.Modules.Plugins
import "LidPlan.js" as LidPlan

// Oni Blue Lid: what closing the lid does, for this account.
// - Sleep or keep running. "Sleep" is logind's own rule
//   (/usr/lib/systemd/logind.conf.d/50-oni-blue-power.conf). "Keep running" holds logind's
//   lid lock while you're logged in, the lock DMS's own "Stay awake with the lid closed"
//   takes, so the two never fight.
// - The laptop's own screen, whenever the lid is closed and the computer stays on (Keep
//   running, another screen connected, or DMS's Keep awake): with another screen it is
//   taken away, so windows move over; alone it turns dark. Opening the lid brings it back.
//   LidPlan.js decides; scripts/test-lid.js tests it.
// - Switched off (or DMS stops), everything goes back: the lid lock is let go and the
//   screen comes back as your monitor settings say.
// Nothing else changes: the power button, idle sleep, a critical battery and the login
// screen keep their rules. docs/MAINTAINING.md -> Sleep and battery.
PluginComponent {
    id: root

    readonly property string choice: (BatteryService.isPluggedIn ? pluginData.pluggedIn : pluginData.onBattery) || "sleep"
    readonly property bool keepRunning: choice === "run"

    property bool lidPresent: false
    property bool lidClosed: false
    property bool lidKnown: false
    property var ours: ({ off: [], disabled: [] })   // what we did to the screen, to undo exactly that
    property bool firstLook: true

    // Killing systemd-inhibit (running turns false, or the plugin goes away) gives the lock back
    Process {
        running: root.keepRunning
        command: ["systemd-inhibit", "--what=handle-lid-switch", "--mode=block", "--who=Oni Blue Lid",
            "--why=Closing the lid keeps the computer running (DMS Settings, Plugins, Lid)", "sleep", "infinity"]
    }

    // ── The lid (UPower, through DMS's D-Bus bridge; DMS subscribes to its changes) ──
    function readLid() {
        if (!DMSService.isConnected || !DMSService.capabilities.includes("dbus"))
            return;
        const get = (prop, cb) => DMSService.dbusGetProperty("system", "org.freedesktop.UPower", "/org/freedesktop/UPower", "org.freedesktop.UPower", prop, r => {
            if (!r?.error && typeof r?.result?.value === "boolean")
                cb(r.result.value);
        });
        get("LidIsPresent", present => {
            root.lidPresent = present;
            if (present)
                get("LidIsClosed", closed => root.setLid(closed));
        });
    }

    function setLid(closed) {
        const was = lidKnown ? lidClosed : closed;
        lidKnown = true;
        lidClosed = closed;
        if (closed && !was)
            lidJustClosed();
        else if (!closed && was && IdleService.monitorsOff)
            IdleService.requestMonitorOn();   // opening the lid means you're here: wake every screen
        lookSoon();
    }

    // Lock first, as DMS does when Keep awake blocks the lid
    // (SessionService.lockOnLidCloseWhileKeepingAwake): only when "Lock before suspend" is
    // on and no other screen is in use.
    function lidJustClosed() {
        if (!root.keepRunning || !SettingsData.lockBeforeSuspend || SessionService.locked)
            return;
        if (Quickshell.screens.some(screen => !LidPlan.isPanel(screen.name)))
            return;
        IdleService.lockRequested();
    }

    Connections {
        target: DMSService
        function onDbusSignalReceived(subscriptionId, data) {
            if (data?.path !== "/org/freedesktop/UPower" || data.body?.[0] !== "org.freedesktop.UPower")
                return;
            const closed = data.body?.[1]?.LidIsClosed;
            if (typeof closed === "boolean") {
                root.lidPresent = true;
                root.setLid(closed);
            }
        }
        function onCapabilitiesReceived() {
            root.readLid();
        }
        function onIsConnectedChanged() {
            root.readLid();
        }
    }

    // ── The laptop's screen ──
    // Look again shortly after anything that can change the answer. The short wait lets
    // Hyprland settle, and lets DMS's own "screens on" land first so we can dim after it.
    Timer {
        id: lookTimer
        interval: 400
        onTriggered: root.look()
    }

    function lookSoon() {
        if (CompositorService.isHyprland && lidPresent && lidKnown)
            lookTimer.restart();
    }

    function look() {
        Proc.runCommand("oniLid.monitors", ["hyprctl", "-j", "monitors", "all"], (out, code) => {
            if (code !== 0)
                return;
            let mons;
            try {
                mons = JSON.parse(out);
            } catch (e) {
                return;
            }
            const p = LidPlan.plan(mons, root.lidClosed, root.ours, root.firstLook, IdleService.monitorsOff);
            root.firstLook = false;
            root.ours = p.ours;
            if (p.reload) {
                HyprlandService.reloadConfig();   // brings back your monitor rules; configreloaded looks again
                return;
            }
            p.disable.forEach(n => root.setDisabled(n));
            p.off.forEach(n => root.dpms(n, false));
            p.on.forEach(n => root.dpms(n, true));
        }, 50, 5000, root);
    }

    function safe(name) {
        return /^[A-Za-z0-9_-]+$/.test(name);   // it goes into a line of Lua
    }

    function dpms(name, on) {
        if (safe(name))
            Hyprland.dispatch(`hl.dsp.dpms({ action = "${on ? "enable" : "disable"}", monitor = "${name}" })`);
    }

    // In memory only: the next reload drops it (we look again then)
    function setDisabled(name) {
        if (safe(name))
            Quickshell.execDetached(["hyprctl", "eval", `hl.monitor({ output = "${name}", disabled = true })`]);
    }

    Connections {
        target: CompositorService.isHyprland ? Hyprland : null
        function onRawEvent(event) {
            if (["monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2", "configreloaded"].indexOf(event.name) >= 0)
                root.lookSoon();
        }
    }

    // DMS wakes every screen on a key press after its idle timer: dim the closed one again
    Connections {
        target: IdleService
        function onMonitorsOffChanged() {
            if (!IdleService.monitorsOff && root.lidClosed)
                root.lookSoon();
        }
    }

    Connections {
        target: SessionService
        function onSessionResumed() {
            root.readLid();   // the lid may have opened while asleep
        }
    }

    Component.onCompleted: readLid()

    // Switched off, or DMS stops: put the screen back as it was without us
    Component.onDestruction: {
        if (ours.disabled.length)
            HyprlandService.reloadConfig();
        ours.off.forEach(n => dpms(n, true));
    }
}
