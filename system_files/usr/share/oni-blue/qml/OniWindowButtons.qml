// Maximize and close for our own Quickshell windows (Wallpapers, Security), at the top
// right like DMS's own windows (DCommon/Widgets/DWindowHeader.qml: no left side for Mac
// mode there either). Right-to-left languages mirror it through the parent's
// LayoutMirroring. Each app links this file into its folder, like OniI18n.qml. The drag
// strip under it (move once the pointer moves, double-click to maximize) lives in each app's shell.qml.
//
//   OniWindowButtons { window: win; words: i18n; icons: root.icons; ink: root.dim; ... }
import QtQuick

Row {
    id: wb
    required property var window          // the FloatingWindow
    required property var words           // OniI18n: "Maximize", "Restore", "Close"
    property string icons: "Material Symbols Rounded"
    property color ink: "#A9AEBC"
    property color closeFill: "#3B4858"   // DMS: secondary_container
    property color closeInk: "#D7E3F7"    // DMS: on_secondary_container
    signal closeRequested

    spacing: 8

    component WinButton: Rectangle {
        id: b
        property string icon
        property string label
        property bool filled: false
        signal clicked
        width: 32; height: 32; radius: 16
        color: filled ? (ma.containsMouse ? Qt.lighter(wb.closeFill, 1.2) : wb.closeFill)
                      : (ma.containsMouse ? Qt.rgba(wb.ink.r, wb.ink.g, wb.ink.b, 0.14) : "transparent")
        scale: ma.pressed ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: 80 } }
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: clicked()
        Text {
            anchors.centerIn: parent
            text: b.icon
            font.family: wb.icons
            font.pixelSize: 18
            color: b.filled ? wb.closeInk : wb.ink
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: b.clicked()
        }
    }

    WinButton {
        icon: wb.window.maximized ? "fullscreen_exit" : "fullscreen"
        label: wb.window.maximized ? wb.words.tr("Restore") : wb.words.tr("Maximize")
        onClicked: wb.window.maximized = !wb.window.maximized
    }
    WinButton {
        icon: "close"
        label: wb.words.tr("Close")
        filled: true
        onClicked: wb.closeRequested()
    }
}
