import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Password and PIN: the Security app has them now (with fingerprints and keys, auto-login,
// the accounts and the firewall), so there's one place. This page only opens it.
// docs/MAINTAINING.md -> Security app.
PluginSettings {
    id: root
    pluginId: "oniPin"

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniPin", s);
    }

    StyledText {
        width: parent.width
        text: root.t("Your password, PIN, fingerprints and security keys are in the Security app, with auto-login, the accounts on this computer and the firewall.")
        font.pixelSize: Theme.fontSizeMedium
        color: Theme.surfaceText
        wrapMode: Text.WordWrap
    }

    DButton {
        text: root.t("Open Security")
        iconName: "security"
        onClicked: Quickshell.execDetached(["/usr/libexec/oni-blue/launch", "/usr/libexec/oni-blue/security-app"])
    }
}
