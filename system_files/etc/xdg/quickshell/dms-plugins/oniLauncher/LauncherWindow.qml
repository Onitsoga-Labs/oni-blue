import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Common
import qs.Services
import qs.Widgets as DmsWidgets

// The launcher's surface: one full-screen layer on the focused display, with the panel
// in the middle. Click outside or press Esc to close. The glass follows DMS's Window
// opacity, like the windows (ONI-174), and the blur is DMS's WindowBlur, on only while
// DMS's Background blur is on.
PanelWindow {
    id: win

    required property var api            // LauncherModel
    required property var cfg
    required property bool shown         // open (drives the animation)
    signal closeRequested

    readonly property alias panel: panel
    readonly property bool calm: SettingsData.reduceMotion || cfg.animations === "off"
    readonly property bool lively: cfg.animations === "lively"

    readonly property size base: cfg.size === "compact" ? Qt.size(820, 540) : cfg.size === "large" ? Qt.size(1180, 760) : Qt.size(1000, 660)

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "dms:oni-launcher"
    WlrLayershell.layer: SettingsData.launcherUseOverlayLayer ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: KeyboardFocus.keyboardFocus(win.shown, null)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Hyprland: a click on another window closes the launcher, as with DMS's
    HyprlandFocusGrab {
        windows: [win]
        active: CompositorService.useHyprlandFocusGrab && win.shown && win.visible
        onCleared: {
            if (win.shown)
                win.closeRequested();
        }
    }

    // DMS's "darken behind popups"
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: SettingsData.modalDarkenBackground && win.shown ? 0.28 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: win.calm ? 0 : 150
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: win.shown
        onClicked: win.closeRequested()
    }

    DmsWidgets.WindowBlur {
        targetWindow: win
        blurEnabled: win.shown
        surfaceColor: Theme.withAlpha(Theme.surfaceContainer, panel.glass)
        blurX: frame.x + frame.width * (1 - frame.scale) / 2
        blurY: frame.y + frame.height * (1 - frame.scale) / 2
        blurWidth: frame.width * frame.scale
        blurHeight: frame.height * frame.scale
        blurRadius: 30
    }

    Item {
        id: frame
        width: Math.min(win.base.width, win.width - 48)
        height: Math.min(win.base.height, win.height - 96)
        x: Math.round((win.width - width) / 2)
        // A little above the middle, like Windows' Start search
        y: Math.round(Math.max(24, (win.height - height) * 0.42))

        opacity: win.shown ? 1 : 0
        scale: win.shown || win.calm ? 1 : (win.lively ? 0.92 : 0.96)

        Behavior on opacity {
            NumberAnimation {
                duration: win.calm ? 0 : (win.shown ? 150 : 100)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: win.calm ? 0 : (win.shown ? (win.lively ? 260 : 150) : 100)
                easing.type: win.lively && win.shown ? Easing.OutBack : Easing.OutCubic
            }
        }

        // Soft shadow under the glass
        Rectangle {
            anchors.fill: parent
            radius: 30
            color: Theme.withAlpha(Theme.surfaceContainer, 0.01)
            layer.enabled: win.shown
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, Theme.isLightMode ? 0.22 : 0.45)
                shadowBlur: 1.0
                blurMax: 48
                shadowVerticalOffset: 14
            }
        }

        // Clicks on the panel must not reach the close-on-click area
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        LauncherPanel {
            id: panel
            anchors.fill: parent
            api: win.api
            cfg: win.cfg
            focus: true
            onCloseRequested: win.closeRequested()
        }
    }
}
