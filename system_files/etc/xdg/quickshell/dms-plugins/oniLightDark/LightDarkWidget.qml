import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins

// A bar button for DMS's own light / dark mode: the same switch as the Dark mode tile
// in the Control Center (Theme.setLightMode, with DMS's screen fade). DMS saves the
// choice and recolors everything that follows it. Nothing else is stored here.
PluginComponent {
    id: root

    readonly property bool light: SessionData.isLightMode
    readonly property string modeIcon: light ? "light_mode" : "dark_mode"

    ccWidgetIcon: modeIcon
    ccWidgetPrimaryText: t("Light or Dark")
    ccWidgetSecondaryText: light ? t("Light") : t("Dark")
    ccWidgetIsActive: !light

    function t(s) {
        return I18n.trFor("oniLightDark", s)
    }

    function runToggle() {
        Theme.screenTransition()
        Theme.setLightMode(!SessionData.isLightMode)
    }

    // Switch on a real click only, never on hover (see windowTransparency).
    function triggerHoverPopout(widgetHostId) {}

    onCcWidgetToggled: runToggle()
    pillClickAction: runToggle

    horizontalBarPill: Component {
        DIcon {
            name: root.modeIcon
            size: Theme.iconSize - 2
            color: Theme.surfaceVariantText
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    verticalBarPill: Component {
        DIcon {
            name: root.modeIcon
            size: Theme.iconSize - 2
            color: Theme.surfaceVariantText
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}
