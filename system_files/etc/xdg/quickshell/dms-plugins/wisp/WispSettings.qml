import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "wisp"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("wisp", s);
    }

    StyledText {
        width: parent.width
        text: root.t("A small glowing note that says what's opening when you press a shortcut, so a slow app never looks like a missed key. It fades away when the window shows up.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "scope"
        label: root.t("Which shortcuts")
        description: root.t("Apps only: shortcuts that start an app, like Super+B or Super+T. Every shortcut also flashes for the launcher, screenshots and the rest.")
        options: [
            { label: root.t("Apps only"), value: "apps" },
            { label: root.t("Every shortcut"), value: "all" }
        ]
        defaultValue: "apps"
    }

    SelectionSetting {
        settingKey: "position"
        label: root.t("Where it shows")
        options: [
            { label: root.t("Top"), value: "top" },
            { label: root.t("Center"), value: "center" },
            { label: root.t("Bottom"), value: "bottom" }
        ]
        defaultValue: "top"
    }

    SelectionSetting {
        settingKey: "size"
        label: root.t("Size")
        options: [
            { label: root.t("Small"), value: "small" },
            { label: root.t("Normal"), value: "normal" },
            { label: root.t("Large"), value: "large" }
        ]
        defaultValue: "normal"
    }

    ToggleSetting {
        settingKey: "showKeys"
        label: root.t("Show the keys you pressed")
        description: root.t("Little keycaps, like Super + B. A handy way to learn shortcuts.")
        defaultValue: true
    }

    SliderSetting {
        settingKey: "timeout"
        label: root.t("Give up after")
        description: root.t("If no window shows up by then, the note goes away.")
        defaultValue: 12
        minimum: 3
        maximum: 30
        unit: " s"
    }

    StyledText {
        width: parent.width
        text: root.t("To turn Wisp off, switch it off in the plugin list.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
}
