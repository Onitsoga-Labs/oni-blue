import QtQuick
import qs.Common
import qs.DCommon.Widgets

// A key cap: "Esc", "↵", "Ctrl"
Rectangle {
    id: root
    property string k: ""
    implicitWidth: Math.max(22, label.implicitWidth + 12)
    implicitHeight: 22
    radius: 6
    color: Theme.surfaceContainerHighest
    border.width: 1
    border.color: Theme.outlineVariant

    StyledText {
        id: label
        anchors.centerIn: parent
        text: root.k
        font.pixelSize: 12
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceVariantText
    }
}
