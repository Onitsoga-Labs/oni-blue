// Oni Blue start-up screen: covers the desktop from the moment Hyprland draws until
// DMS (bar, wallpaper, dock) is up, so a slow first login never shows an empty screen.
// Started by oni-startup-screen.service next to dms.service; it fades out and quits
// once dms.service is ready (or failed, or after 90 s, DMS's own start timeout).
// When DMS is quick (usually), nothing shows: the screen is the same night colour as
// Hyprland's background, and the mark only fades in after 0.6 s.
// OniMark.qml here is a link to /usr/share/oni-blue/mark (Quickshell only loads
// QML from the program's own folder).
// Brand colors only: night #0A1020, cream #F3ECE0, Onibi blue #4F8DF5.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    readonly property color night: "#0A1020"
    readonly property color cream: "#F3ECE0"
    readonly property color muted: "#A9B0C2"
    property real elapsed: 0
    property bool ready: false
    // First login on this account: DMS builds its caches, apps are set up
    property bool firstLogin: false
    // The live USB: what starts is the installer, not a desktop of your own
    property bool live: false
    OniI18n { id: i18n }

    Process {
        command: ["test", "-e", "/usr/libexec/oni-blue/oni-install"]
        running: true
        onExited: code => root.live = code === 0
    }
    Process {
        // (The live USB is never a first login: nothing is set up there)
        command: ["sh", "-c", "test -e /usr/libexec/oni-blue/oni-install || test -e \"${XDG_STATE_HOME:-$HOME/.local/state}/oni-blue/desktop-started\""]
        running: true
        onExited: code => root.firstLogin = code !== 0
    }
    // DMS is ready when its service is (Type=notify)
    Process {
        id: check
        command: ["systemctl", "--user", "show", "-P", "ActiveState", "dms.service"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = text.trim()
                if (s === "active" || s === "failed" || (s === "inactive" && root.elapsed > 10)) root.done()
            }
        }
    }
    Timer {
        interval: 250; repeat: true; running: !root.ready
        onTriggered: {
            root.elapsed += 0.25
            if (root.elapsed >= 90) root.done()
            else if (!check.running) check.running = true
        }
    }
    function done() {
        if (ready) return
        ready = true
        mark.writeMarker = true
    }
    Process {
        id: mark
        property bool writeMarker: false
        running: writeMarker
        command: ["sh", "-c", "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/oni-blue\"; [ -e \"$d/desktop-started\" ] || { mkdir -p \"$d\" && touch \"$d/desktop-started\"; }"]
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "oni-startup"
            color: "transparent"

            // The cover fades out over the ready desktop, then the program quits
            Rectangle {
                id: cover
                anchors.fill: parent
                color: root.night
                opacity: root.ready ? 0 : 1
                Behavior on opacity {
                    SequentialAnimation {
                        PauseAnimation { duration: 300 }   // let the wallpaper and bar draw
                        NumberAnimation { duration: 450; easing.type: Easing.InOutQuad }
                        ScriptAction { script: Qt.quit() }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 28
                    opacity: root.elapsed >= 0.6 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                    OniMark {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.round(Math.min(win.height * 0.24, 260))
                        height: width
                        built: true
                        mode: "cycle"
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.live ? i18n.tr("Getting the installer ready")
                              : root.firstLogin ? i18n.tr("Setting up your desktop") : i18n.tr("Starting your desktop")
                        color: root.cream
                        font { family: "Inter"; pixelSize: 22; weight: Font.Medium }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(win.width * 0.8, 640)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: root.firstLogin
                              ? i18n.tr("The first start takes a little longer while your apps are added in the background.")
                              : i18n.tr("Almost there.")
                        color: root.muted
                        font { family: "Inter"; pixelSize: 15 }
                        opacity: root.elapsed >= 4 ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 400 } }
                    }
                }
            }
        }
    }
}
