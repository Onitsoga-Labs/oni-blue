import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    // true = frosted (Nix defaults). Re-applied when the shell starts.
    // Hyprland reload reads the same choice from the runtime stamp.
    property bool frosted: (pluginData.frosted === false) ? false : true

    ccWidgetIcon: frosted ? "blur_on" : "blur_off"
    ccWidgetPrimaryText: "Window Transparency"
    ccWidgetSecondaryText: frosted ? "Frosted glass" : "Solid"
    ccWidgetIsActive: frosted

    // pluginData is loaded in PluginComponent.onCompleted, which runs after
    // this component's onCompleted. Apply once that data is actually in.
    property bool didInitialApply: false

    function applyMode(wantFrosted, announce) {
        if (modeProc.running)
            return
        modeProc.wantFrosted = wantFrosted
        modeProc.announce = announce
        modeProc.command = ["bash", "-lc", "toggle-window-opacity " + (wantFrosted ? "frosted" : "solid")]
        modeProc.running = true
    }

    function maybeInitialApply() {
        if (didInitialApply || !pluginService || !pluginId)
            return
        didInitialApply = true
        applyMode(frosted, false)
    }

    function runToggle() {
        applyMode(!frosted, true)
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
        function onFrostedChanged() {
            if (!root.didInitialApply)
                Qt.callLater(root.maybeInitialApply)
        }
    }

    Process {
        id: modeProc
        property bool wantFrosted: true
        property bool announce: false

        onExited: exitCode => {
            if (exitCode !== 0) {
                if (announce)
                    ToastService.showInfo("Window Transparency", "Could not change opacity")
                return
            }
            // Keep the binding to pluginData. Saving reloads it and moves the icon.
            if (pluginService)
                pluginService.savePluginData("windowTransparency", "frosted", wantFrosted)
            if (announce)
                ToastService.showInfo("Window Transparency", wantFrosted ? "Frosted glass" : "Solid")
        }
    }

    horizontalBarPill: Component {
        DankIcon {
            name: root.frosted ? "blur_on" : "blur_off"
            size: Theme.iconSize - 2
            color: root.frosted ? Theme.primary : Theme.surfaceVariantText
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    verticalBarPill: Component {
        DankIcon {
            name: root.frosted ? "blur_on" : "blur_off"
            size: Theme.iconSize - 2
            color: root.frosted ? Theme.primary : Theme.surfaceVariantText
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}
