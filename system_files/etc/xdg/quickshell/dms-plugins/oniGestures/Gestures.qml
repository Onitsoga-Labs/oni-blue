import QtQuick
import qs.Modules.Plugins

// Gestures: the touchpad's swipes and pinches, chosen in DMS Settings → Plugins →
// Gestures (GesturesSettings.qml). Hyprland does the gestures itself:
// /usr/share/oni-blue/hypr/gestures.lua reads this plugin's choices from DMS's
// plugin_settings.json at every config load. Nothing runs here; DMS needs a
// component for every plugin. DMS itself is not changed.
PluginComponent {
    id: root
}
