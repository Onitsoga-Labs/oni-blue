import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniEmoji"

    StyledText {
        width: parent.width
        text: "Press Super+. and type a name or a word like \"lol\", \"+1\" or \"jp\". Shift+Enter pastes. Right-click an emoji for other skin tones."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "enterAction"
        label: "Enter"
        options: [
            { label: "Type it and copy it", value: "type" },
            { label: "Copy only", value: "copy" }
        ]
        defaultValue: "type"
    }

    SelectionSetting {
        settingKey: "skinTone"
        label: "Skin tone"
        options: [
            { label: "👋 Default", value: "0" },
            { label: "👋🏻 Light", value: "1" },
            { label: "👋🏼 Medium light", value: "2" },
            { label: "👋🏽 Medium", value: "3" },
            { label: "👋🏾 Medium dark", value: "4" },
            { label: "👋🏿 Dark", value: "5" }
        ]
        defaultValue: "0"
    }

    ToggleSetting {
        settingKey: "recentFirst"
        label: "Recent first"
        description: "Show the emoji you use most at the top."
        defaultValue: true
    }

    StringSetting {
        settingKey: "trigger"
        label: "Trigger"
        description: "Type this in the launcher to search emoji. Super+. types \":\" for you."
        placeholder: ":"
        defaultValue: ":"
    }

    DButton {
        text: "Forget recent emoji"
        iconName: "history"
        variant: "tonal"
        onClicked: {
            root.clearState();
            ToastService.showInfo("Recent emoji cleared");
        }
    }
}
