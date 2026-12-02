import QtQuick
import qs.Common
import qs.DCommon.Widgets

// PINNED · also in the dock
Row {
    id: root
    property string label: ""
    property string icon: ""
    property string extra: ""
    spacing: 8
    height: 30

    DIcon {
        visible: root.icon !== ""
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: 16
        color: Theme.primary
    }

    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        text: root.label.toUpperCase()
        font.pixelSize: 12
        font.weight: Theme.fontWeightBold
        font.letterSpacing: 1.2
        color: Theme.surfaceVariantText
    }

    StyledText {
        visible: root.extra !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: "· " + root.extra
        font.pixelSize: 12
        color: Theme.outline
    }
}
