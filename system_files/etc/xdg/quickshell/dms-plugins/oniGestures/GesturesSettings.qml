import QtQuick
import Quickshell
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

// DMS saves each choice in ~/.config/dms/plugin_settings.json ("oniGestures").
// /usr/share/oni-blue/hypr/gestures.lua reads them; the defaults here must match
// the ones there. After a change Hyprland reloads its config, so it works at once.
// The Presets app sets a whole style through this plugin's IPC (Gestures.qml).
PluginSettings {
    id: root
    pluginId: "oniGestures"

    // Arabic, Persian and Hebrew read right to left: the page mirrors, like DMS's
    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniGestures", s);
    }

    property Timer reloadTimer: Timer {
        interval: 400
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }
    onSettingChanged: reloadTimer.restart()

    StyledText {
        width: parent.width
        text: root.t("Pick what each touchpad gesture does. Changes work right away. Two-finger scrolling, tapping and right-click are in Settings → Mouse & touchpad.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "swipe3h"
        label: root.t("Three fingers left or right")
        description: root.t("Like Spaces on a Mac.")
        options: [
            { label: root.t("Switch desktops"), value: "desktops" },
            { label: root.t("Switch apps"), value: "switchApps" },
            { label: root.t("Off"), value: "off" }
        ]
        defaultValue: "desktops"
    }

    SelectionSetting {
        settingKey: "swipe3up"
        label: root.t("Three fingers up")
        description: root.t("Like Mission Control on a Mac.")
        options: [
            { label: root.t("Overview of desktops and windows"), value: "overview" },
            { label: root.t("All apps"), value: "launcher" },
            { label: root.t("Show an empty desktop"), value: "desktop" },
            { label: root.t("Window full screen"), value: "fullscreen" },
            { label: root.t("Off"), value: "off" }
        ]
        defaultValue: "overview"
    }

    SelectionSetting {
        settingKey: "swipe3down"
        label: root.t("Three fingers down")
        options: [
            { label: root.t("Close the overview"), value: "closeOverview" },
            { label: root.t("Show an empty desktop"), value: "desktop" },
            { label: root.t("Off"), value: "off" }
        ]
        defaultValue: "closeOverview"
    }

    SelectionSetting {
        settingKey: "pinchIn"
        label: root.t("Pinch in with thumb and three fingers")
        description: root.t("Like Launchpad on a Mac.")
        options: [
            { label: root.t("All apps"), value: "launcher" },
            { label: root.t("Overview of desktops and windows"), value: "overview" },
            { label: root.t("Off"), value: "off" }
        ]
        defaultValue: "launcher"
    }

    SelectionSetting {
        settingKey: "pinchOut"
        label: root.t("Spread out with thumb and three fingers")
        description: root.t("Like Show Desktop on a Mac.")
        options: [
            { label: root.t("Show an empty desktop"), value: "desktop" },
            { label: root.t("Overview of desktops and windows"), value: "overview" },
            { label: root.t("Off"), value: "off" }
        ]
        defaultValue: "desktop"
    }

    SelectionSetting {
        settingKey: "swipe4h"
        label: root.t("Four fingers left or right")
        description: root.t("Not used while three-finger drag is on.")
        options: [
            { label: root.t("Off"), value: "off" },
            { label: root.t("Switch desktops"), value: "desktops" },
            { label: root.t("Switch apps"), value: "switchApps" }
        ]
        defaultValue: "off"
    }

    SelectionSetting {
        settingKey: "swipe4up"
        label: root.t("Four fingers up")
        description: root.t("Not used while three-finger drag is on.")
        options: [
            { label: root.t("Off"), value: "off" },
            { label: root.t("Overview of desktops and windows"), value: "overview" },
            { label: root.t("All apps"), value: "launcher" },
            { label: root.t("Show an empty desktop"), value: "desktop" },
            { label: root.t("Window full screen"), value: "fullscreen" }
        ]
        defaultValue: "off"
    }

    SelectionSetting {
        settingKey: "swipe4down"
        label: root.t("Four fingers down")
        description: root.t("Not used while three-finger drag is on.")
        options: [
            { label: root.t("Off"), value: "off" },
            { label: root.t("Close the overview"), value: "closeOverview" },
            { label: root.t("Show an empty desktop"), value: "desktop" }
        ]
        defaultValue: "off"
    }

    ToggleSetting {
        settingKey: "drag3"
        label: root.t("Three-finger drag")
        description: root.t("Move windows and select text by sliding three fingers, as on a Mac. The three-finger swipes above then use four fingers.")
        defaultValue: false
    }

    SliderSetting {
        settingKey: "distance"
        label: root.t("Swipe distance")
        description: root.t("How far you swipe to reach the next desktop. Shorter is quicker.")
        minimum: 100
        maximum: 600
        defaultValue: 300
        unit: "px"
    }

    ToggleSetting {
        settingKey: "createNew"
        label: root.t("New desktop past the last one")
        description: root.t("Swipe past your last desktop to start an empty one.")
        defaultValue: true
    }

    StyledText {
        width: parent.width
        text: root.t("Want something else? Your own hl.gesture lines in ~/.config/hypr/dms/binds-user.lua win over these.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
}
