import QtQuick
import Quickshell
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

// DMS saves each choice in ~/.config/dms/plugin_settings.json ("oniGestures").
// /usr/share/oni-blue/hypr/gestures.lua reads them; the defaults here must match
// the ones there. After a change Hyprland reloads its config, so it works at once.
PluginSettings {
    id: root
    pluginId: "oniGestures"

    property Timer reloadTimer: Timer {
        interval: 400
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }
    onSettingChanged: reloadTimer.restart()

    StyledText {
        width: parent.width
        text: "Pick what each touchpad gesture does. Changes work right away. Two-finger scrolling, tapping and right-click are in Settings → Mouse & touchpad."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "swipe3h"
        label: "Three fingers left or right"
        description: "Like Spaces on a Mac."
        options: [
            { label: "Switch desktops", value: "desktops" },
            { label: "Off", value: "off" }
        ]
        defaultValue: "desktops"
    }

    SelectionSetting {
        settingKey: "swipe3up"
        label: "Three fingers up"
        description: "Like Mission Control on a Mac."
        options: [
            { label: "Overview of desktops and windows", value: "overview" },
            { label: "All apps", value: "launcher" },
            { label: "Show an empty desktop", value: "desktop" },
            { label: "Window full screen", value: "fullscreen" },
            { label: "Off", value: "off" }
        ]
        defaultValue: "overview"
    }

    SelectionSetting {
        settingKey: "swipe3down"
        label: "Three fingers down"
        options: [
            { label: "Close the overview", value: "closeOverview" },
            { label: "Show an empty desktop", value: "desktop" },
            { label: "Off", value: "off" }
        ]
        defaultValue: "closeOverview"
    }

    SelectionSetting {
        settingKey: "pinchIn"
        label: "Pinch in with thumb and three fingers"
        description: "Like Launchpad on a Mac."
        options: [
            { label: "All apps", value: "launcher" },
            { label: "Overview of desktops and windows", value: "overview" },
            { label: "Off", value: "off" }
        ]
        defaultValue: "launcher"
    }

    SelectionSetting {
        settingKey: "pinchOut"
        label: "Spread out with thumb and three fingers"
        description: "Like Show Desktop on a Mac."
        options: [
            { label: "Show an empty desktop", value: "desktop" },
            { label: "Overview of desktops and windows", value: "overview" },
            { label: "Off", value: "off" }
        ]
        defaultValue: "desktop"
    }

    SelectionSetting {
        settingKey: "swipe4h"
        label: "Four fingers left or right"
        description: "Not used while three-finger drag is on."
        options: [
            { label: "Off", value: "off" },
            { label: "Switch desktops", value: "desktops" }
        ]
        defaultValue: "off"
    }

    SelectionSetting {
        settingKey: "swipe4up"
        label: "Four fingers up"
        description: "Not used while three-finger drag is on."
        options: [
            { label: "Off", value: "off" },
            { label: "Overview of desktops and windows", value: "overview" },
            { label: "All apps", value: "launcher" },
            { label: "Show an empty desktop", value: "desktop" },
            { label: "Window full screen", value: "fullscreen" }
        ]
        defaultValue: "off"
    }

    SelectionSetting {
        settingKey: "swipe4down"
        label: "Four fingers down"
        description: "Not used while three-finger drag is on."
        options: [
            { label: "Off", value: "off" },
            { label: "Close the overview", value: "closeOverview" },
            { label: "Show an empty desktop", value: "desktop" }
        ]
        defaultValue: "off"
    }

    ToggleSetting {
        settingKey: "drag3"
        label: "Three-finger drag"
        description: "Move windows and select text by sliding three fingers, as on a Mac. The three-finger swipes above then use four fingers."
        defaultValue: false
    }

    SliderSetting {
        settingKey: "distance"
        label: "Swipe distance"
        description: "How far you swipe to reach the next desktop. Shorter is quicker."
        minimum: 100
        maximum: 600
        defaultValue: 300
        unit: "px"
    }

    ToggleSetting {
        settingKey: "createNew"
        label: "New desktop past the last one"
        description: "Swipe past your last desktop to start an empty one."
        defaultValue: true
    }

    StyledText {
        width: parent.width
        text: "Want something else? Your own hl.gesture lines in ~/.config/hypr/dms/binds-user.lua win over these."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
}
