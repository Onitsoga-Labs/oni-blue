import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    // "frosted" (the default: every window, terminals too) or "solid". Re-applied
    // when the shell starts; a Hyprland reload reads the same choice from the
    // runtime stamp. Older saves had a bool ("frosted") or a third mode ("all").
    property string mode: (pluginData.mode === "solid" || (pluginData.mode === undefined && pluginData.frosted === false)) ? "solid" : "frosted"
    readonly property bool frosted: mode !== "solid"
    readonly property string modeText: frosted ? "Frosted glass" : "Solid"
    readonly property string modeIcon: frosted ? "blur_on" : "blur_off"

    ccWidgetIcon: modeIcon
    ccWidgetPrimaryText: "Window Transparency"
    ccWidgetSecondaryText: modeText
    ccWidgetIsActive: frosted

    // pluginData is loaded in PluginComponent.onCompleted, which runs after
    // this component's onCompleted. Apply once that data is actually in.
    property bool didInitialApply: false

    function applyMode(wantMode, announce) {
        if (modeProc.running)
            return
        modeProc.wantMode = wantMode
        modeProc.announce = announce
        modeProc.command = ["toggle-window-opacity", wantMode]
        modeProc.running = true
    }

    function maybeInitialApply() {
        if (didInitialApply || !pluginService || !pluginId)
            return
        didInitialApply = true
        applyMode(mode, false)
    }

    function runToggle() {
        applyMode(frosted ? "solid" : "frosted", true)
    }

    // Bar hover-popouts normally call pillClickAction via triggerHoverPopout —
    // that would flip opacity on hover. Keep global hover for other widgets;
    // this plugin only toggles on real click / CC toggle.
    function triggerHoverPopout(widgetHostId) {}

    onCcWidgetToggled: runToggle()
    pillClickAction: runToggle

    Component.onCompleted: Qt.callLater(maybeInitialApply)

    Connections {
        target: root
        function onModeChanged() {
            if (!root.didInitialApply)
                Qt.callLater(root.maybeInitialApply)
        }
    }

    Process {
        id: modeProc
        property string wantMode: "frosted"
        property bool announce: false

        onExited: exitCode => {
            if (exitCode !== 0) {
                if (announce)
                    ToastService.showInfo("Window Transparency", "Could not change opacity")
                return
            }
            // Keep the binding to pluginData. Saving reloads it and moves the icon.
            if (pluginService)
                pluginService.savePluginData("windowTransparency", "mode", wantMode)
            if (announce)
                ToastService.showInfo("Window Transparency", wantMode === "solid" ? "Solid" : "Frosted glass")
        }
    }

    horizontalBarPill: Component {
        DankIcon {
            name: root.modeIcon
            size: Theme.iconSize - 2
            color: root.frosted ? Theme.primary : Theme.surfaceVariantText
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    verticalBarPill: Component {
        DankIcon {
            name: root.modeIcon
            size: Theme.iconSize - 2
            color: root.frosted ? Theme.primary : Theme.surfaceVariantText
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}
