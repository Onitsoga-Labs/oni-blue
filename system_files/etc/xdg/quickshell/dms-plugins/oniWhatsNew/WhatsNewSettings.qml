import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniWhatsNew"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniWhatsNew", s);
    }

    StyledText {
        width: parent.width
        text: root.t("After an update, a notification lists what changed in ONI BLUE. The notes come with the system, so nothing is downloaded.")
        font.pixelSize: Theme.fontSizeMedium
        color: Theme.surfaceText
        wrapMode: Text.WordWrap
    }

    DButton {
        text: root.t("Show what’s new")
        iconName: "new_releases"
        onClicked: Quickshell.execDetached(["/usr/libexec/oni-blue/launch", "/usr/libexec/oni-blue/whats-new", "show"])
    }
}
