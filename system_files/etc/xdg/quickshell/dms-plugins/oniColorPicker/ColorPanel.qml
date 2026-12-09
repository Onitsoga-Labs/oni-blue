import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "ColorMath.js" as CM

// The full view, in the bar popout and the Control Center page:
// the color, every format, shades, text contrast and the recent colors.
Column {
    id: panel

    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniColorPicker", s);
    }

    required property var api
    readonly property var c: api.rgb
    readonly property bool hasColor: c !== null
    readonly property string ink: hasColor ? CM.inkOn(c) : "#FFFFFF"

    width: parent ? parent.width : 360
    spacing: Theme.spacingM

    component Caption: StyledText {
        font.pixelSize: Theme.fontSizeXSmall
        font.weight: Theme.fontWeightMedium
        font.letterSpacing: 1.2
        color: Theme.surfaceVariantText
    }

    // ── The color ──
    Rectangle {
        id: hero
        width: parent.width
        height: 108
        radius: Theme.cornerRadiusL
        color: panel.hasColor ? panel.api.current : Theme.chipSurface
        border.width: 1
        border.color: Theme.withAlpha(Theme.outline, 0.25)
        Behavior on color {
            ColorAnimation { duration: 200 }
        }

        Column {
            visible: panel.hasColor
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theme.spacingM
            spacing: 0

            StyledText {
                width: parent.width
                text: panel.api.textOf(panel.api.defaultFormat)
                isMonospace: true
                font.pixelSize: Theme.fontSizeXLarge
                font.weight: Theme.fontWeightMedium
                color: panel.ink
                elide: Text.ElideRight
            }
            StyledText {
                width: parent.width
                text: CM.nameOf(panel.c, panel.t("Near %1"))
                font.pixelSize: Theme.fontSizeSmall
                color: panel.ink
                opacity: 0.78
                elide: Text.ElideRight
            }
        }

        DIcon {
            visible: panel.hasColor
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Theme.spacingM
            name: "content_copy"
            size: Theme.iconSizeSmall
            color: panel.ink
            opacity: heroArea.containsMouse ? 0.9 : 0.5
        }

        Column {
            visible: !panel.hasColor
            anchors.centerIn: parent
            spacing: Theme.spacingXS

            DIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "colorize"
                size: Theme.iconSize
                color: Theme.primary
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: panel.t("No color yet")
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceText
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: panel.t("Pick one from the screen, or type one below.")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }

        MouseArea {
            id: heroArea
            anchors.fill: parent
            enabled: panel.hasColor
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: panel.api.copy(panel.api.defaultFormat)
        }
    }

    // ── Pick or type ──
    Row {
        width: parent.width
        spacing: Theme.spacingS

        DButton {
            id: pickBtn
            text: panel.api.picking ? panel.t("Picking…") : panel.t("Pick")
            iconName: "colorize"
            enabled: !panel.api.picking
            anchors.verticalCenter: parent.verticalCenter
            onClicked: panel.api.pick()
        }

        DTextField {
            id: entry
            width: parent.width - pickBtn.width - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            placeholderText: panel.t("Type a color: #4f8df5, rgb(…), tomato")
            onAccepted: {
                if (panel.api.use(entry.text)) {
                    entry.clear();
                    entry.isError = false;
                } else {
                    entry.isError = true;
                    entry.shake();
                }
            }
            onTextEdited: entry.isError = false
        }
    }

    // ── Every format ──
    Column {
        visible: panel.hasColor
        width: parent.width
        spacing: 2

        Repeater {
            model: CM.FORMATS

            Rectangle {
                id: fmtRow
                required property var modelData
                readonly property bool isDefault: modelData.id === panel.api.defaultFormat
                width: parent.width
                height: 38
                radius: Theme.cornerRadius
                color: Theme.chipSurface

                StyledText {
                    id: fmtLabel
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    width: 76
                    text: fmtRow.modelData.label
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: fmtRow.isDefault ? Font.Bold : Theme.fontWeightMedium
                    color: fmtRow.isDefault ? Theme.primary : Theme.surfaceVariantText
                }

                StyledText {
                    anchors.left: fmtLabel.right
                    anchors.right: copyIcon.left
                    anchors.rightMargin: Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.api.textOf(fmtRow.modelData.id)
                    isMonospace: true
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceText
                    elide: Text.ElideRight
                }

                DIcon {
                    id: copyIcon
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    name: "content_copy"
                    size: Theme.iconSizeSmall
                    color: rowLayer.containsMouse ? Theme.primary : Theme.surfaceVariantText
                }

                StateLayer {
                    id: rowLayer
                    anchors.fill: parent
                    stateColor: Theme.primary
                    onClicked: panel.api.copy(fmtRow.modelData.id)
                }
            }
        }
    }

    // ── Shades, darker to lighter ──
    Column {
        visible: panel.hasColor
        width: parent.width
        spacing: Theme.spacingXS

        Caption {
            text: panel.t("Shades").toUpperCase()
        }

        Row {
            id: shadeRow
            width: parent.width
            readonly property var list: panel.hasColor ? CM.shades(panel.c, 9) : []
            readonly property int selfAt: panel.hasColor ? CM.shadeAt(panel.c, 9) : -1

            Repeater {
                model: shadeRow.list

                Rectangle {
                    id: shade
                    required property string modelData
                    required property int index
                    readonly property bool isSelf: index === shadeRow.selfAt
                    width: shadeRow.width / shadeRow.list.length
                    height: 30
                    color: modelData
                    topLeftRadius: index === 0 ? Theme.cornerRadius : 0
                    bottomLeftRadius: index === 0 ? Theme.cornerRadius : 0
                    topRightRadius: index === shadeRow.list.length - 1 ? Theme.cornerRadius : 0
                    bottomRightRadius: index === shadeRow.list.length - 1 ? Theme.cornerRadius : 0

                    Rectangle {
                        visible: shade.isSelf || shadeArea.containsMouse
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        radius: 3
                        color: CM.inkOn(CM.fromHex(shade.modelData))
                        opacity: shade.isSelf ? 0.85 : 0.5
                    }

                    MouseArea {
                        id: shadeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.api.use(shade.modelData)
                    }
                }
            }
        }
    }

    // ── Text on this color ──
    Row {
        visible: panel.hasColor
        width: parent.width
        spacing: Theme.spacingS

        Repeater {
            model: [
                { label: panel.t("White text"), ink: "#FFFFFF" },
                { label: panel.t("Black text"), ink: "#000000" }
            ]

            Rectangle {
                id: inkChip
                required property var modelData
                readonly property real ratio: panel.hasColor ? CM.contrast(panel.c, CM.fromHex(modelData.ink)) : 1
                readonly property string grade: ratio >= 7 ? "AAA" : ratio >= 4.5 ? "AA" : ratio >= 3 ? panel.t("Large text") : panel.t("Too low")
                width: (parent.width - parent.spacing) / 2
                height: 44
                radius: Theme.cornerRadius
                color: Theme.chipSurface

                Rectangle {
                    id: sample
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spacingXS + 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: Theme.cornerRadius - 2
                    color: panel.api.current !== "" ? panel.api.current : "transparent"

                    StyledText {
                        anchors.centerIn: parent
                        text: "Aa"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Bold
                        color: inkChip.modelData.ink
                    }
                }

                Column {
                    anchors.left: sample.right
                    anchors.leftMargin: Theme.spacingS
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        width: parent.width
                        text: inkChip.modelData.label + "  " + inkChip.ratio.toFixed(1) + ":1"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                    }
                    StyledText {
                        width: parent.width
                        text: inkChip.grade
                        font.pixelSize: Theme.fontSizeXSmall
                        font.weight: Theme.fontWeightMedium
                        color: inkChip.ratio >= 4.5 ? Theme.primary : Theme.surfaceVariantText
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // ── Recent colors ──
    Column {
        visible: panel.api.recent.length > 0
        width: parent.width
        spacing: Theme.spacingXS

        Item {
            width: parent.width
            height: clearBtn.height

            Caption {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: panel.t("Recent").toUpperCase()
            }

            DButton {
                id: clearBtn
                anchors.right: parent.right
                variant: "text"
                text: panel.t("Clear")
                onClicked: panel.api.clearRecent()
            }
        }

        Flow {
            width: parent.width
            spacing: Theme.spacingXS

            Repeater {
                model: panel.api.recent

                Rectangle {
                    id: dot
                    required property string modelData
                    readonly property bool isCurrent: modelData === panel.api.current
                    width: 30
                    height: 30
                    radius: 15
                    color: modelData
                    border.width: isCurrent ? 2 : 1
                    border.color: isCurrent ? Theme.primary : Theme.withAlpha(Theme.outline, 0.3)
                    scale: dotArea.containsMouse ? 1.12 : 1
                    Behavior on scale {
                        NumberAnimation { duration: 120 }
                    }

                    MouseArea {
                        id: dotArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        // Click: use and copy it. Right-click: remove it.
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton)
                                panel.api.forget(dot.modelData);
                            else
                                panel.api.use(dot.modelData);
                        }
                    }
                }
            }
        }
    }
}
