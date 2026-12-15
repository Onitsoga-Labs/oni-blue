import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Plugins

// Oni Blue Lid: what closing the lid does, for this account. "Sleep" is logind's own
// rule (/usr/lib/systemd/logind.conf.d/50-oni-blue-power.conf). "Keep running" holds
// logind's lid lock while you're logged in, the lock DMS's own "Stay awake with the lid
// closed" takes, so the two never fight. Nothing else changes: the power button, idle
// sleep, a critical battery and the login screen keep their rules.
// docs/MAINTAINING.md -> Sleep and battery.
PluginComponent {
    id: root

    readonly property string choice: (BatteryService.isPluggedIn ? pluginData.pluggedIn : pluginData.onBattery) || "sleep"
    readonly property bool keepRunning: choice === "run"

    // Killing systemd-inhibit (running turns false, or DMS stops) gives the lock back
    Process {
        running: root.keepRunning
        command: ["systemd-inhibit", "--what=handle-lid-switch", "--mode=block", "--who=Oni Blue Lid",
            "--why=Closing the lid keeps the computer running (DMS Settings, Plugins, Lid)", "sleep", "infinity"]
    }

    // The lid closes while it keeps running: lock first, as DMS does when Keep awake
    // blocks the lid (SessionService.lockOnLidCloseWhileKeepingAwake): only when "Lock
    // before suspend" is on and no other screen is in use.
    Connections {
        target: DMSService
        function onDbusSignalReceived(subscriptionId, data) {
            if (data?.path !== "/org/freedesktop/UPower" || data.body?.[0] !== "org.freedesktop.UPower")
                return;
            if (data.body?.[1]?.LidIsClosed !== true || !root.keepRunning)
                return;
            if (!SettingsData.lockBeforeSuspend || SessionService.locked)
                return;
            if (Quickshell.screens.some(screen => !/^(eDP|LVDS|DSI)/.test(screen.name)))
                return;
            IdleService.lockRequested();
        }
    }
}
