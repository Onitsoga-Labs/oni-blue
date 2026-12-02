import QtQuick
import qs.Common
import qs.DCommon.Widgets

// An app icon, a Material symbol on a soft tile, or an emoji: whatever the item has.
// Values follow DMS's launcher: "material:name", "unicode:😀", "svg+corner:…", or an icon name.
Item {
    id: root
    property string value: ""
    property string fallback: "A"
    property real size: 48
    readonly property bool isSymbol: value.indexOf("material:") === 0

    width: size
    height: size

    Rectangle {
        visible: root.isSymbol
        anchors.fill: parent
        radius: Math.round(root.size * 0.3)
        color: Theme.surfaceContainerHighest

        DIcon {
            anchors.centerIn: parent
            name: root.value.substring(9)
            size: Math.round(root.size * 0.56)
            color: Theme.primary
        }
    }

    AppIconRenderer {
        visible: !root.isSymbol
        anchors.fill: parent
        iconValue: root.isSymbol ? "" : root.value
        iconSize: Math.round(root.size)
        fallbackText: root.fallback
        materialIconSizeAdjustment: root.size * 0.3
        unicodeIconScale: 0.8
    }
}
