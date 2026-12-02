import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniEmoji"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniEmoji", s);
    }

    StyledText {
        width: parent.width
        text: root.t("Press Super+. and type a name or a word like \"lol\", \"+1\" or \"jp\". Shift+Enter pastes. Right-click an emoji for other skin tones.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "enterAction"
        label: root.t("Enter")
        options: [
            { label: root.t("Type it and copy it"), value: "type" },
            { label: root.t("Copy only"), value: "copy" }
        ]
        defaultValue: "type"
    }

    SelectionSetting {
        settingKey: "skinTone"
        label: root.t("Skin tone")
        options: [
            { label: "👋 " + root.t("Default"), value: "0" },
            { label: "👋🏻 " + root.t("Light"), value: "1" },
            { label: "👋🏼 " + root.t("Medium light"), value: "2" },
            { label: "👋🏽 " + root.t("Medium"), value: "3" },
            { label: "👋🏾 " + root.t("Medium dark"), value: "4" },
            { label: "👋🏿 " + root.t("Dark"), value: "5" }
        ]
        defaultValue: "0"
    }

    ToggleSetting {
        settingKey: "recentFirst"
        label: root.t("Recent first")
        description: root.t("Show the emoji you use most at the top.")
        defaultValue: true
    }

    StringSetting {
        settingKey: "trigger"
        label: root.t("Trigger")
        description: root.t("Type this in the launcher to search emoji. Super+. types \":\" for you.")
        placeholder: ":"
        defaultValue: ":"
    }

    DButton {
        text: root.t("Forget recent emoji")
        iconName: "history"
        variant: "tonal"
        onClicked: {
            root.clearState();
            ToastService.showInfo(root.t("Recent emoji cleared"));
        }
    }
}
