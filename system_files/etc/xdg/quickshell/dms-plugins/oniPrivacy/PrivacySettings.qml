import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniPrivacy"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniPrivacy", s);
    }

    StyledText {
        width: parent.width
        text: root.t("Shows in the bar when an app uses your microphone, camera or screen. Click it to mute every microphone, switch the camera off (apps see a black picture) or stop a screen share. An icon in use always shows.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    ToggleSetting {
        settingKey: "showMic"
        label: root.t("Always show the microphone")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showCamera"
        label: root.t("Always show the camera")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showScreenShare"
        label: root.t("Always show screen sharing")
        defaultValue: true
    }
}
