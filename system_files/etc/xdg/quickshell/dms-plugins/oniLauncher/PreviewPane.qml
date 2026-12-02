import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modals.DLauncherV2 as DmsLauncher

// The pane on the right: the selected item, big, and everything you can do with it.
// It replaces DMS's hidden Tab panel; Tab moves through the actions here.
Rectangle {
    id: root
    required property var api           // LauncherModel
    readonly property var e: api.current
    readonly property var it: e && e.kind === "dms" ? e.item : null
    readonly property bool isClip: !!it && it.type === "clipboard"
    readonly property bool isEmoji: !!e && e.icon.indexOf("unicode:") === 0

    function t(s) {
        return I18n.trFor("oniLauncher", s);
    }

    radius: 22
    color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.75)
    border.width: 1
    border.color: Theme.withAlpha(Theme.outlineVariant, 0.6)
    clip: true

    Flickable {
        anchors.fill: parent
        anchors.margins: 20
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: parent.width
            spacing: 10

            // ── What it is ──
            ItemIcon {
                visible: !!root.e && !root.isClip
                anchors.horizontalCenter: parent.horizontalCenter
                value: root.e ? root.e.icon : ""
                fallback: root.e && root.e.title ? root.e.title.charAt(0) : "?"
                size: root.isEmoji ? 96 : 64
            }

            DmsLauncher.ClipboardLauncherPreview {
                visible: root.isClip && canLoadImage
                width: parent.width
                height: visible ? Math.min(220, width * 0.66) : 0
                entry: root.isClip ? root.it.data : null
            }

            Rectangle {
                visible: root.isClip && !(root.it.data && root.it.data.isImage)
                width: parent.width
                height: Math.min(200, clipText.implicitHeight + 24)
                radius: 14
                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.6)
                clip: true

                StyledText {
                    id: clipText
                    x: 12
                    y: 12
                    width: parent.width - 24
                    text: root.isClip ? String(root.it.data.preview || root.it.name || "") : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAnywhere
                    font.pixelSize: 13
                    isMonospace: true
                    color: Theme.surfaceText
                }
            }

            StyledText {
                visible: !!root.e && !root.isClip
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.e ? root.e.title : ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.pixelSize: 20
                font.weight: Theme.fontWeightBold
                color: Theme.surfaceText
            }

            StyledText {
                visible: text !== ""
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: {
                    if (!root.e || root.isClip)
                        return "";
                    const parts = [];
                    if (root.e.subtitle)
                        parts.push(root.e.subtitle);
                    if (root.e.badge && root.e.kind === "dms")
                        parts.push(root.e.badge);
                    if (root.it && root.it.type === "app") {
                        const cats = root.api.bridge.categoriesOf(root.it);
                        if (cats.length)
                            parts.push(cats[0]);
                    }
                    return parts.join(" · ");
                }
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                font.pixelSize: 13
                color: Theme.surfaceVariantText
            }

            // Web search says exactly what leaves the computer
            Rectangle {
                visible: !!root.e && root.e.kind === "web"
                width: parent.width
                height: webCol.implicitHeight + 20
                radius: 12
                color: Theme.withAlpha(Theme.primary, 0.08)

                Column {
                    id: webCol
                    x: 12
                    y: 10
                    width: parent.width - 24
                    spacing: 4

                    Rectangle {
                        height: 18
                        width: tag.implicitWidth + 12
                        radius: 5
                        color: Theme.primary

                        StyledText {
                            id: tag
                            anchors.centerIn: parent
                            text: root.t("Privacy").toUpperCase()
                            font.pixelSize: 10
                            font.weight: Theme.fontWeightBold
                            color: Theme.onPrimary
                        }
                    }

                    StyledText {
                        width: parent.width
                        text: root.e && root.e.kind === "web" ? root.t("%1 gets what you typed, when you press Enter:").arg(root.e.data.name) : ""
                        wrapMode: Text.Wrap
                        font.pixelSize: 12
                        color: Theme.surfaceVariantText
                    }

                    StyledText {
                        width: parent.width
                        text: root.e && root.e.kind === "web" ? root.e.data.url : ""
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        isMonospace: true
                        font.pixelSize: 11
                        color: Theme.surfaceText
                    }
                }
            }

            Rectangle {
                visible: root.api.currentActions.length > 0
                width: parent.width
                height: 1
                color: Theme.withAlpha(Theme.outlineVariant, 0.7)
            }

            // ── What you can do ──
            Repeater {
                model: root.api.currentActions

                Rectangle {
                    id: line
                    required property var modelData
                    required property int index
                    readonly property bool on: index === root.api.actionIndex
                    width: col.width
                    height: 36
                    radius: 11
                    color: on ? Theme.withAlpha(modelData.danger ? Theme.error : Theme.primary, 0.12) : (lineArea.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.05) : "transparent")

                    DIcon {
                        id: lineIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        name: line.modelData.icon
                        size: 19
                        color: line.modelData.danger ? Theme.error : (line.on ? Theme.primary : Theme.surfaceVariantText)
                    }

                    StyledText {
                        anchors.left: lineIcon.right
                        anchors.leftMargin: 12
                        anchors.right: keys.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        text: line.modelData.label
                        elide: Text.ElideRight
                        font.pixelSize: 14
                        color: line.modelData.danger ? Theme.error : Theme.surfaceText
                    }

                    Row {
                        id: keys
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: line.modelData.keys
                            Kbd {
                                required property string modelData
                                k: modelData
                            }
                        }
                    }

                    MouseArea {
                        id: lineArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.api.run(root.e, line.modelData.id)
                    }
                }
            }

            StyledText {
                visible: !!root.e && root.e.kind === "calc" && root.api.cfg.calcHistory
                width: parent.width
                text: root.t("Results you copy are kept on this computer only. Turn that off in the launcher's settings.")
                wrapMode: Text.Wrap
                font.pixelSize: 12
                color: Theme.outline
            }
        }
    }
}
