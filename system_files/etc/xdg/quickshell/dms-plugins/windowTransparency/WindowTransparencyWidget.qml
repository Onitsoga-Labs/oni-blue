import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins

// A shortcut for DMS's own Window opacity (Settings → Hyprland → Window opacity).
// Nothing of ours touches Hyprland: a click sets that DMS setting, and DMS writes it
// to dms/layout.lua and reloads Hyprland, as if you moved its slider.
//   see-through (opacity under 100%): a click makes windows solid (100%), and
//     remembers your value in this plugin's data
//   solid (100%): a click brings back the value you had (85% the first time)
// Moving DMS's slider is always fine: the button just shows what DMS has.
PluginComponent {
    id: root

    readonly property int winOpacity: SettingsData.hyprlandWindowOpacity ?? 100
    readonly property bool seeThrough: winOpacity < 100
    readonly property int remembered: {
        const v = Number(pluginData.seeThroughOpacity)
        return v >= 10 && v < 100 ? Math.round(v) : 85
    }
    readonly property string modeText: seeThrough ? t("See-through, %1%").arg(winOpacity) : t("Solid")
    readonly property string modeIcon: seeThrough ? "blur_on" : "blur_off"

    ccWidgetIcon: modeIcon
    ccWidgetPrimaryText: t("Window Transparency")
    ccWidgetSecondaryText: modeText
    ccWidgetIsActive: seeThrough

    function t(s) {
        return I18n.trFor("windowTransparency", s)
    }

    function runToggle() {
        if (seeThrough) {
            if (pluginService)
                pluginService.savePluginData("windowTransparency", "seeThroughOpacity", winOpacity)
            SettingsData.set("hyprlandWindowOpacity", 100)
        } else {
            SettingsData.set("hyprlandWindowOpacity", remembered)
        }
    }

    // Bar hover-popouts normally call pillClickAction via triggerHoverPopout; that
    // would switch on hover. This one switches on a real click or the CC toggle only.
    function triggerHoverPopout(widgetHostId) {}

    onCcWidgetToggled: runToggle()
    pillClickAction: runToggle

    horizontalBarPill: Component {
        DIcon {
            name: root.modeIcon
            size: Theme.iconSize - 2
            color: root.seeThrough ? Theme.primary : Theme.surfaceVariantText
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    verticalBarPill: Component {
        DIcon {
            name: root.modeIcon
            size: Theme.iconSize - 2
            color: root.seeThrough ? Theme.primary : Theme.surfaceVariantText
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}
