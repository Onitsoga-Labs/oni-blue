import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets

// Oni Blue Privacy controls in the bar: the microphone, camera and screen share
// icons (like DMS's privacy indicator), and a popout to turn them off. Any click
// opens the popout; nothing switches from the bar itself, so nothing goes off by
// accident (owner, 2026-12-03). The daemon (PrivacyDaemon.qml) does the work.
PluginComponent {
    id: root

    function t(s) {
        return I18n.trFor("oniPrivacy", s);
    }

    layerNamespacePlugin: "oni-privacy"
    popoutWidth: 400
    pillRightClickAction: () => root.triggerPopout()

    // ── Shared state, published by the daemon ──
    readonly property var s: PluginService.globalVars[pluginId]?.state ?? ({})
    readonly property bool micsMuted: s.micsMuted === true
    readonly property bool micInUse: (s.micApps ?? []).length > 0
    readonly property bool cameraOff: s.cameraOff === true
    readonly property var cameraApps: s.cameraApps ?? []
    readonly property var directApps: s.directApps ?? []
    readonly property bool cameraLive: cameraApps.some(a => !a.black) || directApps.length > 0
    readonly property bool sharing: s.sharing === true

    readonly property bool showMic: (pluginData.showMic ?? true) || micInUse || micsMuted
    readonly property bool showCamera: (pluginData.showCamera ?? true) || cameraLive || cameraOff
    readonly property bool showShare: (pluginData.showScreenShare ?? true) || sharing

    function daemon() {
        return (PluginService.pluginDaemonInstances || {})[pluginId] || null;
    }

    // Without the daemon (still starting), fall back to its IPC
    function act(fn, ipcArgs) {
        const d = daemon();
        if (d)
            fn(d);
        else
            Quickshell.execDetached([Proc.dmsBin, "ipc", "call", "oni-privacy"].concat(ipcArgs));
    }

    // Tell the daemon while the popout is open (it looks for apps more often then)
    onInteractionActiveChanged: PluginService.setGlobalVar(pluginId, "popoutOpen", interactionActive)

    // `dms ipc call oni-privacy open`: the widget on the focused screen opens
    readonly property var openRequest: PluginService.globalVars[pluginId]?.openRequest ?? 0
    onOpenRequestChanged: {
        if (openRequest && (!parentScreen || !Hyprland.focusedMonitor || parentScreen.name === Hyprland.focusedMonitor.name) && !interactionActive)
            Qt.callLater(triggerPopout); // later: opening changes globalVars, which this reads
    }
    readonly property var closeRequest: PluginService.globalVars[pluginId]?.closeRequest ?? 0
    onCloseRequestChanged: if (closeRequest && interactionActive) Qt.callLater(closePopout)

    // ── Bar icons: muted / live / in use ──
    readonly property string micIcon: micsMuted ? "mic_off" : "mic"
    readonly property color micColor: micsMuted ? Theme.widgetIconColor : micInUse ? Theme.error : Theme.widgetIconColor
    readonly property string cameraIcon: cameraOff ? "videocam_off" : "videocam"
    // Off but an app still has a camera directly: warn, never pretend it's safe
    readonly property color cameraColor: cameraOff ? (directApps.length > 0 ? Theme.warning : Theme.widgetIconColor) : cameraLive ? Theme.error : Theme.widgetIconColor
    readonly property color shareColor: sharing ? Theme.warning : Theme.widgetIconColor

    component BarIcon: DIcon {
        property bool active: false
        filled: active
    }

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS
            BarIcon {
                size: root.iconSize
                visible: root.showMic
                name: root.micIcon
                color: root.micColor
                active: root.micInUse && !root.micsMuted
                anchors.verticalCenter: parent.verticalCenter
            }
            BarIcon {
                size: root.iconSize
                visible: root.showCamera
                name: root.cameraIcon
                color: root.cameraColor
                active: root.cameraLive
                anchors.verticalCenter: parent.verticalCenter
            }
            BarIcon {
                size: root.iconSize
                visible: root.showShare
                name: "screen_share"
                color: root.shareColor
                active: root.sharing
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS
            BarIcon {
                size: root.iconSize
                visible: root.showMic
                name: root.micIcon
                color: root.micColor
                active: root.micInUse && !root.micsMuted
                anchors.horizontalCenter: parent.horizontalCenter
            }
            BarIcon {
                size: root.iconSize
                visible: root.showCamera
                name: root.cameraIcon
                color: root.cameraColor
                active: root.cameraLive
                anchors.horizontalCenter: parent.horizontalCenter
            }
            BarIcon {
                size: root.iconSize
                visible: root.showShare
                name: "screen_share"
                color: root.shareColor
                active: root.sharing
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    // ── Popout ──
    popoutContent: Component {
        PopoutComponent {
            id: pop
            LayoutMirroring.enabled: I18n.isRtl
            LayoutMirroring.childrenInherit: true

            headerText: root.t("Privacy")
            detailsText: root.t("Who can hear you, see you or see your screen")

            function names(list) {
                return list.map(a => a.name).filter((n, i, all) => n && all.indexOf(n) === i).join(", ");
            }

            Column {
                width: parent.width
                spacing: PopoutMetrics.contentGap

                // ── Microphones ──
                DeviceCard {
                    width: parent.width
                    icon: root.micsMuted ? "mic_off" : "mic"
                    title: root.t("Microphones")
                    tint: !root.micsMuted && root.micInUse ? Theme.error : Theme.primary
                    on: !root.micsMuted
                    enabled: root.s.hasMic === true
                    status: {
                        if (root.s.hasMic !== true)
                            return root.t("No microphone found");
                        if (root.micsMuted)
                            return root.t("Muted. Apps hear silence.");
                        return root.micInUse ? root.t("In use by %1").arg(pop.names(root.s.micApps)) : root.t("On");
                    }
                    onSwitched: on => root.act(d => d.setMics(!on), ["mics", on ? "unmute" : "mute"])

                    AppList {
                        width: parent.width
                        closeText: root.t("Close app")
                        onClose: app => root.act(d => d.closeApp(app), [])
                        apps: (root.s.micApps ?? []).map(a => ({
                                    "name": a.name,
                                    "pid": a.pid,
                                    "app": a.app,
                                    "detail": root.micsMuted ? root.t("Hears silence") : root.t("Hears you")
                                }))
                    }
                }

                // ── Camera ──
                DeviceCard {
                    id: camCard
                    width: parent.width
                    icon: root.cameraOff ? "videocam_off" : "videocam"
                    title: root.t("Camera")
                    tint: root.cameraLive ? Theme.error : Theme.primary
                    on: !root.cameraOff
                    busy: root.s.switching === true
                    status: {
                        if (root.s.switching)
                            return root.cameraOff ? root.t("Switching on…") : root.t("Switching off…");
                        if (root.s.switchError === "off")
                            return root.t("Couldn't switch the camera off.");
                        if (root.s.switchError === "on")
                            return root.t("Couldn't switch the camera on.");
                        if (root.cameraOff)
                            return root.t("Off. Apps see a black picture.");
                        if (root.cameraLive)
                            return root.t("In use by %1").arg(pop.names(root.cameraApps.filter(a => !a.black).concat(root.directApps)));
                        return root.s.hasCamera ? root.t("On") : root.t("No camera found");
                    }
                    note: root.cameraOff ? root.t("Stays off until you switch it on, even after a restart.") : ""
                    onSwitched: on => root.act(d => d.setCamera(!on), ["camera", on ? "on" : "off"])

                    AppList {
                        width: parent.width
                        closeText: root.t("Close app")
                        onClose: app => root.act(d => d.closeApp(app), [])
                        apps: root.cameraApps.map(a => ({
                                    "name": a.name,
                                    "pid": a.pid,
                                    "app": a.app,
                                    "detail": a.black ? root.t("Sees a black picture") : root.t("Sees you")
                                })).concat(root.directApps.map(a => ({
                                    "name": a.name,
                                    "pid": a.pid,
                                    "detail": root.t("Uses the camera directly")
                                })))
                    }

                    // Off, but a camera this can't detach, or an app that still has one
                    Notice {
                        width: parent.width
                        visible: root.cameraOff && (root.directApps.length > 0 || (root.s.kept ?? []).length > 0)
                        text: {
                            const n = root.directApps.length;
                            if (n === 1)
                                return root.t("%1 still uses a camera directly and can see you. Close it, or cover the camera or use its privacy switch.").arg(pop.names(root.directApps));
                            if (n > 1)
                                return root.t("These apps still use a camera directly and can see you: %1. Close them, or cover the camera or use its privacy switch.").arg(pop.names(root.directApps));
                            return root.t("Some cameras can't be fully switched off here: %1. Apps that use them through the system see black, but apps like Chrome or Zoom may still see you. Cover the camera or use its privacy switch to be sure.").arg((root.s.kept ?? []).join(", "));
                        }
                    }
                }

                // ── Screen sharing ──
                DeviceCard {
                    width: parent.width
                    icon: "screen_share"
                    title: root.t("Screen sharing")
                    tint: root.sharing ? Theme.warning : Theme.primary
                    switchable: false
                    status: {
                        const shares = root.s.shares ?? [];
                        if (shares.length > 0)
                            return root.t("Shared with %1").arg(pop.names(shares));
                        return root.sharing ? root.t("Your screen is being shared") : root.t("Nothing sees your screen");
                    }

                    AppList {
                        width: parent.width
                        stopText: root.t("Stop")
                        closeText: root.t("Close app")
                        onClose: app => root.act(d => d.closeApp(app), [])
                        apps: (root.s.shares ?? []).map(a => ({
                                    "name": a.name,
                                    "pid": a.pid,
                                    "app": a.app,
                                    "source": a.source,
                                    "detail": root.t("Sees your screen")
                                }))
                        onStop: app => root.act(d => d.stopShare(app.source), ["stopShare", String(app.source)])
                    }
                }
            }
        }
    }

    // ── Popout parts ──

    // A device: icon, name, what's happening and an on/off switch
    component DeviceCard: DCard {
        id: card
        property string icon: ""
        property string title: ""
        property string status: ""
        property string note: ""
        property color tint: Theme.primary
        property bool on: true
        property bool busy: false
        property bool switchable: true
        default property alias extra: more.data
        signal switched(bool on)

        height: col.implicitHeight + pad * 2
        restRadius: Theme.cornerRadiusL

        Column {
            id: col
            width: parent.width
            spacing: Theme.spacingS

            Row {
                width: parent.width
                spacing: Theme.spacingM

                Rectangle {
                    id: badge
                    width: Theme.iconButtonSize
                    height: width
                    radius: width / 2
                    color: Theme.withAlpha(card.tint, 0.16)
                    anchors.verticalCenter: parent.verticalCenter

                    DIcon {
                        anchors.centerIn: parent
                        name: card.icon
                        size: Theme.iconSize
                        color: card.tint
                        filled: card.on
                    }
                }

                Column {
                    width: parent.width - badge.width - toggle.width - parent.spacing * 2
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingXXS

                    StyledText {
                        width: parent.width
                        text: card.title
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Theme.fontWeightMedium
                        color: Theme.onSurface
                        elide: Text.ElideRight
                    }

                    StyledText {
                        width: parent.width
                        text: card.status
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.onSurfaceVariant
                        wrapMode: Text.WordWrap
                    }
                }

                Item {
                    id: toggle
                    width: card.switchable ? Math.max(sw.width, spin.width) : 0
                    height: Math.max(sw.height, spin.height)
                    anchors.verticalCenter: parent.verticalCenter

                    DToggle {
                        id: sw
                        anchors.centerIn: parent
                        hideText: true
                        visible: card.switchable && !card.busy
                        enabled: card.enabled
                        checked: card.on
                        onToggled: checked => card.switched(checked)
                    }

                    DSpinner {
                        id: spin
                        anchors.centerIn: parent
                        visible: card.switchable && card.busy
                        size: Theme.iconSize
                    }
                }
            }

            Column {
                id: more
                width: parent.width
                spacing: Theme.spacingS
            }

            StyledText {
                width: parent.width
                visible: text !== ""
                text: card.note
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.onSurfaceVariant
                wrapMode: Text.WordWrap
            }
        }
    }

    // Apps using a device, each with Close app (and Stop for a screen share)
    component AppList: Column {
        id: list
        property var apps: []
        property string stopText: ""
        property string closeText: ""
        signal stop(var app)
        signal close(var app)
        spacing: Theme.spacingXS
        visible: apps.length > 0

        Repeater {
            model: list.apps

            Row {
                id: appRow
                required property var modelData
                width: list.width
                spacing: Theme.spacingS

                Column {
                    width: parent.width - buttons.width - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        width: parent.width
                        text: appRow.modelData.name
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Theme.fontWeightMedium
                        color: Theme.onSurface
                        elide: Text.ElideRight
                    }

                    StyledText {
                        width: parent.width
                        text: appRow.modelData.detail
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.onSurfaceVariant
                        elide: Text.ElideRight
                    }
                }

                Row {
                    id: buttons
                    spacing: Theme.spacingXS
                    anchors.verticalCenter: parent.verticalCenter

                    DButton {
                        visible: list.stopText !== ""
                        text: list.stopText
                        variant: "tonal"
                        onClicked: list.stop(appRow.modelData)
                    }

                    DButton {
                        visible: appRow.modelData.pid > 1 || !!appRow.modelData.app
                        text: list.closeText
                        variant: "tonal"
                        danger: true
                        onClicked: list.close(appRow.modelData)
                    }
                }
            }
        }
    }

    // A warning in the error colors
    component Notice: Rectangle {
        property alias text: noticeText.text
        height: noticeText.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.errorContainer

        DIcon {
            id: noticeIcon
            name: "warning"
            size: Theme.iconSizeSmall + 2
            color: Theme.onErrorContainer
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
        }

        StyledText {
            id: noticeText
            anchors.left: noticeIcon.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            anchors.leftMargin: Theme.spacingS
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.onErrorContainer
        }
    }
}
