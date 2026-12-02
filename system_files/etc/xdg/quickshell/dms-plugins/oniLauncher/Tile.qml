import QtQuick
import qs.Common
import qs.DCommon.Widgets

// One app in the grid
Rectangle {
    id: root
    property var entry: null
    property bool selected: false
    property real iconSize: 52
    signal activated
    signal hovered
    signal menuRequested(real x, real y)

    readonly property string sub: entry && entry.web && entry.subtitle ? entry.subtitle : ""

    radius: 18
    color: selected ? Theme.withAlpha(Theme.primary, 0.14) : (area.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.05) : "transparent")
    border.width: selected ? 2 : 0
    border.color: Theme.withAlpha(Theme.primary, 0.7)

    Behavior on color {
        ColorAnimation {
            duration: Theme.shortDuration
        }
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - 8
        spacing: 8

        ItemIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            value: root.entry ? root.entry.icon : ""
            fallback: root.entry && root.entry.title ? root.entry.title.charAt(0) : "?"
            size: root.iconSize

            // Android apps wear a small Android badge, so they're told apart from a
            // Linux app with the same name (ONI-175)
            Loader {
                active: !!root.entry && root.entry.android === true
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: -4

                sourceComponent: Rectangle {
                    width: 22
                    height: 22
                    radius: 11
                    color: Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: Theme.outlineVariant
                    Accessible.name: "Android"

                    Glyph {
                        anchors.centerIn: parent
                        name: "android-logo"
                        fallback: "android"
                        size: 14
                        color: Theme.primary
                    }
                }
            }
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.entry ? (root.entry.rich || root.entry.title) : ""
            textFormat: root.entry && root.entry.rich ? Text.StyledText : Text.PlainText
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: 13
            color: root.selected ? Theme.surfaceText : Theme.surfaceVariantText
        }

        StyledText {
            visible: root.sub !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.sub
            elide: Text.ElideRight
            font.pixelSize: 11
            color: Theme.outline
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: root.hovered()
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.menuRequested(mouse.x, mouse.y);
            else
                root.activated();
        }
    }
}
