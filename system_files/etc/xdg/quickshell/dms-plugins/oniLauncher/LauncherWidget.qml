import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Widgets as DmsWidgets
import qs.Modules.Plugins

// The dock's Applications button, in place of DMS's (seeded once; `ujust launcher dms`
// puts DMS's back). It draws the same Oni Blue mark with DMS's dock options.
// Click: our launcher (DMS's when ours is switched off). Right-click: the overview.
PluginComponent {
    id: root

    readonly property var opts: surfaceContext && surfaceContext.config ? surfaceContext.config : ({})
    readonly property bool takeOver: pluginData.takeOver !== false

    function daemon() {
        const all = PluginService.pluginDaemonInstances || {};
        return all[pluginId] || null;
    }

    function activate() {
        const d = daemon();
        if (takeOver && d)
            d.toggle("");
        else
            PopoutService.toggleDankLauncherV2();
    }

    pillClickAction: () => root.activate()
    pillRightClickAction: () => CompositorService.toggleOverview(root.parentScreen ? root.parentScreen.name : undefined)

    component Mark: Item {
        id: mark
        required property var api
        readonly property real s: Math.round(mark.api.widgetThickness * 0.82)
        implicitWidth: s
        implicitHeight: s

        DmsWidgets.LauncherLogo {
            anchors.centerIn: parent
            mode: mark.api.opts.launcherLogoMode || "custom"
            size: mark.s + (mark.api.opts.launcherLogoSizeOffset || 0)
            appsIconSize: mark.s - 4
            appsIconColor: Theme.widgetIconColor
            colorOverride: mark.api.opts.launcherLogoColorOverride || "primary"
            brightness: mark.api.opts.launcherLogoBrightness !== undefined ? mark.api.opts.launcherLogoBrightness : 0
            contrast: mark.api.opts.launcherLogoContrast !== undefined ? mark.api.opts.launcherLogoContrast : 1
            customPath: mark.api.opts.launcherLogoCustomPath || "/usr/share/oni-blue/logo/oni-blue-mark-white.svg"
            fallbackToApps: true
        }
    }

    horizontalBarPill: Component {
        Mark {
            api: root
        }
    }

    verticalBarPill: Component {
        Mark {
            api: root
        }
    }
}
