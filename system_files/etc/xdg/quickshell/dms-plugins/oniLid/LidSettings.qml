import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniLid"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniLid", s);
    }

    readonly property var choices: [
        { label: root.t("Sleep"), value: "sleep" },
        { label: root.t("Keep running"), value: "run" }
    ]

    SelectionSetting {
        settingKey: "onBattery"
        label: root.t("Closing the lid on battery")
        description: root.t("Keep running still locks the screen if Lock before suspend is on, and idle sleep still applies.")
        options: root.choices
        defaultValue: "sleep"
    }

    SelectionSetting {
        settingKey: "pluggedIn"
        label: root.t("Closing the lid while plugged in")
        description: root.t("Closing the lid turns off the laptop screen. With another screen connected, the computer never sleeps and your windows move to that screen.")
        options: root.choices
        defaultValue: "sleep"
    }
}
