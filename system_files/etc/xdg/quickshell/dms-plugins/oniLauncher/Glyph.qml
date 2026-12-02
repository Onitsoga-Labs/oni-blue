import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "Icons.js" as Icons

// A Phosphor duotone icon (Icons.js): a soft fill with the outline on top. Without the
// font, or for a name Icons.js doesn't have, DMS's Material icon `fallback` stands in.
Item {
    id: root
    property string name: ""
    property string fallback: ""
    property real size: 20
    property color color: Theme.primary

    readonly property var glyphs: duoFont.status === FontLoader.Ready ? (Icons.DUO[name] || null) : null

    implicitWidth: size
    implicitHeight: size

    FontLoader {
        id: duoFont
        source: "file:///usr/share/fonts/phosphor/Phosphor-Duotone.ttf"
    }

    Text {
        anchors.centerIn: parent
        visible: root.glyphs !== null
        text: root.glyphs ? root.glyphs[0] : ""
        font.family: duoFont.name
        font.pixelSize: root.size
        color: root.color
        opacity: 0.2
    }

    Text {
        anchors.centerIn: parent
        visible: root.glyphs !== null
        text: root.glyphs ? root.glyphs[1] : ""
        font.family: duoFont.name
        font.pixelSize: root.size
        color: root.color
    }

    DIcon {
        anchors.centerIn: parent
        visible: root.glyphs === null && root.fallback !== ""
        name: root.fallback
        size: root.size
        color: root.color
    }
}
