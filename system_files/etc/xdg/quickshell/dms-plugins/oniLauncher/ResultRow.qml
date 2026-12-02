import QtQuick
import qs.Common
import qs.DCommon.Widgets

// One result in the list
Rectangle {
    id: root
    property var entry: null
    property bool selected: false
    property string trailing: ""
    property bool warn: false
    signal activated
    signal hovered
    signal menuRequested(real x, real y)

    height: 56
    radius: 14
    color: selected ? Theme.withAlpha(warn ? Theme.error : Theme.primary, 0.14) : (area.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.05) : "transparent")

    Behavior on color {
        ColorAnimation {
            duration: Theme.shortDuration
        }
    }

    Rectangle {
        visible: root.selected
        width: 4
        height: 24
        radius: 2
        color: root.warn ? Theme.error : Theme.primary
        anchors.left: parent.left
        anchors.leftMargin: 3
        anchors.verticalCenter: parent.verticalCenter
    }

    ItemIcon {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        size: 36
        value: root.entry ? root.entry.icon : ""
        fallback: root.entry && root.entry.title ? root.entry.title.charAt(0) : "?"
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: 14
        anchors.right: trail.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        StyledText {
            width: parent.width
            text: root.entry ? (root.entry.rich || root.entry.title) : ""
            textFormat: root.entry && root.entry.rich ? Text.StyledText : Text.PlainText
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: 15
            font.weight: Theme.fontWeightMedium
            color: Theme.surfaceText
        }

        StyledText {
            visible: text !== ""
            width: parent.width
            text: root.entry ? (root.entry.richSub || root.entry.subtitle || "") : ""
            textFormat: root.entry && root.entry.richSub ? Text.StyledText : Text.PlainText
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: 12
            color: Theme.surfaceVariantText
        }
    }

    Row {
        id: trail
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Rectangle {
            visible: !!root.entry && !!root.entry.badge
            anchors.verticalCenter: parent.verticalCenter
            height: 22
            width: badge.implicitWidth + 14
            radius: 11
            color: Theme.surfaceContainerHighest

            StyledText {
                id: badge
                anchors.centerIn: parent
                text: root.entry && root.entry.badge ? root.entry.badge : ""
                font.pixelSize: 11
                color: Theme.surfaceVariantText
            }
        }

        Kbd {
            visible: root.selected && root.trailing !== ""
            anchors.verticalCenter: parent.verticalCenter
            k: root.trailing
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
