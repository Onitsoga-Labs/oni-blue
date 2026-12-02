import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniColorPicker"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniColorPicker", s);
    }

    StyledText {
        width: parent.width
        text: root.t("Press Super+Shift+C, then click anywhere on the screen. The color is copied and shown in a small card. Click a format on the card to copy that one instead.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "format"
        label: root.t("Copy as")
        description: root.t("The format you get after a pick.")
        options: [
            { label: "HEX  #4F8DF5", value: "hex" },
            { label: "RGB  rgb(79, 141, 245)", value: "rgb" },
            { label: "HSL  hsl(218, 89%, 64%)", value: "hsl" },
            { label: "OKLCH  oklch(65.3% 0.168 260.1)", value: "oklch" },
            { label: "HSV  hsv(218, 68%, 96%)", value: "hsv" },
            { label: "CMYK  cmyk(68%, 42%, 0%, 4%)", value: "cmyk" },
            { label: "Hyprland  rgb(4f8df5)", value: "hypr" }
        ]
        defaultValue: "hex"
    }

    ToggleSetting {
        settingKey: "lowercaseHex"
        label: root.t("Lowercase hex")
        description: root.t("#4f8df5 instead of #4F8DF5.")
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "autoCopy"
        label: root.t("Copy right away")
        description: root.t("Off: the card shows the color and you click a format to copy it.")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showCard"
        label: root.t("Show the card")
        description: root.t("Off: just a short note that it was copied.")
        defaultValue: true
    }

    SelectionSetting {
        settingKey: "cardPosition"
        label: root.t("Where the card shows")
        options: [
            { label: root.t("Top"), value: "top" },
            { label: root.t("Center"), value: "center" },
            { label: root.t("Bottom"), value: "bottom" }
        ]
        defaultValue: "top"
    }

    SliderSetting {
        settingKey: "cardSeconds"
        label: root.t("Hide the card after")
        description: root.t("It stays while the mouse is on it.")
        defaultValue: 6
        minimum: 2
        maximum: 20
        unit: " s"
    }

    SliderSetting {
        settingKey: "historySize"
        label: root.t("Recent colors to keep")
        description: root.t("0 keeps none.")
        defaultValue: 12
        minimum: 0
        maximum: 30
    }

    SelectionSetting {
        settingKey: "backend"
        label: root.t("Picker")
        description: root.t("The tool that reads the screen. Auto uses hyprpicker, or DMS's own picker if hyprpicker is missing.")
        options: [
            { label: root.t("Auto"), value: "auto" },
            { label: "hyprpicker", value: "hyprpicker" },
            { label: root.t("DMS picker"), value: "dms" }
        ]
        defaultValue: "auto"
    }

    Item {
        width: parent.width
        height: clearBtn.height

        StyledText {
            anchors.left: parent.left
            anchors.right: clearBtn.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.t("Recent colors are kept in ~/.local/state, not in your settings.")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
        }

        DButton {
            id: clearBtn
            anchors.right: parent.right
            variant: "tonal"
            text: root.t("Clear recent")
            iconName: "delete_sweep"
            onClicked: PluginService.savePluginState("oniColorPicker", "recent", [])
        }
    }
}
