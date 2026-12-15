import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Common
import qs.Services
import qs.Modules.Plugins

// Oni UPS, background half. One copy runs while the plugin is on, no matter how
// many bars or screens there are. It asks NUT (`upsc`) how the battery backup is
// doing (with no NUT set up, UPower, which reads a USB battery backup by itself),
// tells the person when the power goes out and comes back, and shares what it
// knows with the bar widget through a plugin global variable ("state").
//
// Reading upsc, the NUT status flags, the power-state tracking and the charge
// history are adapted from DMS UPS Monitor by acmagn (MIT, see LICENSE here).
PluginComponent {
    id: root

    function t(s) {
        return I18n.trFor("oniUps", s);
    }

    // ── Settings (DMS Settings → Plugins → Battery backup) ──
    readonly property string device: {
        const d = String(pluginData.device || "").trim();
        return /^[A-Za-z0-9_.:@\[\]-]+$/.test(d) ? d : "ups@localhost";
    }
    readonly property bool notifyPowerOut: pluginData.notifyPowerOut ?? true
    readonly property bool notifyLow: pluginData.notifyLow ?? true
    readonly property bool notifyPowerBack: pluginData.notifyPowerBack ?? true
    readonly property int lowCharge: Math.max(5, Math.min(90, pluginData.lowCharge ?? 30))

    // ── How often we ask ──
    readonly property int mainsPollMs: 10000     // on wall power
    readonly property int batteryPollMs: 3000    // on battery: notice changes quickly
    readonly property int absentPollMs: 30000    // no UPS set up: just check now and then
    readonly property int confirmMs: 5000        // a blip shorter than this says nothing
    readonly property int historyHours: 24

    // ── What we know ──
    property string status: "none"   // none: no UPS set up | ok: talking to it | lost: it stopped answering
    property bool seen: false        // it answered at least once since the shell started
    property string message: ""
    property var ups: ({})   // the last upsc reading, key → value
    property string source: ""   // "nut" or "upower": who answered last
    property real updated: 0

    // Kept in DMS plugin state (~/.local/state/dms/plugins/oniUps_state.json)
    // so a shell restart in the middle of a power cut doesn't notify twice.
    property real outageStart: 0
    property bool outageNotified: false
    property bool lowNotified: false
    property var lastOutage: null
    property var history: []
    property int outageNotifyId: 0

    readonly property int pollMs: status !== "ok" ? (seen ? mainsPollMs : absentPollMs) : (has("OB") ? batteryPollMs : mainsPollMs)

    function has(flag) {
        return (String(ups["ups.status"] || "")).split(/\s+/).indexOf(flag) >= 0;
    }

    function num(key) {
        const v = parseFloat(ups[key]);
        return isFinite(v) ? v : -1;
    }

    function stateGet(key, def) {
        return pluginService ? pluginService.loadPluginState("oniUps", key, def) : def;
    }

    function stateSet(key, value) {
        if (pluginService)
            pluginService.savePluginState("oniUps", key, value);
    }

    // ── Asking NUT ──
    function poll() {
        Proc.runCommand("oniUps.upsc", ["sh", "-c", "exec upsc \"$1\" 2>&1", "sh", root.device], (out, code) => root.handle(out || "", code), 50, 5000, root);
    }

    function parse(text) {
        const map = {};
        const lines = text.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const idx = lines[i].indexOf(":");
            if (idx <= 0)
                continue;
            map[lines[i].substring(0, idx).trim()] = lines[i].substring(idx + 1).trim();
        }
        return map;
    }

    // No NUT answer? UPower (always running) reads a USB battery backup without any setup:
    // charge, wall power or battery, time left. No load or power use. Only for the local
    // UPS: a remote one (the Battery backup name setting) needs NUT.
    function fromUPower() {
        if (root.device !== "ups@localhost")
            return null;
        const d = UPower.devices.values.find(x => x && x.ready && x.isPresent && x.type === UPowerDeviceType.Ups);
        if (!d)
            return null;
        const out = d.state === UPowerDeviceState.Discharging || d.state === UPowerDeviceState.Empty;
        const map = {
            "ups.status": out ? "OB DISCHRG" : (d.state === UPowerDeviceState.Charging ? "OL CHRG" : "OL"),
            "device.model": d.model || ""
        };
        if (d.percentage > 0)   // 0 means unknown
            map["battery.charge"] = String(Math.round(d.percentage * 100));
        if (d.timeToEmpty > 0)
            map["battery.runtime"] = String(Math.round(d.timeToEmpty));
        return map;
    }

    function handle(out, code) {
        let map = code === 0 ? parse(out) : {};
        let from = "nut";
        if (code !== 0 || !map["ups.status"]) {
            const up = fromUPower();
            if (up) {
                map = up;
                from = "upower";
            }
        }
        if (!map["ups.status"]) {
            const msg = out.replace(/\s+/g, " ").trim();
            // Not set up (yet): NUT isn't running or has no UPS by that name.
            const notSetUp = code === 127 || /Connection (refused|failure)|Unknown UPS|No such host/i.test(msg);
            if (notSetUp && !root.seen) {
                root.status = "none";
                root.message = "";
            } else {
                root.status = "lost";
                root.message = code === 127 && root.source !== "upower" ? t("upsc is missing. Install nut-client.") : t("No signal from the battery backup. Check its USB cable.");
                if (msg)
                    console.info("oniUps: upsc", root.device, "exit", code, ":", msg);
            }
            root.publish();
            return;
        }
        root.ups = map;
        root.source = from;
        root.status = "ok";
        root.seen = true;
        root.message = "";
        root.updated = Date.now();
        root.track();
        root.record();
        root.publish();
    }

    // ── Power out, power back, low battery ──
    readonly property int charge: num("battery.charge") >= 0 ? Math.round(num("battery.charge")) : -1
    readonly property int runtime: num("battery.runtime") >= 0 ? Math.round(num("battery.runtime")) : -1
    readonly property bool isLow: has("LB") || (charge >= 0 && charge <= lowCharge)

    // True once this shell has seen the current power cut itself. A cut that
    // ended while the shell was off (logged out, restarting) ends quietly.
    property bool seenThisOutage: false

    function track() {
        const now = Date.now();
        if (has("OB")) {
            seenThisOutage = true;
            if (!outageStart) {
                outageStart = now;
                outageNotified = false;
                lowNotified = false;
                outageNotifyId = 0;
                stateSet("notifyId", 0);
                stateSet("outageStart", outageStart);
                stateSet("outageNotified", false);
                stateSet("lowNotified", false);
                confirmTimer.restart();
            }
            // Wait a few seconds first, so a short flicker says nothing.
            if (now - outageStart < confirmMs)
                return;
            if (!outageNotified) {
                outageNotified = true;
                stateSet("outageNotified", true);
                if (notifyPowerOut && !isLow)
                    notify(t("Power is out"), runtime > 0 ? t("Your battery backup is running this computer, with about %1 left. Save your work when you can.").arg(formatDuration(runtime)) : t("Your battery backup is running this computer. Save your work when you can."), "normal", "battery-level-50-symbolic");
            }
            if (isLow && !lowNotified) {
                lowNotified = true;
                stateSet("lowNotified", true);
                if (notifyLow)
                    notify(t("Battery backup is low"), (charge >= 0 ? t("%1% left.").arg(charge) : t("Almost empty.")) + (runtime > 0 ? " " + t("About %1 to go.").arg(formatDuration(runtime)) : "") + " " + t("Save your work now."), "critical", "battery-level-10-symbolic");
            }
            return;
        }
        if (!outageStart)
            return;
        if (outageNotified) {
            lastOutage = {
                "start": outageStart,
                "end": seenThisOutage ? now : 0
            };
            stateSet("lastOutage", lastOutage);
            if (seenThisOutage && notifyPowerBack && outageNotifyId > 0)   // only if we said the power went out
                notify(t("Power is back"), t("The power was out for %1. Your battery backup is charging again.").arg(formatDuration(Math.round((now - outageStart) / 1000))), "low", "ac-adapter-symbolic", true);
        }
        outageStart = 0;
        outageNotified = false;
        lowNotified = false;
        seenThisOutage = false;
        outageNotifyId = 0;
        stateSet("outageStart", 0);
        stateSet("outageNotified", false);
        stateSet("lowNotified", false);
        stateSet("notifyId", 0);
    }

    Timer {
        id: confirmTimer
        interval: root.confirmMs + 200
        onTriggered: root.poll()
    }

    // One notification per power cut: "low" and "power is back" replace
    // "power is out" in place, so the list doesn't fill up.
    function notify(title, body, urgency, icon, last) {
        const cmd = ["notify-send", "--print-id", "--app-name=" + t("Battery backup"), "--icon=" + icon, "--urgency=" + urgency];
        if (outageNotifyId > 0)
            cmd.push("--replace-id=" + outageNotifyId);
        cmd.push(title, body);
        if (last) {
            outageNotifyId = 0;
            stateSet("notifyId", 0);
        }
        Proc.runCommand("oniUps.notify", cmd, (out, code) => {
            const id = parseInt(String(out).trim(), 10);
            if (!last && code === 0 && id > 0) {
                root.outageNotifyId = id;
                root.stateSet("notifyId", id);
            }
        }, 0, 5000, root);
    }

    // ── Charge history for the popout's little graph ──
    function record() {
        const now = Date.now();
        if (charge < 0)
            return;
        const cutoff = now - historyHours * 3600 * 1000;
        let h = history.filter(p => p && p.t >= cutoff);
        const last = h.length ? h[h.length - 1] : null;
        const changed = !last || last.c !== charge;
        const due = !last || now - last.t >= (changed ? 60000 : 600000);
        if (!due && h.length === history.length)
            return;
        if (due)
            h.push({
                "t": now,
                "c": charge
            });
        history = h;
        stateSet("history", h);
    }

    // DMS's own words for hours and minutes
    function formatDuration(sec) {
        return sec < 60 ? t("less than a minute") : I18n.duration(Math.round(sec / 60) * 60);
    }

    // ── Share with the bar widget ──
    function publish() {
        const realpower = num("ups.realpower");
        const nominal = num("ups.realpower.nominal");
        const load = num("ups.load");
        PluginService.setGlobalVar("oniUps", "state", {
            "status": status,
            "seen": seen,
            "message": message,
            "device": device,
            "source": source,
            "raw": String(ups["ups.status"] || ""),
            "onBattery": status === "ok" && has("OB"),
            "charging": status === "ok" && has("CHRG"),
            "low": status === "ok" && has("OB") && isLow,
            "replaceBattery": status === "ok" && has("RB"),
            "overload": status === "ok" && has("OVER"),
            "shuttingDown": status === "ok" && (has("FSD") || has("SD")),
            "charge": status === "ok" ? charge : -1,
            "runtime": status === "ok" ? runtime : -1,
            "load": status === "ok" ? load : -1,
            "watts": status !== "ok" ? -1 : (realpower >= 0 ? realpower : (load >= 0 && nominal > 0 ? load * nominal / 100 : -1)),
            "inputVoltage": status === "ok" ? num("input.voltage") : -1,
            "name": [ups["device.mfr"] || ups["ups.mfr"] || "", ups["device.model"] || ups["ups.model"] || ""].filter(Boolean).join(" "),
            "outageStart": outageStart,
            "lastOutage": lastOutage,
            "history": history,
            "updated": updated
        });
    }

    Timer {
        id: pollTimer
        interval: root.pollMs
        repeat: true
        running: true
        onTriggered: root.poll()
    }

    onPollMsChanged: pollTimer.restart()
    onDeviceChanged: {
        seen = false;
        poll();
    }
    onLowChargeChanged: if (status === "ok") publish()

    // The widget asks for a fresh reading when its popout opens.
    Connections {
        target: PluginService
        function onGlobalVarChanged(changedId, varName) {
            if (changedId === "oniUps" && varName === "refresh")
                root.poll();
        }
    }

    IpcHandler {
        target: "oniUps"

        // dms ipc call oniUps status
        function status(): string {
            return JSON.stringify(PluginService.getGlobalVar("oniUps", "state", {}));
        }

        // dms ipc call oniUps refresh
        function refresh(): string {
            root.poll();
            return "ok";
        }
    }

    Component.onCompleted: {
        outageStart = stateGet("outageStart", 0) || 0;
        outageNotified = stateGet("outageNotified", false) === true;
        lowNotified = stateGet("lowNotified", false) === true;
        outageNotifyId = stateGet("notifyId", 0) || 0;
        lastOutage = stateGet("lastOutage", null);
        const h = stateGet("history", []);
        history = Array.isArray(h) ? h : [];
        publish();
        Qt.callLater(poll);
    }
}
