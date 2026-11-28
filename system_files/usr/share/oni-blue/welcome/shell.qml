// Oni Blue Extras / Welcome: pick optional apps.
// Started by oni-extras: qs -p /usr/share/oni-blue/welcome
//   ONI_EXTRAS_IN   JSON list of apps prepared by oni-extras
//   ONI_EXTRAS_OUT  file this window writes the chosen ids to (one per line)
//   ONI_EXTRAS_MODE "first-run" or "extras"
// Colors come from DMS, so the window matches the wallpaper and theme.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    readonly property bool firstRun: Quickshell.env("ONI_EXTRAS_MODE") === "first-run"
    property var apps: []
    property var groups: []
    property var chosen: ({})     // id -> true
    property var icons: ({})      // id -> url
    property int rev: 0           // bumps when chosen/icons change, so bindings refresh

    // ---- Theme (DMS colors, with a dark fallback) -------------------------
    property var c: ({
        surface: "#111318", container: "#1d2024", high: "#282a2f", highest: "#33353a",
        on_surface: "#e2e2e9", on_surface_variant: "#c4c6d0", outline: "#44474e",
        primary: "#aac7ff", on_primary: "#0a305f", primary_container: "#284777",
        on_primary_container: "#d6e3ff", tertiary: "#ddbce0"
    })
    function col(name, alpha) {
        const v = c[name] || "#ff00ff";
        return alpha === undefined ? v : Qt.alpha(v, alpha);
    }
    readonly property string font: "Google Sans Flex"

    FileView {
        path: Quickshell.env("HOME") + "/.cache/dms/dms-colors.json"
        onLoaded: {
            try {
                const j = JSON.parse(text());
                const mode = j.mode === "light" ? "light" : "dark";
                const src = (j.colors && j.colors[mode]) || {};
                const out = Object.assign({}, root.c);
                const map = { surface: "surface", container: "surface_container", high: "surface_container_high",
                              highest: "surface_container_highest", on_surface: "on_surface",
                              on_surface_variant: "on_surface_variant", outline: "outline_variant",
                              primary: "primary", on_primary: "on_primary", primary_container: "primary_container",
                              on_primary_container: "on_primary_container", tertiary: "tertiary" };
                for (const k in map) if (src[map[k]]) out[k] = src[map[k]];
                root.c = out;
            } catch (e) { console.warn("oni-welcome: colors:", e); }
        }
    }

    // ---- Apps -------------------------------------------------------------
    FileView {
        path: Quickshell.env("ONI_EXTRAS_IN")
        onLoaded: {
            const list = JSON.parse(text());
            const g = [], seen = {}, ch = {};
            for (const a of list) {
                if (!seen[a.group]) { seen[a.group] = true; g.push(a.group); }
                if (a.installed) ch[a.id] = true;
                if (a.icon) root.icons[a.id] = a.icon;
                else if (a.flatpak) root.fetchIcon(a.id);
            }
            root.apps = list; root.groups = g; root.chosen = ch; root.rev++;
        }
    }
    function fetchIcon(id) {
        const x = new XMLHttpRequest();
        x.onreadystatechange = function () {
            if (x.readyState !== XMLHttpRequest.DONE || x.status !== 200) return;
            try { const j = JSON.parse(x.responseText); if (j.icon) { root.icons[id] = j.icon; root.rev++; } } catch (e) {}
        };
        x.open("GET", "https://flathub.org/api/v2/appstream/" + id);
        x.send();
    }
    FileView { id: outFile; path: Quickshell.env("ONI_EXTRAS_OUT") }

    function appsIn(group) { return apps.filter(a => a.group === group); }
    function isOn(id) { return rev >= 0 && chosen[id] === true; }
    function setOn(app, on) {
        const ch = Object.assign({}, chosen);
        if (on) {
            ch[app.id] = true;
            if (app.exclusive) for (const a of apps) if (a.exclusive === app.exclusive && a.id !== app.id) delete ch[a.id];
        } else delete ch[app.id];
        chosen = ch; rev++;
    }
    function groupAllOn(group) { const l = appsIn(group).filter(a => !a.exclusive); return rev >= 0 && l.length > 0 && l.every(a => chosen[a.id]); }
    function setGroup(group, on) { for (const a of appsIn(group)) if (!a.exclusive) setOn(a, on); }
    // What changes when you press the main button
    readonly property int adds: { rev; return apps.filter(a => chosen[a.id] && !a.installed).length; }
    readonly property int removes: { rev; return apps.filter(a => !chosen[a.id] && a.installed).length; }

    function finish(apply) {
        if (apply) outFile.setText(Object.keys(chosen).filter(k => chosen[k]).join("\n") + "\n");
        Qt.quit();
    }

    readonly property var blurbs: ({
        "Games": "Your game library, Windows games included.",
        "Android": "Android apps in their own windows. Pick one.",
        "Creative": "Make art, photos, 3D, video and music.",
        "Recording": "Capture your screen, clips and streams.",
        "Developer": "Notes and virtual machines for building things."
    })

    FloatingWindow {
        id: win
        title: root.firstRun ? "Welcome to Oni Blue" : "Oni Blue Extras"
        implicitWidth: 1080
        implicitHeight: 760
        color: "transparent"
        onClosed: root.finish(false)

        Rectangle {
            anchors.fill: parent
            radius: 28
            color: root.col("surface", 0.94)
            border.color: root.col("outline", 0.6)
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 36
                spacing: 22

                // ---- Header ----
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 18
                    Rectangle {
                        width: 56; height: 56; radius: 18
                        gradient: Gradient {
                            GradientStop { position: 0; color: root.col("primary") }
                            GradientStop { position: 1; color: root.col("tertiary") }
                        }
                        Text { anchors.centerIn: parent; text: "鬼"; font.pixelSize: 28; color: root.col("on_primary") }
                    }
                    ColumnLayout {
                        spacing: 4
                        Text {
                            text: root.firstRun ? "Welcome to Oni Blue" : "Oni Blue Extras"
                            font.family: root.font; font.pixelSize: 30; font.weight: Font.DemiBold
                            color: root.col("on_surface")
                        }
                        Text {
                            text: root.firstRun
                                  ? "Add a few extras to get started, or skip. You can change this any time in Oni Blue Extras."
                                  : "Tick to add, untick to remove. Everything updates on its own."
                            font.family: root.font; font.pixelSize: 15
                            color: root.col("on_surface_variant")
                        }
                    }
                }

                // ---- Sections ----
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width
                        spacing: 26

                        Repeater {
                            model: root.groups
                            delegate: ColumnLayout {
                                id: section
                                required property string modelData
                                Layout.fillWidth: true
                                spacing: 12

                                RowLayout {
                                    Layout.fillWidth: true
                                    ColumnLayout {
                                        spacing: 2
                                        Text {
                                            text: section.modelData
                                            font.family: root.font; font.pixelSize: 19; font.weight: Font.DemiBold
                                            color: root.col("on_surface")
                                        }
                                        Text {
                                            text: root.blurbs[section.modelData] || ""
                                            font.family: root.font; font.pixelSize: 13
                                            color: root.col("on_surface_variant")
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    // "Select all" pill (not for pick-one groups)
                                    Rectangle {
                                        readonly property bool allOn: root.groupAllOn(section.modelData)
                                        visible: root.appsIn(section.modelData).some(a => !a.exclusive) && root.appsIn(section.modelData).length > 1
                                        implicitWidth: selAll.implicitWidth + 28; implicitHeight: 34; radius: 17
                                        color: allOn ? root.col("primary_container") : (selArea.containsMouse ? root.col("highest") : root.col("high"))
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        Text {
                                            id: selAll; anchors.centerIn: parent
                                            text: parent.allOn ? "✓  All selected" : "Select all"
                                            font.family: root.font; font.pixelSize: 13; font.weight: Font.Medium
                                            color: parent.allOn ? root.col("on_primary_container") : root.col("on_surface")
                                        }
                                        MouseArea {
                                            id: selArea; anchors.fill: parent; hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.setGroup(section.modelData, !parent.allOn)
                                        }
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 3
                                    columnSpacing: 12; rowSpacing: 12

                                    Repeater {
                                        model: root.appsIn(section.modelData)
                                        delegate: Rectangle {
                                            id: card
                                            required property var modelData
                                            readonly property bool on: root.isOn(modelData.id)
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            implicitHeight: 92
                                            radius: 20
                                            color: on ? root.col("primary_container", 0.55)
                                                      : (area.containsMouse ? root.col("high") : root.col("container"))
                                            border.width: on ? 2 : 1
                                            border.color: on ? root.col("primary") : root.col("outline", 0.5)
                                            scale: area.pressed ? 0.98 : 1
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            Behavior on scale { NumberAnimation { duration: 90 } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.margins: 16
                                                spacing: 14
                                                // Icon (Flathub artwork, or a letter tile)
                                                Rectangle {
                                                    width: 52; height: 52; radius: 14
                                                    color: root.col("highest")
                                                    readonly property string url: (root.rev, root.icons[card.modelData.id] || "")
                                                    Image {
                                                        id: img; anchors.fill: parent; anchors.margins: 4
                                                        source: parent.url; fillMode: Image.PreserveAspectFit
                                                        smooth: true; mipmap: true; asynchronous: true
                                                        visible: status === Image.Ready
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent; visible: !img.visible
                                                        text: card.modelData.name.charAt(0)
                                                        font.family: root.font; font.pixelSize: 24; font.weight: Font.Bold
                                                        color: root.col("primary")
                                                    }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 3
                                                    RowLayout {
                                                        spacing: 8
                                                        Text {
                                                            text: card.modelData.name
                                                            font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold
                                                            color: root.col("on_surface")
                                                        }
                                                        Rectangle {
                                                            visible: card.modelData.installed
                                                            implicitWidth: instTxt.implicitWidth + 14; implicitHeight: 20; radius: 10
                                                            color: root.col("highest")
                                                            Text { id: instTxt; anchors.centerIn: parent; text: "Installed"
                                                                   font.family: root.font; font.pixelSize: 11; color: root.col("on_surface_variant") }
                                                        }
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: card.modelData.desc
                                                        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                                        font.family: root.font; font.pixelSize: 13
                                                        color: root.col("on_surface_variant")
                                                    }
                                                    Text {
                                                        visible: !!card.modelData.note
                                                        text: card.modelData.note || ""
                                                        font.family: root.font; font.pixelSize: 11; font.italic: true
                                                        color: root.col("on_surface_variant", 0.75)
                                                    }
                                                }
                                                // Check circle
                                                Rectangle {
                                                    width: 26; height: 26; radius: 13
                                                    color: card.on ? root.col("primary") : "transparent"
                                                    border.width: card.on ? 0 : 2
                                                    border.color: root.col("outline")
                                                    Behavior on color { ColorAnimation { duration: 140 } }
                                                    Text { anchors.centerIn: parent; visible: card.on; text: "✓"
                                                           font.pixelSize: 15; font.bold: true; color: root.col("on_primary") }
                                                }
                                            }
                                            MouseArea {
                                                id: area; anchors.fill: parent; hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.setOn(card.modelData, !card.on)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- Footer ----
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Text {
                        Layout.fillWidth: true
                        text: root.adds + root.removes === 0 ? "Nothing selected yet"
                              : [root.adds ? root.adds + " to add" : "", root.removes ? root.removes + " to remove" : ""].filter(s => s).join(" · ")
                        font.family: root.font; font.pixelSize: 14
                        color: root.col("on_surface_variant")
                    }
                    Rectangle {
                        implicitWidth: skipTxt.implicitWidth + 44; implicitHeight: 46; radius: 23
                        color: skipArea.containsMouse ? root.col("high") : "transparent"
                        border.width: 1; border.color: root.col("outline")
                        Text { id: skipTxt; anchors.centerIn: parent; text: root.firstRun ? "Not now" : "Close"
                               font.family: root.font; font.pixelSize: 15; font.weight: Font.Medium; color: root.col("on_surface") }
                        MouseArea { id: skipArea; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: root.finish(false) }
                    }
                    Rectangle {
                        readonly property bool active: root.adds + root.removes > 0
                        implicitWidth: goTxt.implicitWidth + 52; implicitHeight: 46; radius: 23
                        opacity: active ? 1 : 0.45
                        color: goArea.containsMouse && active ? Qt.lighter(root.col("primary"), 1.08) : root.col("primary")
                        Text { id: goTxt; anchors.centerIn: parent
                               text: root.removes && !root.adds ? "Apply changes" : (root.adds ? "Install " + root.adds + (root.removes ? " and apply" : "") : "Install")
                               font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: root.col("on_primary") }
                        MouseArea { id: goArea; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: parent.active ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: if (parent.active) root.finish(true) }
                    }
                }
            }
        }
    }
}
