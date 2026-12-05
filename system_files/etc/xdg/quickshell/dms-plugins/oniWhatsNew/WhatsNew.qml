import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Common
import qs.Modules.Plugins

// Oni Blue's release notes in a DMS window. /usr/libexec/oni-blue/whats-new decides what
// to show (new since your last update, waiting for a restart, earlier) and writes it to
// ~/.cache/oni-blue/whats-new.json; `dms ipc call oniWhatsNew open` shows it.
PluginComponent {
    id: root

    property var view: null              // the file's contents
    property bool shown: false           // the window exists
    property bool open: false            // showing (drives the animation)
    property var targetScreen: null

    FileView {
        id: file
        path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/oni-blue/whats-new.json"
        // Every open reads the file whats-new just wrote: block on reloads too, not
        // only the first load (blockLoading), or text() returns the old copy
        blockAllReads: true
        printErrors: false
    }

    function load() {
        file.reload();
        try {
            view = JSON.parse(file.text());
        } catch (e) {
            view = null;
        }
    }

    function focusedScreen() {
        const m = Hyprland.focusedMonitor;
        const name = m ? m.name : "";
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) {
            if (list[i].name === name)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    function show() {
        load();
        unmap.stop();
        targetScreen = focusedScreen();
        shown = true;
        open = true;
    }

    function hide() {
        open = false;
        unmap.restart();
    }

    Timer {
        id: unmap
        interval: 220
        onTriggered: root.shown = false
    }

    LazyLoader {
        active: root.shown && root.targetScreen !== null

        WhatsNewWindow {
            screen: root.targetScreen
            view: root.view
            shown: root.open
            onCloseRequested: root.hide()
        }
    }

    // dms ipc call oniWhatsNew open | close
    IpcHandler {
        target: "oniWhatsNew"

        function open(): string {
            root.show();
            return "WHATS_NEW_OPEN";
        }

        function close(): string {
            root.hide();
            return "WHATS_NEW_CLOSED";
        }
    }
}
