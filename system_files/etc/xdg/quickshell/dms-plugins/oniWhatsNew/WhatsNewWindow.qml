import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets as DmsWidgets

// The What's new window: one full-screen layer on the focused display with the card in
// the middle, the way DMS's own modals are. Click outside or press Esc to close. Glass
// like DMS's popups: its popup transparency and its WindowBlur.
PanelWindow {
    id: win

    required property var view           // whats-new's file: version, staged, updates, builds (the newest 5)
    required property bool shown
    signal closeRequested

    function t(s) {
        return I18n.trFor("oniWhatsNew", s);
    }

    readonly property bool calm: SettingsData.reduceMotion
    // The window speaks another language exactly when its title is translated; only then
    // does it say the notes stay in English
    readonly property bool english: t("What’s new") === "What’s new"
    // Headed groups, the empty ones left out
    readonly property var sections: {
        const v = view || {};
        const out = [];
        // A version that waits for a restart: its number, and its notes when it has any
        if (v.staged) {
            const notes = Array.isArray(v.staged.notes) ? v.staged.notes : [];
            if (v.staged.version || notes.length > 0)
                out.push({ title: t("Waiting for a restart"), notes: notes, dated: true,
                           hint: v.staged.version ? t("ONI BLUE %1 installs the next time you restart.").arg(v.staged.version)
                                                  : t("Restart to get these.") });
        }
        // Fedora's updates in that version and in the one running: security fixes, the
        // packages people know by name, how many others (whats-new writes them translated)
        for (const u of (Array.isArray(v.updates) ? v.updates : [])) {
            if (u && Array.isArray(u.notes) && u.notes.length > 0)
                out.push({ title: String(u.title || ""), hint: String(u.hint || ""), notes: u.notes, dated: false });
        }
        // Each build by its number; notes older than any build the image knew of, by day
        for (const b of (Array.isArray(v.builds) ? v.builds : [])) {
            if (Array.isArray(b.notes) && b.notes.length > 0)
                out.push({ title: b.day ? day(b.day) : (b.version ? t("ONI BLUE %1").arg(b.version) : ""),
                           hint: "", notes: b.notes, dated: !b.day });
        }
        return out;
    }

    function day(iso) {
        const d = new Date(iso + "T12:00:00");
        return isNaN(d.getTime()) ? iso : d.toLocaleDateString(I18n.locale(), Locale.LongFormat);
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "dms:oni-whats-new"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: KeyboardFocus.keyboardFocus(win.shown, null)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Hyprland: a click on another window closes it, as with DMS's modals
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
            NumberAnimation { duration: win.calm ? 0 : 150 }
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
        surfaceColor: card.color
        blurX: card.x + card.width * (1 - card.scale) / 2
        blurY: card.y + card.height * (1 - card.scale) / 2
        blurWidth: card.width * card.scale
        blurHeight: card.height * card.scale
        blurRadius: card.radius
    }

    Rectangle {
        id: card
        width: Math.min(600, win.width - 48)
        height: Math.min(head.height + list.contentHeight + Theme.spacingL * 3, win.height * 0.78)
        x: Math.round((win.width - width) / 2)
        y: Math.round(Math.max(24, (win.height - height) * 0.42))
        radius: Theme.cornerRadiusXL
        color: Theme.withAlpha(Theme.surfaceContainer, Theme.popupTransparency)
        border.width: 1
        border.color: Theme.withAlpha(Theme.outline, 0.22)

        opacity: win.shown ? 1 : 0
        scale: win.shown || win.calm ? 1 : 0.96
        Behavior on opacity {
            NumberAnimation { duration: win.calm ? 0 : (win.shown ? 160 : 120); easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: win.calm ? 0 : 180; easing.type: Easing.OutCubic }
        }

        layer.enabled: win.shown
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, Theme.isLightMode ? 0.22 : 0.45)
            shadowBlur: 1.0
            blurMax: 40
            shadowVerticalOffset: 12
        }

        LayoutMirroring.enabled: I18n.isRtl
        LayoutMirroring.childrenInherit: true

        // Clicks on the card must not reach the close-on-click area
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: win.closeRequested()
        }

        Row {
            id: head
            x: Theme.spacingL
            y: Theme.spacingL
            width: card.width - Theme.spacingL * 2
            spacing: Theme.spacingM

            Rectangle {
                id: badge
                width: 44
                height: 44
                radius: 22
                color: Theme.withAlpha(Theme.primary, 0.16)
                DIcon {
                    anchors.centerIn: parent
                    name: "new_releases"
                    size: 24
                    color: Theme.primary
                }
            }

            Column {
                width: head.width - badge.width - closeButton.width - head.spacing * 2
                anchors.verticalCenter: badge.verticalCenter
                spacing: 2

                StyledText {
                    width: parent.width
                    text: win.t("What’s new")
                    font.pixelSize: Theme.fontSizeXLarge
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                    elide: Text.ElideRight
                }

                StyledText {
                    width: parent.width
                    visible: text !== ""
                    text: [win.view && win.view.version ? win.t("ONI BLUE %1").arg(win.view.version) : "",
                           win.english ? "" : win.t("The notes are in English.")].filter(s => s).join(" · ")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    elide: Text.ElideRight
                }
            }

            DIconButton {
                id: closeButton
                iconName: "close"
                Accessible.name: win.t("Close")
                tooltipText: win.t("Close")
                anchors.verticalCenter: badge.verticalCenter
                onClicked: win.closeRequested()
            }
        }

        DFlickable {
            id: list
            x: Theme.spacingL
            y: head.y + head.height + Theme.spacingL
            width: card.width - Theme.spacingL * 2
            height: card.height - y - Theme.spacingL
            contentHeight: body.implicitHeight
            clip: true

            Column {
                id: body
                width: list.width
                spacing: Theme.spacingL

                StyledText {
                    visible: win.sections.length === 0
                    width: parent.width
                    text: win.t("No release notes in this version.")
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

                Repeater {
                    model: win.sections

                    Column {
                        id: section
                        required property var modelData
                        width: body.width
                        spacing: Theme.spacingS

                        StyledText {
                            visible: text !== ""
                            width: parent.width
                            text: section.modelData.title.toUpperCase()
                            font.pixelSize: Theme.fontSizeXSmall
                            font.weight: Font.Medium
                            font.letterSpacing: 1.2
                            color: Theme.primary
                        }

                        StyledText {
                            visible: text !== ""
                            width: parent.width
                            text: section.modelData.hint
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            wrapMode: Text.WordWrap
                        }

                        Repeater {
                            model: section.modelData.notes

                            Column {
                                id: note
                                required property var modelData
                                required property int index
                                // A day's group has its date as its title
                                readonly property bool newDay: section.modelData.dated
                                    && (index === 0 || section.modelData.notes[index - 1].date !== modelData.date)
                                width: section.width
                                spacing: 4
                                topPadding: newDay && index > 0 ? Theme.spacingS : 0

                                StyledText {
                                    visible: note.newDay
                                    width: parent.width
                                    text: win.day(note.modelData.date)
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.surfaceVariantText
                                }

                                Row {
                                    width: parent.width
                                    spacing: Theme.spacingS

                                    Rectangle {
                                        width: 6
                                        height: 6
                                        radius: 3
                                        y: Math.round(noteText.font.pixelSize * 0.55)
                                        color: Theme.withAlpha(Theme.primary, 0.7)
                                    }

                                    StyledText {
                                        id: noteText
                                        width: parent.width - 6 - parent.spacing
                                        text: note.modelData.text
                                        font.pixelSize: Theme.fontSizeMedium
                                        color: Theme.surfaceText
                                        wrapMode: Text.WordWrap
                                        textFormat: Text.PlainText
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
