import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniUps"

    StyledText {
        width: parent.width
        text: "Shows your battery backup (UPS) in the bar and tells you when the power goes out. It stays hidden until one is set up. To set one up, plug it in and run oni-setup-ups in a terminal."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    ToggleSetting {
        settingKey: "notifyPowerOut"
        label: "Tell me when the power goes out"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "notifyPowerBack"
        label: "Tell me when the power comes back"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "notifyLow"
        label: "Warn me when its battery runs low"
        defaultValue: true
    }

    SliderSetting {
        settingKey: "lowCharge"
        label: "Low battery at"
        description: "The warning comes at this charge, or sooner if the battery backup says it's low."
        defaultValue: 30
        minimum: 5
        maximum: 90
        unit: "%"
    }

    ToggleSetting {
        settingKey: "showChargeOnMains"
        label: "Show the charge on wall power"
        description: "Off: just a small plug icon until the power goes out."
        defaultValue: false
    }

    StringSetting {
        settingKey: "device"
        label: "Battery backup name"
        description: "Leave as it is unless your UPS is on another computer. Example: myups@192.168.1.10"
        placeholder: "ups@localhost"
        defaultValue: "ups@localhost"
    }
}
