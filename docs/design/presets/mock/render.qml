// Renders the real Presets tab (PresetsTab.qml) offscreen with DMS's own Theme and
// widgets, for docs/design/presets/*.png. Run by render.sh; not part of the image.
import QtQuick
import Quickshell
import qs.Common
import "oni"

ShellRoot {
    id: shell
    readonly property string scene: Quickshell.env("SCENE") || "default"
    readonly property string outFile: Quickshell.env("OUT") || "/out/presets.png"

    FloatingWindow {
        implicitWidth: 780
        implicitHeight: 1300
        color: Theme.surface

        Item {
            id: stage
            width: 780
            height: Math.max(400, tab.implicitHeight)
            Rectangle {
                anchors.fill: parent
                color: Theme.surface
            }
            PresetsTab {
                id: tab
                pluginId: "oniPresets"
                width: parent.width
                height: parent.height
            }
        }
    }

    Timer {
        interval: 3500
        running: true
        onTriggered: {
            // "draft": picked but not saved yet (the Save bar and "In use")
            if (shell.scene === "draft") {
                tab.pick("keys", "mac");
                tab.pick("cmd", true);
                tab.pick("gestures", "windows");
            }
            console.log("render: scene", shell.scene, "height", tab.implicitHeight, "state", JSON.stringify(tab.cur), "rtl", I18n.isRtl);
            shot.start();
        }
    }
    Timer {
        id: shot
        interval: 1500
        onTriggered: stage.grabToImage(r => {
                r.saveToFile(shell.outFile);
                console.log("saved", shell.outFile);
                Qt.callLater(Qt.quit);
            })
    }
}
