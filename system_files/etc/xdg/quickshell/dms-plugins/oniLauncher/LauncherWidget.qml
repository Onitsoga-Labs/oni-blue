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

    // The mark on a disc in the logo color (DMS Settings → Dock, Theme primary by default),
    // the mark itself in the matching ink, so it stays clear on a see-through dock too
    // (DMS's own button background is only a faint tint). Owner's pick, 2026-12-02.
    component Mark: Item {
        id: mark
        required property var api
        readonly property real s: Math.round(mark.api.widgetThickness * 0.82)
        readonly property string pick: mark.api.opts.launcherLogoColorOverride || "primary"
        readonly property color disc: pick === "primary" ? Theme.primary : pick === "surface" ? Theme.surfaceText : pick
        // primary has its own ink; any other color gets black or white, whichever reads
        readonly property color ink: pick === "primary" ? Theme.onPrimary
            : (0.2126 * disc.r + 0.7152 * disc.g + 0.0722 * disc.b) > 0.5 ? "#000000" : "#ffffff"
        implicitWidth: s
        implicitHeight: s

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: mark.disc
        }

        DmsWidgets.LauncherLogo {
            anchors.centerIn: parent
            mode: mark.api.opts.launcherLogoMode || "custom"
            size: Math.round(mark.s * 0.82) + (mark.api.opts.launcherLogoSizeOffset || 0)
            appsIconSize: Math.round(mark.s * 0.62)
            appsIconColor: mark.ink
            colorOverride: mark.ink.toString()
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
