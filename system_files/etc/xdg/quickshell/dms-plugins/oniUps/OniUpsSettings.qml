import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniUps"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniUps", s);
    }

    StyledText {
        width: parent.width
        text: root.t("Shows your battery backup (UPS) in the bar and tells you when the power goes out. One plugged in by USB shows up by itself. For its load and power use, and a safe shutdown before its battery runs out, run oni-setup-ups in a terminal.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    ToggleSetting {
        settingKey: "notifyPowerOut"
        label: root.t("Tell me when the power goes out")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "notifyPowerBack"
        label: root.t("Tell me when the power comes back")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "notifyLow"
        label: root.t("Warn me when its battery runs low")
        defaultValue: true
    }

    SliderSetting {
        settingKey: "lowCharge"
        label: root.t("Low battery at")
        description: root.t("The warning comes at this charge, or sooner if the battery backup says it's low.")
        defaultValue: 30
        minimum: 5
        maximum: 90
        unit: "%"
    }

    ToggleSetting {
        settingKey: "showChargeOnMains"
        label: root.t("Show the charge on wall power")
        description: root.t("Off: just a small plug icon until the power goes out.")
        defaultValue: false
    }

    StringSetting {
        settingKey: "device"
        label: root.t("Battery backup name")
        description: root.t("Leave as it is unless your UPS is on another computer. Example: myups@192.168.1.10")
        placeholder: "ups@localhost"
        defaultValue: "ups@localhost"
    }
}
