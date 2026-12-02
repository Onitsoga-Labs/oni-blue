import QtQuick
import qs.Common
import qs.DCommon.Widgets

// A part or category chip under the search pill: a duotone icon in a soft circle, the
// name, and a count while searching. `caret` marks the More chip, which opens a list.
Rectangle {
    id: root
    property string label: ""
    property string icon: ""             // Phosphor name (Icons.js)
    property string fallback: ""         // Material name, when there's no Phosphor one
    property bool active: false
    property string count: ""
    property bool caret: false
    signal clicked

    readonly property color ink: active ? Theme.onPrimaryContainer : Theme.primary

    implicitHeight: 38
    implicitWidth: row.implicitWidth + (circle.visible ? 18 : 28)
    radius: 19
    color: active ? Theme.primaryContainer : (area.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.06) : "transparent")
    border.width: active ? 0 : 1
    border.color: Theme.outlineVariant

    Accessible.role: Accessible.Button
    Accessible.name: label

    Behavior on color {
        ColorAnimation {
            duration: Theme.shortDuration
        }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.leftMargin: circle.visible ? 6 : 14
        spacing: 7

        Rectangle {
            id: circle
            visible: root.icon !== "" || root.fallback !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            radius: 13
            color: Theme.withAlpha(root.ink, root.active ? 0.14 : 0.1)
            border.width: 1
            border.color: Theme.withAlpha(root.ink, root.active ? 0.3 : 0.22)

            Glyph {
                anchors.centerIn: parent
                name: root.icon
                fallback: root.fallback
                size: 16
                color: root.ink
            }
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            font.pixelSize: 14
            font.weight: root.active ? Theme.fontWeightBold : Font.Normal
            color: root.active ? Theme.onPrimaryContainer : Theme.surfaceVariantText
        }

        StyledText {
            visible: root.count !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.count
            font.pixelSize: 12
            color: root.active ? Theme.onPrimaryContainer : Theme.outline
        }

        Glyph {
            visible: root.caret
            anchors.verticalCenter: parent.verticalCenter
            name: "caret-down"
            fallback: "expand_more"
            size: 14
            color: root.active ? Theme.onPrimaryContainer : Theme.surfaceVariantText
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
