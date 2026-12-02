import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import qs.Modules.Plugins

// Gestures: the touchpad's swipes and pinches, chosen in DMS Settings → Plugins →
// Gestures (GesturesSettings.qml). Hyprland does the gestures itself:
// /usr/share/oni-blue/hypr/gestures.lua reads this plugin's choices from DMS's
// plugin_settings.json at every config load. DMS itself is not changed.
//
// The Presets app (/usr/libexec/oni-blue/presets) sets a whole style at once through
// `dms ipc call oniGestures set <key> <value>`: DMS saves it, as the settings page
// does. Only the keys and values the page offers are accepted.
PluginComponent {
    id: root

    // Keep the same as GesturesSettings.qml and GESTURES in the presets helper
    readonly property var allowed: ({
            "swipe3h": ["desktops", "switchApps", "off"],
            "swipe3up": ["overview", "launcher", "desktop", "fullscreen", "off"],
            "swipe3down": ["closeOverview", "desktop", "off"],
            "swipe4h": ["off", "desktops", "switchApps"],
            "swipe4up": ["off", "overview", "launcher", "desktop", "fullscreen"],
            "swipe4down": ["off", "closeOverview", "desktop"],
            "pinchIn": ["launcher", "overview", "off"],
            "pinchOut": ["desktop", "overview", "off"]
        })

    Timer {
        id: reloadTimer
        interval: 600
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }

    IpcHandler {
        target: "oniGestures"

        // dms ipc call oniGestures ping
        function ping(): string {
            return "ONI_GESTURES_OK";
        }

        // dms ipc call oniGestures get swipe3h
        function get(key: string): string {
            if (!root.allowed[key])
                return "ONI_GESTURES_UNKNOWN_KEY";
            return "ONI_GESTURES_OK " + PluginService.loadPluginData("oniGestures", key, "");
        }

        // dms ipc call oniGestures set swipe3h switchApps
        function set(key: string, value: string): string {
            const values = root.allowed[key];
            if (!values)
                return "ONI_GESTURES_UNKNOWN_KEY";
            if (!values.includes(value))
                return "ONI_GESTURES_BAD_VALUE";
            PluginService.savePluginData("oniGestures", key, value);
            reloadTimer.restart();
            return "ONI_GESTURES_OK";
        }
    }
}
