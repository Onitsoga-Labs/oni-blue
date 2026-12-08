import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as DmsWidgets
import "ColorMath.js" as CM

// The card that shows up after a pick: the color, its name, the copied text,
// one chip per format (click to copy that one) and the recent colors.
// It goes away on its own; hovering keeps it open. A LazyLoader in ColorDaemon.qml
// builds it when a card shows and destroys it after the fade-out.
PanelWindow {
    id: win

    function t(s) {
        return I18n.trFor("oniColorPicker", s);
    }

    required property var api
    readonly property bool hovered: hover.hovered
    readonly property var c: api.rgb
    readonly property color swatch: api.current !== "" ? api.current : Theme.primary
    readonly property string ink: c ? CM.inkOn(c) : "#FFFFFF"
    property string hoverFormat: ""
    readonly property string shownFormat: hoverFormat !== "" ? hoverFormat : api.cardFormat
    readonly property bool calm: SettingsData.reduceMotion

    screen: api.targetScreen

    // Loaded by the daemon only while a card shows. The look starts "closed" and
    // flips once the window is built, so the first card animates in like the later ones.
    property bool on: false
    Component.onCompleted: on = Qt.binding(() => api.cardOpen)
    color: "transparent"

    WlrLayershell.namespace: "oni-color-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    // Clicks focus it (so Esc and the number keys work), it never grabs focus by itself
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusiveZone: 0

    anchors.top: api.cardPosition === "top"
    anchors.bottom: api.cardPosition === "bottom"
    margins.top: Theme.spacingM
    margins.bottom: Theme.spacingXL

    readonly property real pad: 30
    implicitWidth: Math.ceil(card.width + pad * 2)
    implicitHeight: Math.ceil(card.height + pad * 2)

    // Only the card takes clicks; the glow around it lets them through
    mask: Region {
        item: card
    }

    // Blur behind the card, only while it's open and only when DMS's Background blur
    // is on (DMS's own WindowBlur, the way its popups ask for it)
    DmsWidgets.WindowBlur {
        targetWindow: win
        blurEnabled: win.api.cardOpen
        surfaceColor: card.color
        blurX: card.x; blurY: card.y
        blurWidth: card.width; blurHeight: card.height
        blurRadius: card.radius
    }

    Item {
        id: stage
        anchors.fill: parent
        LayoutMirroring.enabled: I18n.isRtl
        LayoutMirroring.childrenInherit: true
        focus: true
        opacity: win.on ? 1 : 0
        scale: win.on ? 1 : 0.94
        transformOrigin: win.api.cardPosition === "bottom" ? Item.Bottom : win.api.cardPosition === "top" ? Item.Top : Item.Center

        Behavior on opacity {
            NumberAnimation { duration: win.calm ? 0 : (win.on ? 200 : 260); easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: win.calm ? 0 : 380; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
        }

        Keys.onEscapePressed: win.api.hideCard(false)
        Keys.onPressed: event => {
            const n = event.key - Qt.Key_1;
            if (n >= 0 && n < CM.FORMATS.length) {
                win.api.copy(CM.FORMATS[n].id);
                event.accepted = true;
            } else if (event.key === Qt.Key_P) {
                win.api.pick();
                event.accepted = true;
            }
        }

        Rectangle {
            id: card
            anchors.centerIn: parent
            anchors.verticalCenterOffset: win.on || win.calm ? 0 : (win.api.cardPosition === "bottom" ? 10 : -10)
            Behavior on anchors.verticalCenterOffset {
                NumberAnimation { duration: 340; easing.type: Easing.OutCubic }
            }

            width: 420
            height: body.implicitHeight + Theme.spacingL * 2
            radius: Theme.cornerRadiusXL
            // Glass like DMS's popups: its popup transparency, and its blur (below)
            color: Theme.withAlpha(Theme.surfaceContainer, Theme.popupTransparency)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outline, 0.22)

            // A soft glow in the picked color
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Theme.withAlpha(win.swatch, 0.5)
                shadowBlur: 1.0
                blurMax: 30
                shadowVerticalOffset: 2
                shadowHorizontalOffset: 0
            }

            HoverHandler {
                id: hover
            }

            Column {
                id: body
                x: Theme.spacingL
                y: Theme.spacingL
                width: card.width - Theme.spacingL * 2
                spacing: Theme.spacingM

                // ── Swatch, value, name ──
                Row {
                    width: parent.width
                    spacing: Theme.spacingM

                    Rectangle {
                        id: chip
                        width: 68
                        height: 68
                        radius: Theme.cornerRadiusL
                        color: win.swatch
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.outline, 0.3)
                        Behavior on color {
                            ColorAnimation { duration: win.calm ? 0 : 220 }
                        }

                        DIcon {
                            id: tick
                            anchors.centerIn: parent
                            name: "check"
                            size: 30
                            color: win.ink
                            opacity: win.api.cardCopied ? 0.95 : 0
                            scale: win.api.cardCopied ? 1 : 0.4
                            Behavior on opacity {
                                NumberAnimation { duration: 180 }
                            }
                        }

                        // A little pop each time something is copied
                        SequentialAnimation {
                            id: pop
                            NumberAnimation { target: tick; property: "scale"; from: 0.5; to: 1.15; duration: 160; easing.type: Easing.OutCubic }
                            NumberAnimation { target: tick; property: "scale"; to: 1.0; duration: 200; easing.type: Easing.OutBack }
                        }

                        Connections {
                            target: win.api
                            function onCopyFlashChanged() {
                                if (!win.calm)
                                    pop.restart();
                            }
                        }
                    }

                    Column {
                        width: parent.width - chip.width - closeBtn.width - parent.spacing * 2
                        anchors.verticalCenter: chip.verticalCenter
                        spacing: 2

                        StyledText {
                            width: parent.width
                            text: (win.hoverFormat !== "" ? CM.formatLabel(win.hoverFormat) : (win.api.cardCopied ? win.t("Copied · %1") : win.t("Picked · %1")).arg(CM.formatLabel(win.api.cardFormat))).toUpperCase()
                            font.pixelSize: Theme.fontSizeXSmall
                            font.weight: Theme.fontWeightMedium
                            font.letterSpacing: 1.3
                            color: Theme.primary
                            elide: Text.ElideRight
                        }

                        StyledText {
                            id: valueText
                            width: parent.width
                            text: win.api.textOf(win.shownFormat)
                            isMonospace: true
                            font.pixelSize: Theme.fontSizeXLarge
                            font.weight: Theme.fontWeightMedium
                            color: Theme.surfaceText
                            elide: Text.ElideRight
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: Theme.fontSizeMedium

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.api.copy(win.shownFormat)
                            }
                        }

                        StyledText {
                            width: parent.width
                            text: CM.nameOf(win.c, win.t("Near %1"))
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            elide: Text.ElideRight
                        }
                    }

                    DActionButton {
                        id: closeBtn
                        iconName: "close"
                        onClicked: win.api.hideCard(false)
                    }
                }

                // ── One chip per format ──
                Flow {
                    width: parent.width
                    spacing: Theme.spacingXS

                    Repeater {
                        model: CM.FORMATS

                        Rectangle {
                            id: fmtChip
                            required property var modelData
                            readonly property bool active: win.api.cardFormat === modelData.id
                            height: 28
                            width: fmtLabel.implicitWidth + Theme.spacingM * 2
                            radius: height / 2
                            color: active ? Theme.withAlpha(Theme.primary, 0.18) : Theme.withAlpha(Theme.surfaceText, 0.06)
                            border.width: 1
                            border.color: active ? Theme.withAlpha(Theme.primary, 0.55) : Theme.withAlpha(Theme.outline, 0.18)
                            Behavior on color {
                                ColorAnimation { duration: 150 }
                            }

                            StyledText {
                                id: fmtLabel
                                anchors.centerIn: parent
                                text: fmtChip.modelData.label
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Theme.fontWeightMedium
                                color: fmtChip.active ? Theme.primary : Theme.surfaceVariantText
                            }

                            StateLayer {
                                anchors.fill: parent
                                stateColor: Theme.primary
                                onContainsMouseChanged: {
                                    if (containsMouse)
                                        win.hoverFormat = fmtChip.modelData.id;
                                    else if (win.hoverFormat === fmtChip.modelData.id)
                                        win.hoverFormat = "";
                                }
                                onClicked: win.api.copy(fmtChip.modelData.id)
                            }
                        }
                    }
                }

                // ── Recent colors and pick again ──
                Item {
                    width: parent.width
                    height: 30

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS

                        Repeater {
                            model: win.api.recent.slice(0, 10)

                            Rectangle {
                                id: dot
                                required property string modelData
                                readonly property bool isCurrent: modelData === win.api.current
                                width: 24
                                height: 24
                                radius: 12
                                color: modelData
                                border.width: isCurrent ? 2 : 1
                                border.color: isCurrent ? Theme.primary : Theme.withAlpha(Theme.outline, 0.3)
                                scale: dotArea.containsMouse ? 1.15 : 1
                                Behavior on scale {
                                    NumberAnimation { duration: 120 }
                                }

                                MouseArea {
                                    id: dotArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.api.use(dot.modelData, false, win.api.cardFormat)
                                }
                            }
                        }
                    }

                    DActionButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "colorize"
                        iconColor: Theme.primary
                        onClicked: win.api.pick()
                    }
                }
            }
        }
    }
}
