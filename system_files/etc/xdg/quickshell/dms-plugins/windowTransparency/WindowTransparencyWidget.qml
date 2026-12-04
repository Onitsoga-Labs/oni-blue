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

    // Right-click, in the bar or quick settings: DMS Settings at Window opacity (owner, 2026-12-03)
    function openOpacitySetting() {
        PopoutService.closeControlCenter()
        PopoutService.openSettingsWithTab("compositor_layout")
        SettingsSearchService.navigateToSection("hyprlandWindowOpacity")
    }

    // In quick settings DMS makes this instance inside our tile (PluginInstanceHost in
    // PluginTile). A tile has no right-click of its own, so we add one; left clicks pass
    // through. Check after a DMS update: PluginInstanceHost's parent, CcTile.
    // Set once, not a binding: filling the tile's slot would make a binding loop
    property Item ccTile: null
    function findTile() {
        const t = parent?.parent
        return t && ("bodyContent" in t) && ("expandClicked" in t) ? t : null
    }
    property Item rightClickArea: null
    function attach() {
        const t = findTile()
        if (!t || t === ccTile)
            return
        ccTile = t
        rightClickArea?.destroy()
        rightClickArea = rightClick.createObject(t)
    }
    onParentChanged: attach()
    Component.onCompleted: attach()
    Component.onDestruction: rightClickArea?.destroy()

    Component {
        id: rightClick
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: root.openOpacitySetting()
        }
    }

    onCcWidgetToggled: runToggle()
    pillClickAction: runToggle
    pillRightClickAction: openOpacitySetting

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
