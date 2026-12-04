import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniAudio"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniAudio", s);
    }

    SelectionSetting {
        settingKey: "click"
        label: root.t("Click on the speaker")
        description: root.t("A right-click does the other one.")
        options: [
            { label: root.t("Show outputs and inputs"), value: "devices" },
            { label: root.t("Mute or unmute"), value: "mute" }
        ]
        defaultValue: "devices"
    }
}
