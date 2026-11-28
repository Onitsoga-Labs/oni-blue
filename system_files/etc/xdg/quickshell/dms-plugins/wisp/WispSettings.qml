import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "wisp"

    StyledText {
        width: parent.width
        text: "A small glowing note when a shortcut opens something, so a slow app never looks like a missed key. It clears when the window shows up."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "scope"
        label: "Which shortcuts"
        description: "Apps only: shortcuts that start an app, like Super+B or Super+T. Every shortcut also flashes for the launcher, screenshots and the rest."
        options: [
            { label: "Apps only", value: "apps" },
            { label: "Every shortcut", value: "all" }
        ]
        defaultValue: "apps"
    }

    SelectionSetting {
        settingKey: "position"
        label: "Where it shows"
        options: [
            { label: "Top", value: "top" },
            { label: "Center", value: "center" },
            { label: "Bottom", value: "bottom" }
        ]
        defaultValue: "top"
    }

    SelectionSetting {
        settingKey: "size"
        label: "Size"
        options: [
            { label: "Small", value: "small" },
            { label: "Normal", value: "normal" },
            { label: "Large", value: "large" }
        ]
        defaultValue: "normal"
    }

    ToggleSetting {
        settingKey: "showKeys"
        label: "Show the keys you pressed"
        description: "Little keycaps, like Super + B. A handy way to learn shortcuts."
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showDone"
        label: "Show a check when it's open"
        description: "Off: the note just fades out when the window appears."
        defaultValue: true
    }

    SliderSetting {
        settingKey: "timeout"
        label: "Give up after"
        description: "If no window shows up by then, the note goes away."
        defaultValue: 12
        minimum: 3
        maximum: 30
        unit: " s"
    }

    StyledText {
        width: parent.width
        text: "To turn Wisp off, switch it off in the plugin list."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
}
