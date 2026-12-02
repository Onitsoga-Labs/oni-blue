import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Keys and what they do: [Ctrl][↵] New window
Row {
    id: root
    property var keys: []
    property string label: ""
    spacing: 6

    Repeater {
        model: root.keys
        Kbd {
            required property string modelData
            k: modelData
        }
    }

    StyledText {
        text: root.label
        height: 22
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: 13
        color: Theme.surfaceVariantText
    }
}
