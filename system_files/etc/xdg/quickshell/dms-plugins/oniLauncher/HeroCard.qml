import QtQuick
import qs.Common
import qs.DCommon.Widgets

// The calculator or conversion answer, big, as the top result
Rectangle {
    id: root
    property var entry: null
    property bool selected: false
    signal activated
    signal hovered

    function t(s) {
        return I18n.trFor("oniLauncher", s);
    }

    height: 168
    radius: 24
    gradient: Gradient {
        GradientStop {
            position: 0
            color: Theme.withAlpha(Theme.primaryContainer, 0.95)
        }
        GradientStop {
            position: 1
            color: Theme.withAlpha(Theme.primaryContainer, 0.55)
        }
    }
    border.width: 2
    border.color: Theme.withAlpha(Theme.primary, root.selected ? 0.7 : 0.25)

    Row {
        x: 22
        y: 18
        spacing: 8

        DIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.entry ? root.entry.icon.replace("material:", "") : "calculate"
            size: 20
            filled: true
            color: Theme.onPrimaryContainer
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.entry && root.entry.badge ? root.entry.badge : root.t("Calculator")
            font.pixelSize: 13
            font.weight: Theme.fontWeightBold
            color: Theme.onPrimaryContainer
        }
    }

    StyledText {
        x: 22
        y: 50
        width: parent.width - 44
        text: root.entry ? root.entry.subtitle : ""
        elide: Text.ElideRight
        font.pixelSize: 16
        color: Theme.withAlpha(Theme.onPrimaryContainer, 0.75)
    }

    StyledText {
        x: 22
        y: 74
        width: parent.width - 44
        text: root.entry ? root.entry.title : ""
        elide: Text.ElideRight
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 24
        font.pixelSize: 54
        font.weight: Theme.fontWeightBold
        color: Theme.onPrimaryContainer
    }

    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        height: 26
        width: copyHint.implicitWidth + 20
        radius: 13
        color: Theme.withAlpha(Theme.onPrimaryContainer, 0.14)

        StyledText {
            id: copyHint
            anchors.centerIn: parent
            text: "↵ " + I18n.tr("Copy")
            font.pixelSize: 12
            color: Theme.onPrimaryContainer
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: root.hovered()
        onClicked: root.activated()
    }
}
