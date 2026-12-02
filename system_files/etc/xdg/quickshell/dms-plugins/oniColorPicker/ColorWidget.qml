import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "ColorMath.js" as CM

// Bar pill and Control Center tile for the color picker.
// Click: the full view. Right-click: pick a color right away.
// The daemon (ColorDaemon.qml) does the picking, copying and remembering.
PluginComponent {
    id: root

    function t(s) {
        return I18n.trFor("oniColorPicker", s);
    }

    // ── Shared state, published by the daemon ──
    readonly property var shared: PluginService.globalVars[pluginId] || ({})
    readonly property string current: shared.current || ""
    readonly property var recent: shared.recent || []
    readonly property bool picking: shared.picking === true
    readonly property var rgb: CM.fromHex(current)

    readonly property string defaultFormat: CM.validFormat(pluginData.format || "hex")
    readonly property bool lowercaseHex: pluginData.lowercaseHex === true

    function daemon() {
        const all = PluginService.pluginDaemonInstances || {};
        return all[pluginId] || null;
    }

    // Without the daemon (still starting), fall back to its IPC
    function ipc(args) {
        Quickshell.execDetached([Proc.dmsBin, "ipc", "call", "oni-color-picker"].concat(args));
    }

    function textOf(fmt) {
        return rgb ? CM.format(rgb, CM.validFormat(fmt), lowercaseHex) : "";
    }

    function pick() {
        closePopout();
        PopoutService.closeControlCenter();
        const d = daemon();
        if (d)
            d.pick();
        else
            ipc(["pick"]);
    }

    function copy(fmt) {
        const d = daemon();
        if (d)
            d.copy(fmt);
        else
            ipc(["copy", fmt]);
    }

    function use(color) {
        if (!CM.parse(color))
            return false;
        const d = daemon();
        if (d)
            return d.use(color, false);
        ipc(["use", color]);
        return true;
    }

    function forget(hex) {
        const d = daemon();
        if (d)
            d.forget(hex);
    }

    function clearRecent() {
        const d = daemon();
        if (d)
            d.clearRecent();
    }

    pillRightClickAction: () => root.pick()

    // ── Bar ──
    // Inline components don't see `root`, so it comes in as `api`
    component Pill: Item {
        id: pill
        required property var api
        implicitWidth: icon.width
        implicitHeight: icon.height

        DIcon {
            id: icon
            name: "colorize"
            size: pill.api.iconSize
            color: pill.api.picking ? Theme.primary : Theme.widgetIconColor
        }

        // Just the dropper: no dot of the last color on the bar (the owner's call,
        // 2026-11-29: it distracts). The last color is in the popout and the card.
    }

    horizontalBarPill: Component {
        Pill {
            api: root
        }
    }

    verticalBarPill: Component {
        Pill {
            api: root
        }
    }

    popoutWidth: 380
    popoutHeight: 560

    popoutContent: Component {
        PopoutComponent {
            headerText: root.t("Color picker")
            showCloseButton: true

            ColorPanel {
                api: root
            }
        }
    }

    // ── Control Center ──
    ccWidgetIcon: "colorize"
    ccWidgetPrimaryText: t("Color picker")
    ccWidgetSecondaryText: root.current !== "" ? root.textOf(root.defaultFormat) : t("Pick from the screen")
    ccWidgetIsActive: root.picking
    ccWidgetIsToggle: false
    onCcWidgetToggled: root.pick()

    ccDetailHeight: 480
    ccDetailContent: Component {
        Item {
            DFlickable {
                id: ccFlick
                anchors.fill: parent
                contentHeight: ccPanel.implicitHeight
                clip: true

                ColorPanel {
                    id: ccPanel
                    api: root
                    width: ccFlick.width
                }
            }
        }
    }
}
