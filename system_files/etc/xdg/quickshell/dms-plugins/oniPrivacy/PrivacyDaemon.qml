import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Common
import qs.Services
import qs.Modules.Plugins

// Oni Blue Privacy controls, the heart: one instance for the whole shell.
// It sees which apps use the microphones, cameras and screen, mutes every
// microphone, switches the camera off and on (camera-switch: a black picture for
// apps, the USB camera detached), stops screen shares and closes apps.
// The bar widget (PrivacyWidget.qml) shows it; so does `dms ipc call oni-privacy`.
// DMS itself is not changed. docs/MAINTAINING.md -> Privacy controls.
PluginComponent {
    id: root

    readonly property string blackName: "oni-camera-off"
    readonly property string cameraTool: "/usr/libexec/oni-blue/camera"
    readonly property string switchTool: "/usr/libexec/oni-blue/camera-switch"
    readonly property string appsTool: "/usr/libexec/oni-blue/privacy-apps"

    // ── What PipeWire knows ──
    readonly property var nodes: Pipewire.ready ? Pipewire.nodes.values.filter(n => !!n) : []

    // Microphones: every input device (built-in, headset, USB, virtual)
    readonly property var mics: nodes.filter(n => n.audio && !n.isStream && !n.isSink)
    // Apps reading video. Quickshell doesn't count these as streams (isStream is false),
    // so go by media.class, as DMS's PrivacyService does.
    readonly property var videoStreams: nodes.filter(n => prop(n, "media.class") === "Stream/Input/Video")

    PwObjectTracker {
        objects: root.mics.concat(root.videoStreams)
    }

    function prop(n, k) {
        return n?.properties?.[k] ?? "";
    }

    function isCamera(n) {
        // A camera is a video source; apps' streams say media.role Camera too
        if (!n || n.name === blackName || !prop(n, "media.class").startsWith("Video/Source"))
            return false;
        const api = prop(n, "device.api");
        return api === "v4l2" || api === "libcamera" || prop(n, "media.role") === "Camera";
    }

    // An app's name and process, from its PipeWire stream. A Flatpak app's process id
    // is the one inside its sandbox, so it's closed by its app id instead.
    function appOf(n) {
        const flatpak = prop(n, "pipewire.access.portal.app_id");
        const raw = prop(n, "application.name") || n.description || n.name || "";
        const entry = flatpak ? DesktopEntries.byId(flatpak) : DesktopEntries.heuristicLookup(prop(n, "application.process.binary") || raw);
        return {
            "id": n.id,
            "name": entry?.name || raw,
            "pid": flatpak ? 0 : parseInt(prop(n, "application.process.id")) || 0,
            "app": flatpak
        };
    }

    // Which source each app's video comes from. Quickshell's Pipewire.links stays empty
    // for video, so ask pw-dump: only while an app reads video, every 2 s.
    property var videoLinks: ({})    // stream id -> [source node ids]

    function peersOf(stream) {
        return (videoLinks[stream.id] || []).map(id => nodes.find(n => n.id === id)).filter(n => !!n);
    }

    onVideoStreamsChanged: {
        if (videoStreams.length > 0)
            Qt.callLater(refreshLinks);
        else
            videoLinks = {};
    }

    function refreshLinks() {
        if (!linksProc.running)
            linksProc.running = true;
    }

    Timer {
        interval: 2000
        running: root.videoStreams.length > 0
        repeat: true
        onTriggered: root.refreshLinks()
    }

    Process {
        id: linksProc
        command: ["sh", "-c", "pw-dump | jq -c '[.[] | select(.type == \"PipeWire:Interface:Link\") | [.info[\"output-node-id\"], .info[\"input-node-id\"]]]'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const map = {};
                    for (const [from, to] of JSON.parse(text)) {
                        map[to] = map[to] || [];
                        if (!map[to].includes(from))
                            map[to].push(from);
                    }
                    if (JSON.stringify(map) !== JSON.stringify(root.videoLinks))
                        root.videoLinks = map;
                } catch (e) {}
            }
        }
    }

    // ── Microphones ──
    readonly property bool micsMuted: mics.length > 0 && mics.every(n => n.audio?.muted === true)
    readonly property var micApps: nodes.filter(n => prop(n, "media.class") === "Stream/Input/Audio" && !PrivacyService.looksLikeSystemVirtualMic(n)).map(appOf)

    // Mute keeps holding: a microphone plugged in while they're muted is muted too.
    // Unmuting one somewhere else (DMS's audio panel) ends it.
    property bool keepMuted: false
    property var knownMics: ({})

    function setMics(muted) {
        keepMuted = muted;
        PluginService.savePluginState(pluginId, "micsMuted", muted);
        for (const n of mics)
            if (n.ready && n.audio)
                n.audio.muted = muted;
        knownMics = {};
        syncMics();
    }

    function syncMics() {
        const seen = {};
        for (const n of mics) {
            if (!n.ready || !n.audio)
                continue;
            const was = knownMics[n.id];
            if (was === undefined || was === "muting") {
                if (keepMuted && !n.audio.muted) {
                    n.audio.muted = true;
                    seen[n.id] = "muting";
                    continue;
                }
            } else if (keepMuted && !n.audio.muted) {
                keepMuted = false;
                PluginService.savePluginState(pluginId, "micsMuted", false);
            }
            seen[n.id] = true;
        }
        knownMics = seen;
    }

    onMicsChanged: syncMics()

    Repeater {
        model: root.mics
        delegate: Item {
            required property var modelData
            Connections {
                target: modelData
                function onReadyChanged() { root.syncMics(); }
            }
            Connections {
                target: modelData.audio
                ignoreUnknownSignals: true
                function onMutedChanged() { root.syncMics(); }
            }
        }
    }

    // ── Camera and screen shares (apps that use them through PipeWire) ──
    readonly property var videoUse: {
        const cams = [], shares = [];
        for (const s of videoStreams) {
            if (prop(s, "media.class") !== "Stream/Input/Video")
                continue;
            for (const p of peersOf(s)) {
                const a = appOf(s);
                if (p.name === blackName || isCamera(p)) {
                    a.black = p.name === blackName;
                    cams.push(a);
                } else {
                    a.source = p.id;
                    shares.push(a);
                }
                break;
            }
        }
        return {
            "cams": cams,
            "shares": shares
        };
    }
    readonly property bool hasCamera: nodes.some(n => isCamera(n)) || cameraStatus.detached.length > 0

    // Camera off: the system remembers it (/var/lib/oni-blue/camera-off), for every account
    property bool cameraOff: false
    property var cameraStatus: ({ "off": false, "detached": [], "kept": [] })
    property var directApps: []           // apps holding a camera open directly (Chrome, Zoom)
    property bool switching: false
    property string switchError: ""
    property bool popoutOpen: PluginService.globalVars[pluginId]?.popoutOpen === true

    FileView {
        id: offFile
        path: "/var/lib/oni-blue/camera-off"
        blockLoading: false
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.cameraOff = true
        onLoadFailed: root.cameraOff = false
    }

    // The file appears from another process: look again now and then (no process)
    Timer {
        interval: 4000
        running: true
        repeat: true
        onTriggered: offFile.reload()
    }

    // Who holds a camera open directly: while the popout is open, or while the camera is
    // off and an app found that way still has one or a camera couldn't be detached.
    // Otherwise there's nothing to find (a detached camera can't be opened).
    Timer {
        interval: 3000
        running: root.popoutOpen || (root.cameraOff && (root.directApps.length > 0 || root.cameraStatus.kept.length > 0))
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshDirect()
    }

    onCameraOffChanged: refreshStatus()
    // Later: clearing directApps here changes the state global var, which popoutOpen
    // is bound to (a binding loop in DMS's log)
    onPopoutOpenChanged: Qt.callLater(refreshStatus)

    function refreshDirect() {
        if (!directProc.running)
            directProc.running = true;
    }

    // With the camera on and the popout closed, nobody looks: forget what was seen
    function refreshStatus() {
        if (!statusProc.running)
            statusProc.running = true;
        if (!cameraOff && !popoutOpen)
            directApps = [];
    }

    Process {
        id: statusProc
        command: [root.cameraTool, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s = JSON.parse(text);
                    root.cameraStatus = {
                        "off": !!s.off,
                        "detached": s.detached || [],
                        "kept": s.kept || []
                    };
                } catch (e) {}
            }
        }
    }

    Process {
        id: directProc
        command: [root.appsTool, "users"]
        stdout: StdioCollector {
            onStreamFinished: {
                // A look that ends after the popout closed (camera on) isn't kept
                if (!root.cameraOff && !root.popoutOpen) {
                    root.directApps = [];
                    return;
                }
                try {
                    root.directApps = JSON.parse(text).map(a => {
                        const entry = DesktopEntries.heuristicLookup(a.name);
                        return {
                            "pid": a.pid,
                            "name": entry?.name || a.name
                        };
                    });
                } catch (e) {
                    root.directApps = [];
                }
            }
        }
    }

    function setCamera(off) {
        if (switching || off === cameraOff)
            return false;
        switching = true;
        switchError = "";
        switchProc.wantOff = off;
        switchProc.command = [switchTool, off ? "off" : "on"];
        switchProc.running = true;
        return true;
    }

    Process {
        id: switchProc
        property bool wantOff: false
        stderr: StdioCollector {
            id: switchErr
        }
        onExited: code => {
            root.switching = false;
            if (code !== 0) {
                root.switchError = wantOff ? "off" : "on";
                console.warn("oniPrivacy: camera-switch", wantOff ? "off" : "on", "failed:", switchErr.text);
            }
            offFile.reload();
            root.refreshStatus();
            root.refreshDirect();
        }
    }

    // ── Screen shares and apps ──
    function stopShare(sourceId) {
        Quickshell.execDetached(["pw-cli", "destroy", String(sourceId)]);
    }

    // app: { pid } from privacy-apps users or a stream, or { app } for a Flatpak stream
    function closeApp(app) {
        if (app?.app)
            Quickshell.execDetached([appsTool, "close-app", app.app]);
        else if (app?.pid > 1)
            Quickshell.execDetached([appsTool, "close", String(app.pid)]);
    }

    // ── What the bar widget shows ──
    readonly property var state: ({
            "micsMuted": micsMuted,
            "hasMic": mics.length > 0,
            "micApps": micApps,
            "cameraOff": cameraOff,
            "hasCamera": hasCamera,
            "cameraApps": videoUse.cams,
            "directApps": directApps,
            "kept": cameraStatus.kept,
            "switching": switching,
            "switchError": switchError,
            "shares": videoUse.shares,
            "sharing": videoUse.shares.length > 0 || PrivacyService.screensharingActive
        })

    onStateChanged: PluginService.setGlobalVar(pluginId, "state", state)

    Ref {
        service: PrivacyService
    }

    Component.onCompleted: {
        keepMuted = PluginService.loadPluginState(pluginId, "micsMuted", false) === true;
        PluginService.setGlobalVar(pluginId, "state", state);
        syncMics();
        refreshStatus();
    }

    // ── dms ipc call oni-privacy <function> ──
    IpcHandler {
        target: "oni-privacy"

        // Everything as JSON
        function status(): string {
            return JSON.stringify(root.state);
        }

        // Apps reading video and where it comes from (for checking)
        function streams(): string {
            return JSON.stringify(root.videoStreams.map(s => ({
                        "id": s.id,
                        "name": s.name,
                        "from": root.peersOf(s).map(p => p.name)
                    })));
        }

        // mute, unmute or toggle every microphone
        function mics(action: string): string {
            const muted = action === "toggle" ? !root.micsMuted : action === "mute";
            if (action !== "toggle" && action !== "mute" && action !== "unmute")
                return "USE: mute | unmute | toggle";
            root.setMics(muted);
            return muted ? "MUTED" : "UNMUTED";
        }

        // off, on or toggle the camera
        function camera(action: string): string {
            const off = action === "toggle" ? !root.cameraOff : action === "off";
            if (action !== "toggle" && action !== "off" && action !== "on")
                return "USE: off | on | toggle";
            if (off === root.cameraOff)
                return off ? "OFF" : "ON";
            return root.setCamera(off) ? "SWITCHING" : "BUSY";
        }

        // Stop a screen share (its PipeWire source id, from status)
        function stopShare(id: string): string {
            root.stopShare(parseInt(id));
            return "STOPPED";
        }

        // Close the popout
        function close(): string {
            PluginService.setGlobalVar(root.pluginId, "closeRequest", Date.now());
            return "CLOSED";
        }

        // Open the popout on the bar
        function open(): string {
            PluginService.setGlobalVar(root.pluginId, "openRequest", Date.now());
            return "OPEN";
        }
    }
}
