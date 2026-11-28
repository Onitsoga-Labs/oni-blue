import QtQuick
import Quickshell.Io
import qs.Common
import qs.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash

DashTabComponent {
    id: root

    property var state: ({
        global: "on",
        windows: [],
        buttons: []
    })
    property bool ready: false

    implicitHeight: Math.max(DashMetrics.tabMinHeight, column.implicitHeight + Theme.spacingXL * 2)

    onLiveChanged: {
        if (live)
            refresh()
    }
    Component.onCompleted: refresh()

    function refresh() {
        run(["hyprbars-toggle", "json"])
    }

    function run(cmd) {
        if (proc.running)
            return
        proc.command = cmd
        proc.running = true
    }

    function applyState(text) {
        try {
            state = JSON.parse(text)
            ready = true
        } catch (e) {
            ready = false
        }
    }

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: root.applyState(text)
        }
        onExited: code => {
            if (code !== 0)
                root.ready = false
        }
    }

    component Chip: Rectangle {
        id: chip
        property string label
        property bool selected: false
        property bool filled: selected
        signal picked()

        implicitWidth: labelItem.implicitWidth + Theme.spacingL * 2
        implicitHeight: 36
        width: implicitWidth
        height: 36
        radius: height / 2
        color: filled ? Theme.primary : Theme.surfaceContainerHigh

        StyledText {
            id: labelItem
            anchors.centerIn: parent
            text: chip.label
            color: chip.filled ? Theme.onPrimary : Theme.surfaceText
            font.pixelSize: Theme.fontSizeMedium
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.picked()
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: Theme.spacingL
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: Math.min(parent.width, 720)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingL

            Column {
                width: parent.width
                spacing: Theme.spacingXS

                StyledText {
                    text: "Title bars"
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeXXLarge
                    font.weight: 600
                }
                StyledText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Each choice is saved for that app. Reopen a window to see it. Buttons show up the next time you log in."
                    color: Theme.surfaceTextMedium
                    font.pixelSize: Theme.fontSizeMedium
                }
            }

            Rectangle {
                width: parent.width
                height: globalRow.implicitHeight + Theme.spacingL * 2
                radius: Theme.cornerRadiusL
                color: Theme.surfaceContainer

                Row {
                    id: globalRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Theme.spacingL
                    anchors.rightMargin: Theme.spacingL
                    spacing: Theme.spacingM

                    Column {
                        width: parent.width - chips.implicitWidth - parent.spacing
                        spacing: Theme.spacingXXS
                        anchors.verticalCenter: parent.verticalCenter

                        StyledText {
                            text: "All title bars"
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: 600
                        }
                        StyledText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Apps you set one by one stay as you set them."
                            color: Theme.surfaceTextMedium
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }

                    Row {
                        id: chips
                        spacing: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter

                        Chip {
                            label: "On"
                            selected: root.state.global !== "off"
                            onPicked: root.run(["hyprbars-toggle", "global", "on"])
                        }
                        Chip {
                            label: "Off"
                            selected: root.state.global === "off"
                            onPicked: root.run(["hyprbars-toggle", "global", "off"])
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: windowCol.implicitHeight + Theme.spacingL * 2
                radius: Theme.cornerRadiusL
                color: Theme.surfaceContainer

                Column {
                    id: windowCol
                    width: parent.width - Theme.spacingL * 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Theme.spacingL
                    spacing: Theme.spacingM

                    StyledText {
                        text: "Open windows"
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: 600
                    }

                    StyledText {
                        visible: root.ready && root.state.windows.length === 0
                        text: "No windows are open."
                        color: Theme.surfaceTextMedium
                        font.pixelSize: Theme.fontSizeMedium
                    }

                    Repeater {
                        model: root.state.windows

                        delegate: Column {
                            required property var modelData
                            width: windowCol.width
                            spacing: Theme.spacingS

                            Column {
                                width: parent.width
                                spacing: 2

                                StyledText {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: modelData.title || modelData.class
                                    color: Theme.surfaceText
                                    font.pixelSize: Theme.fontSizeMedium
                                }
                                StyledText {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: modelData.count > 1 ? modelData.class + "  ·  " + modelData.count + " windows" : modelData.class
                                    color: Theme.surfaceTextMedium
                                    font.pixelSize: Theme.fontSizeSmall
                                }
                            }

                            Row {
                                spacing: Theme.spacingS

                                // Auto: a bar only when the app doesn't draw its own
                                Chip {
                                    label: "Auto"
                                    selected: modelData.mode !== "bar" && modelData.mode !== "nobar"
                                    onPicked: root.run(["hyprbars-toggle", "set", modelData.class, "auto"])
                                }
                                Chip {
                                    label: "On"
                                    selected: modelData.mode === "bar"
                                    onPicked: root.run(["hyprbars-toggle", "set", modelData.class, "bar"])
                                }
                                Chip {
                                    label: "Off"
                                    selected: modelData.mode === "nobar"
                                    onPicked: root.run(["hyprbars-toggle", "set", modelData.class, "nobar"])
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: buttonCol.implicitHeight + Theme.spacingL * 2
                radius: Theme.cornerRadiusL
                color: Theme.surfaceContainer

                Column {
                    id: buttonCol
                    width: parent.width - Theme.spacingL * 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Theme.spacingL
                    spacing: Theme.spacingM

                    Column {
                        width: parent.width
                        spacing: Theme.spacingXXS

                        StyledText {
                            text: "Buttons"
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: 600
                        }
                        StyledText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Hyprland adds these the next time you log in. It cannot replace the ones already on screen."
                            color: Theme.surfaceTextMedium
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: Theme.spacingS

                        Repeater {
                            model: root.state.buttons

                            delegate: Chip {
                                required property var modelData
                                label: modelData.label + "  ×"
                                filled: true
                                onPicked: root.run(["hyprbars-toggle", "button-remove", modelData.id])
                            }
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: Theme.spacingS

                        Repeater {
                            model: [
                                { id: "close", label: "Close" },
                                { id: "maximize", label: "Maximize" },
                                { id: "fullscreen", label: "Fullscreen" },
                                { id: "float", label: "Float" }
                            ]

                            delegate: Chip {
                                required property var modelData
                                visible: !(root.state.buttons || []).some(b => b.id === modelData.id)
                                label: "+  " + modelData.label
                                onPicked: root.run(["hyprbars-toggle", "button-add", modelData.id])
                            }
                        }
                    }
                }
            }
        }
    }
}
