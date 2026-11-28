import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniColorPicker"

    StyledText {
        width: parent.width
        text: "Press Super+Shift+C, then click anywhere on the screen. The color is copied and shown in a small card. Click a format on the card to copy that one instead."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "format"
        label: "Copy as"
        description: "The format you get after a pick."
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
        label: "Lowercase hex"
        description: "#4f8df5 instead of #4F8DF5."
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "autoCopy"
        label: "Copy right away"
        description: "Off: the card shows the color and you click a format to copy it."
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showCard"
        label: "Show the card"
        description: "Off: just a short note that it was copied."
        defaultValue: true
    }

    SelectionSetting {
        settingKey: "cardPosition"
        label: "Where the card shows"
        options: [
            { label: "Top", value: "top" },
            { label: "Center", value: "center" },
            { label: "Bottom", value: "bottom" }
        ]
        defaultValue: "top"
    }

    SliderSetting {
        settingKey: "cardSeconds"
        label: "Hide the card after"
        description: "It stays while the mouse is on it."
        defaultValue: 6
        minimum: 2
        maximum: 20
        unit: " s"
    }

    SliderSetting {
        settingKey: "historySize"
        label: "Recent colors to keep"
        description: "0 keeps none."
        defaultValue: 12
        minimum: 0
        maximum: 30
    }

    SelectionSetting {
        settingKey: "backend"
        label: "Picker"
        description: "The tool that reads the screen. Auto uses hyprpicker, or DMS's own picker if hyprpicker is missing."
        options: [
            { label: "Auto", value: "auto" },
            { label: "hyprpicker", value: "hyprpicker" },
            { label: "DMS picker", value: "dms" }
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
            text: "Recent colors are kept in ~/.local/state, not in your settings."
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
        }

        DButton {
            id: clearBtn
            anchors.right: parent.right
            variant: "tonal"
            text: "Clear recent"
            iconName: "delete_sweep"
            onClicked: PluginService.savePluginState("oniColorPicker", "recent", [])
        }
    }
}
