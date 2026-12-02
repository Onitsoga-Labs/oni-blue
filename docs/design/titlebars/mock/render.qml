// Renders the real Title bars tab (TitleBarsTab.qml) offscreen with DMS's own Theme and
// widgets, for docs/design/titlebars/*.png. Run by render.sh; not part of the image.
import QtQuick
import Quickshell
import qs.Common
import "oni"

ShellRoot {
    id: shell
    readonly property string scene: Quickshell.env("SCENE") || "default"
    readonly property string outFile: Quickshell.env("OUT") || "/out/titlebars.png"

    FloatingWindow {
        id: win
        implicitWidth: 760
        implicitHeight: 1150
        color: Theme.surface

        // The whole tab, however tall: grabToImage draws it even past the window's edge
        Item {
            id: stage
            width: 760
            height: Math.max(360, tab.implicitHeight)

            Rectangle {
                anchors.fill: parent
                color: Theme.surface
            }
            TitleBarsTab {
                id: tab
                width: parent.width
                height: parent.height
            }
        }
    }

    // Some scenes click something first, the way a person would
    Timer {
        interval: 2500
        running: true
        onTriggered: {
            console.log("render: scene", shell.scene, "windows", (tab.st.windows || []).length, "height", tab.implicitHeight);
            if (shell.scene === "hide-undo" && tab.lastWindow)
                tab.setMode(tab.lastWindow, "nobar", tab.nameOf(tab.lastWindow.class, tab.lastWindow.title, tab.lastWindow.windowTitle));
            shot.start();
        }
    }
    Timer {
        id: shot
        interval: 2000
        onTriggered: stage.grabToImage(r => {
                r.saveToFile(shell.outFile);
                console.log("saved", shell.outFile);
                Qt.callLater(Qt.quit);
            })
    }
}
