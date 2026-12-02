// Oni Blue launcher: design mockups (ONI-128). Not the launcher itself.
// Static data, drawn with DMS's Theme colors, Google Sans Flex and Material Symbols.
// Rendered offscreen by render.sh: MOCK_SCENE picks the scene, the PNG goes to /out.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io

ShellRoot {
    id: shell

    readonly property string scene: Quickshell.env("MOCK_SCENE") || "grid"
    readonly property string outFile: Quickshell.env("MOCK_OUT") || ("/out/" + scene + ".png")

    FileView {
        id: colorsFile
        path: Quickshell.env("MOCK_COLORS") || "/work/colors-blue.json"
        blockLoading: true
    }
    readonly property var c: JSON.parse(colorsFile.text())

    FontLoader {
        id: symFont
        source: "file:///tmp/fonts/MaterialSymbolsRounded.ttf"
    }
    readonly property string sans: "Google Sans Flex"
    readonly property string sym: symFont.name

    function ic(name) {
        return "file:///work/icons/" + name;
    }
    function alpha(col, a) {
        const q = Qt.color(col);
        return Qt.rgba(q.r, q.g, q.b, a);
    }

    // ── Small pieces ──
    component Sym: Text {
        property string name: ""
        property real size: 22
        property bool fill: false
        text: name
        font.family: shell.sym
        font.pixelSize: size
        font.variableAxes: ({ "FILL": fill ? 1 : 0, "wght": 400, "opsz": 24 })
        color: shell.c.on_surface_variant
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
    }
    component T: Text {
        font.family: shell.sans
        font.pixelSize: 15
        color: shell.c.on_surface
        textFormat: Text.StyledText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    component Kbd: Rectangle {
        property string k: ""
        implicitWidth: Math.max(22, kt.implicitWidth + 12)
        implicitHeight: 22
        radius: 6
        color: shell.c.surface_container_highest
        border.width: 1
        border.color: shell.c.outline_variant
        T {
            id: kt
            anchors.centerIn: parent
            text: parent.k
            font.pixelSize: 12
            font.weight: Font.Medium
            color: shell.c.on_surface_variant
        }
    }
    component Hint: Row {
        property var keys: []
        property string label: ""
        spacing: 6
        Repeater {
            model: parent.keys
            Kbd { k: modelData }
        }
        T {
            text: parent.label
            font.pixelSize: 13
            color: shell.c.on_surface_variant
            height: 22
        }
    }
    component Chip: Rectangle {
        property string label: ""
        property string icon: ""
        property bool active: false
        property string count: ""
        implicitHeight: 34
        implicitWidth: chipRow.implicitWidth + 28
        radius: 17
        color: active ? shell.c.primary_container : "transparent"
        border.width: active ? 0 : 1
        border.color: shell.c.outline_variant
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6
            Sym {
                visible: parent.parent.icon !== ""
                name: parent.parent.icon
                size: 18
                fill: parent.parent.active
                color: parent.parent.active ? shell.c.on_primary_container : shell.c.on_surface_variant
                height: 34
            }
            T {
                text: parent.parent.label
                font.pixelSize: 14
                font.weight: parent.parent.active ? Font.DemiBold : Font.Normal
                color: parent.parent.active ? shell.c.on_primary_container : shell.c.on_surface_variant
                height: 34
            }
            T {
                visible: parent.parent.count !== ""
                text: parent.parent.count
                font.pixelSize: 12
                color: shell.c.outline
                height: 34
            }
        }
    }
    // An app icon from a file, or a lettered tile when there is none (web apps here).
    component AppIcon: Item {
        property string src: ""
        property string letter: ""
        property color tint: shell.c.primary
        property real size: 48
        width: size
        height: size
        Image {
            id: img
            anchors.fill: parent
            visible: parent.src !== "" && status === Image.Ready
            source: parent.src !== "" ? shell.ic(parent.src) : ""
            sourceSize: Qt.size(parent.size * 2, parent.size * 2)
            smooth: true
            mipmap: true
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: parent.size * 0.06
            visible: !img.visible
            radius: width * 0.28
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(tint, 1.15) }
                GradientStop { position: 1; color: Qt.darker(tint, 1.25) }
            }
            T {
                anchors.centerIn: parent
                text: letter
                font.pixelSize: parent.height * 0.5
                font.weight: Font.Bold
                color: "#ffffff"
            }
        }
    }
    component Tile: Rectangle {
        property string src: ""
        property string letter: ""
        property color tint: shell.c.primary
        property string label: ""
        property string sub: ""
        property color subDot: "transparent"
        property bool selected: false
        property real iconSize: 52
        implicitWidth: 112
        implicitHeight: sub !== "" ? 124 : 108
        radius: 18
        color: selected ? shell.alpha(shell.c.primary, 0.14) : "transparent"
        border.width: selected ? 2 : 0
        border.color: shell.alpha(shell.c.primary, 0.7)
        Column {
            anchors.centerIn: parent
            spacing: 8
            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                src: parent.parent.src
                letter: parent.parent.letter
                tint: parent.parent.tint
                size: parent.parent.iconSize
            }
            T {
                width: 104
                horizontalAlignment: Text.AlignHCenter
                text: parent.parent.label
                font.pixelSize: 13
                color: parent.parent.selected ? shell.c.on_surface : shell.c.on_surface_variant
            }
            Row {
                visible: parent.parent.sub !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 5
                Rectangle {
                    width: 7
                    height: 7
                    radius: 4
                    color: parent.parent.parent.subDot
                    anchors.verticalCenter: parent.verticalCenter
                }
                T {
                    text: parent.parent.parent.sub
                    font.pixelSize: 11
                    color: shell.c.outline
                }
            }
        }
    }
    component SectionTitle: Row {
        property string label: ""
        property string icon: ""
        property string extra: ""
        spacing: 8
        height: 28
        Sym {
            name: parent.icon
            size: 16
            color: shell.c.primary
            height: 28
        }
        T {
            text: parent.label.toUpperCase()
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.letterSpacing: 1.2
            color: shell.c.on_surface_variant
            height: 28
        }
        T {
            text: parent.extra
            font.pixelSize: 12
            color: shell.c.outline
            height: 28
        }
    }
    component ResultRow: Rectangle {
        property string src: ""
        property string symbol: ""
        property string letter: ""
        property color tint: shell.c.primary
        property string title: ""
        property string sub: ""
        property string badge: ""
        property bool selected: false
        property string trailing: ""
        width: parent ? parent.width : 400
        height: 56
        radius: 14
        color: selected ? shell.alpha(shell.c.primary, 0.14) : "transparent"
        Rectangle {
            visible: parent.selected
            width: 4
            height: 24
            radius: 2
            color: shell.c.primary
            anchors.left: parent.left
            anchors.leftMargin: 3
            anchors.verticalCenter: parent.verticalCenter
        }
        Item {
            id: rIcon
            width: 36
            height: 36
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            AppIcon {
                visible: parent.parent.symbol === ""
                anchors.fill: parent
                size: 36
                src: parent.parent.src
                letter: parent.parent.letter
                tint: parent.parent.tint
            }
            Rectangle {
                visible: parent.parent.symbol !== ""
                anchors.fill: parent
                radius: 11
                color: shell.c.surface_container_highest
                Sym {
                    anchors.centerIn: parent
                    name: parent.parent.parent.symbol
                    size: 20
                    color: shell.c.primary
                }
            }
        }
        Column {
            anchors.left: rIcon.right
            anchors.leftMargin: 14
            anchors.right: trail.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            T {
                width: parent.width
                text: parent.parent.title
                font.pixelSize: 15
                font.weight: Font.Medium
            }
            T {
                visible: parent.parent.sub !== ""
                width: parent.width
                text: parent.parent.sub
                font.pixelSize: 12
                color: shell.c.on_surface_variant
            }
        }
        Row {
            id: trail
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Rectangle {
                visible: parent.parent.badge !== ""
                height: 22
                width: bt.implicitWidth + 14
                radius: 11
                color: shell.c.surface_container_highest
                T {
                    id: bt
                    anchors.centerIn: parent
                    text: parent.parent.parent.badge
                    font.pixelSize: 11
                    color: shell.c.on_surface_variant
                }
            }
            Kbd {
                visible: parent.parent.selected && parent.parent.trailing !== ""
                k: parent.parent.trailing
            }
        }
    }

    // ── The launcher frame: search pill, scope chips, content, key hints ──
    component Launcher: Item {
        id: fr
        property string query: ""
        property string placeholder: "Search apps, files, settings and more"
        property string modeLabel: ""
        property string modeIcon: ""
        property var chips: []
        property int activeChip: 0
        property var hints: []
        property string status: ""
        default property alias content: body.data
        width: 1000
        height: 660

        // soft shadow (software renderer: no effects)
        Repeater {
            model: 14
            Rectangle {
                readonly property real g: (index + 1) * 3
                x: -g
                y: -g + 16
                width: fr.width + 2 * g
                height: fr.height + 2 * g
                radius: 30 + g
                color: Qt.rgba(0, 0, 0, 0.045)
            }
        }
        Rectangle {
            id: panelBg
            anchors.fill: parent
            radius: 30
            color: shell.alpha(shell.c.surface_container, 0.90)
            border.width: 1
            border.color: shell.alpha(shell.c.outline_variant, 0.8)
        }
        // search pill
        Rectangle {
            id: pill
            x: 20
            y: 20
            width: parent.width - 40
            height: 64
            radius: 22
            color: shell.c.surface_container_high
            border.width: 2
            border.color: shell.alpha(shell.c.primary, 0.55)
            Image {
                id: mark
                visible: fr.modeLabel === ""
                source: shell.ic("mark-primary.svg")
                width: 30
                height: 30
                sourceSize: Qt.size(60, 60)
                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.verticalCenter: parent.verticalCenter
            }
            Rectangle {
                id: modeChip
                visible: fr.modeLabel !== ""
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                height: 40
                width: mcRow.implicitWidth + 24
                radius: 14
                color: shell.c.primary_container
                Row {
                    id: mcRow
                    anchors.centerIn: parent
                    spacing: 6
                    Sym {
                        name: fr.modeIcon
                        size: 20
                        fill: true
                        color: shell.c.on_primary_container
                        height: 40
                    }
                    T {
                        text: fr.modeLabel
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: shell.c.on_primary_container
                        height: 40
                    }
                }
            }
            T {
                id: qText
                anchors.left: fr.modeLabel !== "" ? modeChip.right : mark.right
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: fr.query !== "" ? fr.query : fr.placeholder
                textFormat: Text.PlainText
                font.pixelSize: 21
                color: fr.query !== "" ? shell.c.on_surface : shell.c.outline
            }
            Rectangle {
                // caret
                visible: true
                anchors.left: fr.query !== "" ? qText.right : qText.left
                anchors.leftMargin: fr.query !== "" ? 2 : -2
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: 26
                radius: 1
                color: shell.c.primary
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                T {
                    text: fr.status
                    font.pixelSize: 13
                    color: shell.c.outline
                    height: 26
                }
                Kbd { k: "Esc" }
            }
        }
        // scope chips
        Row {
            id: chipBar
            visible: fr.chips.length > 0
            x: 24
            y: pill.y + pill.height + 14
            spacing: 8
            Repeater {
                model: fr.chips
                Chip {
                    label: modelData[0]
                    icon: modelData[1]
                    count: modelData.length > 2 ? modelData[2] : ""
                    active: index === fr.activeChip
                }
            }
        }
        Item {
            id: body
            x: 20
            y: (chipBar.visible ? chipBar.y + chipBar.height : pill.y + pill.height) + 14
            width: parent.width - 40
            height: foot.y - y - 8
            clip: true
        }
        // footer: key hints
        Rectangle {
            id: foot
            x: 1
            width: parent.width - 2
            height: 48
            y: parent.height - height - 1
            color: shell.alpha(shell.c.surface_container_low, 0.75)
            bottomLeftRadius: 29
            bottomRightRadius: 29
            Rectangle {
                width: parent.width
                height: 1
                color: shell.alpha(shell.c.outline_variant, 0.7)
            }
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 24
                anchors.verticalCenter: parent.verticalCenter
                spacing: 22
                Repeater {
                    model: fr.hints
                    Hint {
                        keys: modelData[0]
                        label: modelData[1]
                    }
                }
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 24
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Sym { name: "tune"; size: 16; height: 22; color: shell.c.outline }
                T { text: "DMS Settings → Plugins → Launcher"; font.pixelSize: 12; color: shell.c.outline; height: 22 }
            }
        }
    }

    // Right-hand preview pane used by search, calculator and emoji scenes.
    component Preview: Rectangle {
        default property alias content: pv.data
        radius: 22
        color: shell.alpha(shell.c.surface_container_high, 0.75)
        border.width: 1
        border.color: shell.alpha(shell.c.outline_variant, 0.6)
        Item {
            id: pv
            anchors.fill: parent
            anchors.margins: 20
        }
    }
    component ActionLine: Rectangle {
        property string icon: ""
        property string label: ""
        property var keys: []
        property bool first: false
        property bool danger: false
        width: parent ? parent.width : 300
        height: 36
        radius: 11
        color: first ? shell.alpha(shell.c.primary, 0.12) : "transparent"
        Sym {
            id: alIcon
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            name: parent.icon
            size: 19
            color: parent.danger ? shell.c.error : (parent.first ? shell.c.primary : shell.c.on_surface_variant)
        }
        T {
            anchors.left: alIcon.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: parent.label
            font.pixelSize: 14
            color: parent.danger ? shell.c.error : shell.c.on_surface
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater {
                model: parent.parent.keys
                Kbd { k: modelData }
            }
        }
    }

    // ── Scenes ──
    readonly property var appChips: [["All", "apps"], ["Web apps", "language", "9"], ["Internet", "public"], ["Office", "description"], ["Graphics", "palette"], ["Media", "play_circle"], ["System", "settings"], ["Utilities", "construction"]]

    Component {
        id: sceneGrid
        Launcher {
            chips: shell.appChips
            activeChip: 0
            status: "46 apps"
            hints: [[["↵"], "Open"], [["Ctrl", "↵"], "New window"], [["Tab"], "Actions"], [["Ctrl", "1–7"], "Jump to a part"], [["?", "=", ":", ">"], "Triggers"]]
            Column {
                anchors.fill: parent
                anchors.leftMargin: 4
                spacing: 4
                SectionTitle { label: "Pinned"; icon: "push_pin"; extra: "· also in the dock" }
                Row {
                    spacing: 8
                    Tile { src: "oni-browser-picker.svg"; label: "Browser"; selected: true }
                    Tile { src: "com.mitchellh.ghostty.png"; label: "Ghostty" }
                    Tile { src: "dev.duxlabs.files.svg"; label: "Files" }
                    Tile { letter: "G"; tint: "#d9534f"; label: "Gmail · Work" }
                    Tile { src: "org.gnome.Calendar.svg"; label: "Calendar" }
                    Tile { src: "org.gnome.Papers.svg"; label: "PDF Viewer" }
                    Tile { src: "keepassxc.svg"; label: "KeePassXC" }
                    Tile { src: "io.github.kolunmi.Bazaar.svg"; label: "Bazaar" }
                }
                Item { width: 1; height: 6 }
                SectionTitle { label: "All apps"; icon: "apps"; extra: "· A–Z, most used first in search" }
                Grid {
                    columns: 8
                    rowSpacing: 0
                    columnSpacing: 8
                    Tile { src: "org.gnome.FileRoller.svg"; label: "Archive Manager" }
                    Tile { src: "org.gnome.Calculator.svg"; label: "Calculator" }
                    Tile { src: "org.gnome.Calendar.svg"; label: "Calendar" }
                    Tile { src: "io.github.celluloid_player.Celluloid.svg"; label: "Celluloid" }
                    Tile { src: "org.gnome.Snapshot.svg"; label: "Camera" }
                    Tile { src: "org.gnome.baobab.svg"; label: "Disk Usage" }
                    Tile { src: "org.gnome.DiskUtility.svg"; label: "Disks" }
                    Tile { src: "com.github.tchx84.Flatseal.svg"; label: "Flatseal" }
                    Tile { src: "org.gnome.font-viewer.svg"; label: "Fonts" }
                    Tile { src: "com.mitchellh.ghostty.png"; label: "Ghostty" }
                    Tile { src: "org.gnome.Loupe.svg"; label: "Image Viewer" }
                    Tile { src: "org.kde.kdenlive.svg"; label: "Kdenlive" }
                    Tile { src: "org.gnome.Meld.svg"; label: "Meld" }
                    Tile { src: "io.missioncenter.MissionCenter.svg"; label: "Mission Center" }
                    Tile { src: "org.gnome.Decibels.svg"; label: "Music Player" }
                    Tile { src: "com.obsproject.Studio.svg"; label: "OBS Studio" }
                }
            }
        }
    }

    Component {
        id: sceneSearch
        Launcher {
            query: "cal"
            chips: [["All", "apps", "8"], ["Apps", "grid_view", "2"], ["Web apps", "language", "1"], ["Files", "folder", "2"], ["Settings", "settings", "1"]]
            activeChip: 0
            status: "8 results"
            hints: [[["↵"], "Open"], [["Ctrl", "↵"], "New window"], [["Tab"], "Actions"], [["↑", "↓"], "Move"], [["Ctrl", "Tab"], "Next part"]]
            Item {
                anchors.fill: parent
                Column {
                    id: list
                    width: 540
                    spacing: 2
                    SectionTitle { label: "Apps"; icon: "grid_view" }
                    ResultRow { src: "org.gnome.Calendar.svg"; title: "<b><font color='" + shell.c.primary + "'>Cal</font></b>endar"; sub: "Organize your schedule · opened 2 hours ago"; badge: "Flatpak"; selected: true; trailing: "↵" }
                    ResultRow { src: "org.gnome.Calculator.svg"; title: "<b><font color='" + shell.c.primary + "'>Cal</font></b>culator"; sub: "Perform arithmetic, scientific or financial calculations"; badge: "Flatpak" }
                    SectionTitle { label: "Web apps"; icon: "language" }
                    ResultRow { letter: "C"; tint: "#4f8df5"; title: "Google <b><font color='" + shell.c.primary + "'>Cal</font></b>endar"; sub: "Helium · Work"; badge: "Web app" }
                    SectionTitle { label: "Files"; icon: "folder" }
                    ResultRow { symbol: "picture_as_pdf"; title: "school-<b><font color='" + shell.c.primary + "'>cal</font></b>endar-2027.pdf"; sub: "~/Documents/Family · 2.1 MB · yesterday" }
                    SectionTitle { label: "Settings"; icon: "settings" }
                    ResultRow { symbol: "calendar_month"; title: "First day of the week"; sub: "DMS Settings → Time & weather" }
                    ResultRow { symbol: "travel_explore"; title: "Search the web for “cal”"; sub: "DuckDuckGo · opens through the browser picker"; badge: "!" }
                }
                Preview {
                    x: list.width + 16
                    width: parent.width - x
                    height: parent.height - 6
                    Column {
                        anchors.fill: parent
                        spacing: 10
                        AppIcon { src: "org.gnome.Calendar.svg"; size: 64; anchors.horizontalCenter: parent.horizontalCenter }
                        Column {
                            width: parent.width
                            spacing: 2
                            T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Calendar"; font.pixelSize: 22; font.weight: Font.DemiBold }
                            T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Organize your schedule · Flatpak · Office"; font.pixelSize: 13; color: shell.c.on_surface_variant }
                        }
                        Rectangle { width: parent.width; height: 1; color: shell.alpha(shell.c.outline_variant, 0.7) }
                        Column {
                            width: parent.width
                            spacing: 2
                            ActionLine { first: true; icon: "open_in_new"; label: "Open"; keys: ["↵"] }
                            ActionLine { icon: "add_box"; label: "New window"; keys: ["Ctrl", "↵"] }
                            ActionLine { icon: "event"; label: "New event  · app action"; keys: [] }
                            ActionLine { icon: "push_pin"; label: "Pin to dock"; keys: ["Ctrl", "P"] }
                            ActionLine { icon: "edit"; label: "Edit name, icon, launch options"; keys: ["Ctrl", "E"] }
                            ActionLine { icon: "visibility_off"; label: "Hide from the launcher"; keys: ["Ctrl", "H"] }
                            ActionLine { icon: "delete"; label: "Uninstall…"; danger: true; keys: [] }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: sceneCalc
        Launcher {
            query: "(1299 × 0.85) + 49.99"
            status: "Calculator"
            hints: [[["↵"], "Copy result"], [["Shift", "↵"], "Type it into the app"], [["Tab"], "Other formats"], [["="], "Calculator only"]]
            Item {
                anchors.fill: parent
                Column {
                    id: cl
                    width: 560
                    spacing: 12
                    Rectangle {
                        width: parent.width
                        height: 214
                        radius: 24
                        gradient: Gradient {
                            GradientStop { position: 0; color: shell.alpha(shell.c.primary_container, 0.95) }
                            GradientStop { position: 1; color: shell.alpha(shell.c.primary_container, 0.55) }
                        }
                        border.width: 2
                        border.color: shell.alpha(shell.c.primary, 0.6)
                        Sym { name: "calculate"; size: 22; fill: true; color: shell.c.on_primary_container; x: 22; y: 22; height: 24 }
                        T { x: 52; y: 22; height: 24; text: "Calculator"; font.pixelSize: 13; font.weight: Font.DemiBold; color: shell.c.on_primary_container }
                        T { x: 22; y: 62; text: "(1299 × 0.85) + 49.99 ="; font.pixelSize: 17; color: shell.alpha(shell.c.on_primary_container, 0.75) }
                        T { x: 22; y: 92; text: "1,154.14"; font.pixelSize: 64; font.weight: Font.DemiBold; color: shell.c.on_primary_container }
                        Row {
                            x: 22
                            y: 172
                            spacing: 8
                            Rectangle {
                                height: 26; width: cp.implicitWidth + 20; radius: 13; color: shell.alpha(shell.c.on_primary_container, 0.14)
                                T { id: cp; anchors.centerIn: parent; text: "↵ Copy 1154.14"; font.pixelSize: 12; color: shell.c.on_primary_container }
                            }
                            Rectangle {
                                height: 26; width: cp2.implicitWidth + 20; radius: 13; color: "transparent"; border.width: 1; border.color: shell.alpha(shell.c.on_primary_container, 0.3)
                                T { id: cp2; anchors.centerIn: parent; text: "1154.1350 exact"; font.pixelSize: 12; color: shell.c.on_primary_container }
                            }
                        }
                    }
                    SectionTitle { label: "Also try"; icon: "swap_horiz"; extra: "· unit conversion works offline" }
                    ResultRow { symbol: "straighten"; title: "5 km in mi"; sub: "= 3.107 mi"; badge: "Length" }
                    ResultRow { symbol: "device_thermostat"; title: "72 °F to °C"; sub: "= 22.2 °C"; badge: "Temperature" }
                    ResultRow { symbol: "sd_storage"; title: "1.5 GB in MiB"; sub: "= 1,430.51 MiB"; badge: "Data" }
                }
                Preview {
                    x: cl.width + 16
                    width: parent.width - x
                    height: parent.height - 6
                    Column {
                        anchors.fill: parent
                        spacing: 10
                        SectionTitle { label: "Recent results"; icon: "history" }
                        Repeater {
                            model: [["240 / 3 × 1.07", "85.60"], ["15% of 86.40", "12.96"], ["2^16", "65,536"], ["sqrt(2) × 210", "296.98"], ["1 in in mm", "25.4 mm"], ["0x1F + 7", "38"]]
                            Rectangle {
                                width: parent.width
                                height: 50
                                radius: 12
                                color: shell.alpha(shell.c.surface_container_highest, 0.6)
                                T { x: 14; y: 6; text: modelData[0]; font.pixelSize: 12; color: shell.c.on_surface_variant }
                                T { x: 14; y: 24; text: modelData[1]; font.pixelSize: 17; font.weight: Font.Medium }
                            }
                        }
                        T { width: parent.width; wrapMode: Text.WordWrap; text: "Kept on this computer only. Turn history off in the Calculator part."; font.pixelSize: 12; color: shell.c.outline }
                    }
                }
            }
        }
    }

    Component {
        id: sceneEmoji
        Launcher {
            query: "heart"
            modeLabel: "Emoji"
            modeIcon: "mood"
            chips: [["Recent", "history"], ["Smileys", "sentiment_satisfied"], ["People", "waving_hand"], ["Nature", "eco"], ["Food", "restaurant"], ["Travel", "flight"], ["Objects", "lightbulb"], ["Symbols", "favorite"], ["Flags", "flag"]]
            activeChip: 7
            status: "36 found"
            hints: [[["↵"], "Type it"], [["Shift", "↵"], "Copy"], [["Tab"], "Skin tones"], [["←", "→", "↑", "↓"], "Move"], [["⌫"], "Leave Emoji"]]
            Item {
                anchors.fill: parent
                Grid {
                    id: eg
                    columns: 9
                    spacing: 6
                    Repeater {
                        model: ["❤️", "🧡", "💛", "💚", "💙", "🩵", "💜", "🤎", "🖤", "🩶", "🤍", "🩷", "💖", "💗", "💓", "💞", "💕", "💘", "💝", "💟", "❣️", "💔", "❤️‍🔥", "❤️‍🩹", "😍", "🥰", "😻", "🫶", "💑", "💌", "♥️", "🏩", "🫀", "👩‍❤️‍👨", "🤟", "😘"]
                        Rectangle {
                            width: 58
                            height: 58
                            radius: 16
                            color: index === 4 ? shell.alpha(shell.c.primary, 0.16) : (index % 2 === 0 ? shell.alpha(shell.c.surface_container_high, 0.5) : "transparent")
                            border.width: index === 4 ? 2 : 0
                            border.color: shell.alpha(shell.c.primary, 0.7)
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                font.family: "Noto Color Emoji"
                                font.pixelSize: 32
                            }
                        }
                    }
                }
                Preview {
                    x: eg.width + 18
                    width: parent.width - x
                    height: parent.height - 6
                    Column {
                        anchors.fill: parent
                        spacing: 12
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "💙"
                            font.family: "Noto Color Emoji"
                            font.pixelSize: 96
                        }
                        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "blue heart"; font.pixelSize: 20; font.weight: Font.DemiBold }
                        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: "blue · heart · love · loyalty"; font.pixelSize: 12; color: shell.c.on_surface_variant }
                        Rectangle { width: parent.width; height: 1; color: shell.alpha(shell.c.outline_variant, 0.7) }
                        ActionLine { first: true; icon: "keyboard"; label: "Type it into the app"; keys: ["↵"] }
                        ActionLine { icon: "content_copy"; label: "Copy"; keys: ["Shift", "↵"] }
                        Item { width: 1; height: 4 }
                        SectionTitle { label: "Skin tone"; icon: "front_hand" }
                        Row {
                            spacing: 8
                            Repeater {
                                model: ["#ffcc22", "#f7dece", "#f3d2a2", "#d5ab88", "#af7e57", "#7c533e"]
                                Rectangle {
                                    width: 28; height: 28; radius: 14; color: modelData
                                    border.width: index === 0 ? 3 : 0
                                    border.color: shell.c.primary
                                }
                            }
                        }
                        T { width: parent.width; wrapMode: Text.WordWrap; text: "From the Emoji plugin (oniEmoji), trigger “:” or Super+.  Any DMS launcher plugin shows here the same way."; font.pixelSize: 12; color: shell.c.outline }
                    }
                }
            }
        }
    }

    Component {
        id: sceneWebApps
        Launcher {
            chips: shell.appChips
            activeChip: 1
            status: "9 web apps · 2 profiles"
            hints: [[["↵"], "Open"], [["Tab"], "Actions"], [["Ctrl", "P"], "Pin to dock"], [["Alt", "1–9"], "Filter by profile"]]
            Column {
                anchors.fill: parent
                anchors.leftMargin: 4
                spacing: 6
                Row {
                    spacing: 8
                    height: 34
                    T { text: "Profiles"; font.pixelSize: 13; color: shell.c.on_surface_variant; height: 30 }
                    Chip { label: "All"; active: true; implicitHeight: 30 }
                    Chip { label: "Work"; icon: "work"; count: "5"; implicitHeight: 30 }
                    Chip { label: "Personal"; icon: "person"; count: "4"; implicitHeight: 30 }
                    T { text: "   Helium · each opens in its own profile"; font.pixelSize: 13; color: shell.c.outline; height: 30 }
                }
                SectionTitle { label: "Work"; icon: "work"; extra: "· Helium" }
                Row {
                    spacing: 8
                    Tile { letter: "G"; tint: "#d9534f"; label: "Gmail"; sub: "Work"; subDot: "#4f8df5"; selected: true }
                    Tile { letter: "C"; tint: "#4f8df5"; label: "Google Calendar"; sub: "Work"; subDot: "#4f8df5" }
                    Tile { letter: "S"; tint: "#7b4bb7"; label: "Slack"; sub: "Work"; subDot: "#4f8df5" }
                    Tile { letter: "F"; tint: "#e0663a"; label: "Figma"; sub: "Work"; subDot: "#4f8df5" }
                    Tile { letter: "N"; tint: "#5b5f66"; label: "Notion"; sub: "Work"; subDot: "#4f8df5" }
                }
                SectionTitle { label: "Personal"; icon: "person"; extra: "· Helium" }
                Row {
                    spacing: 8
                    Tile { letter: "G"; tint: "#d9534f"; label: "Gmail"; sub: "Personal"; subDot: "#5fbf77" }
                    Tile { letter: "Y"; tint: "#e53935"; label: "YouTube Music"; sub: "Personal"; subDot: "#5fbf77" }
                    Tile { letter: "W"; tint: "#2fa866"; label: "WhatsApp"; sub: "Personal"; subDot: "#5fbf77" }
                    Tile { letter: "P"; tint: "#c2185b"; label: "Photos"; sub: "Personal"; subDot: "#5fbf77" }
                }
                Rectangle {
                    width: parent.width - 4
                    height: 46
                    radius: 14
                    color: shell.alpha(shell.c.surface_container_high, 0.6)
                    Sym { x: 14; name: "info"; size: 18; height: 46; color: shell.c.primary }
                    T { x: 42; height: 46; width: parent.width - 56; text: "Install a site as an app in your browser and it shows up here, labeled by profile. Names come from the Web apps plugin (oniWebApps)."; font.pixelSize: 13; color: shell.c.on_surface_variant }
                }
            }
        }
    }

    // DMS Settings → Plugins → Launcher (our plugin's settings page, drawn DMS-style).
    component Switch: Rectangle {
        property bool on: true
        width: 46
        height: 26
        radius: 13
        color: on ? shell.c.primary : shell.c.surface_container_highest
        border.width: on ? 0 : 2
        border.color: shell.c.outline
        Rectangle {
            width: parent.on ? 18 : 14
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: parent.on ? parent.width - width - 4 : 6
            color: parent.on ? shell.c.on_primary : shell.c.outline
        }
    }
    component PartRow: Rectangle {
        property string icon: ""
        property string name: ""
        property string desc: ""
        property string trig: ""
        property bool inAll: true
        property bool showInAll: true
        property bool on: true
        property bool privacy: false
        width: parent ? parent.width : 600
        height: 62
        radius: 14
        color: shell.alpha(shell.c.surface_container_high, on ? 0.55 : 0.25)
        Rectangle {
            id: prIc
            x: 14; width: 36; height: 36; radius: 11
            anchors.verticalCenter: parent.verticalCenter
            color: shell.c.surface_container_highest
            Sym { anchors.centerIn: parent; name: parent.parent.icon; size: 20; color: parent.parent.on ? shell.c.primary : shell.c.outline }
        }
        Column {
            anchors.left: prIc.right
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 330
            spacing: 2
            Row {
                spacing: 8
                T { text: parent.parent.parent.name; font.pixelSize: 15; font.weight: Font.Medium; color: parent.parent.parent.on ? shell.c.on_surface : shell.c.outline }
                Rectangle {
                    visible: parent.parent.parent.privacy
                    height: 18; width: pvt.implicitWidth + 12; radius: 5
                    color: "#4F8DF5"
                    anchors.verticalCenter: parent.verticalCenter
                    T { id: pvt; anchors.centerIn: parent; text: "PRIVACY"; font.pixelSize: 10; font.weight: Font.Bold; color: "#ffffff" }
                }
            }
            T { width: 330; text: parent.parent.desc; font.pixelSize: 12; color: shell.c.on_surface_variant }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 18
            Rectangle {
                width: 64; height: 30; radius: 8
                color: shell.c.surface_container_lowest
                border.width: 1; border.color: shell.c.outline_variant
                opacity: parent.parent.trig === "" ? 0 : 1
                T { anchors.centerIn: parent; text: parent.parent.parent.trig; font.family: "Fira Code"; font.pixelSize: 14; color: shell.c.primary }
            }
            Row {
                width: 112
                spacing: 6
                opacity: parent.parent.showInAll ? 1 : 0
                Rectangle {
                    width: 20; height: 20; radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: parent.parent.parent.inAll ? shell.c.primary : "transparent"
                    border.width: parent.parent.parent.inAll ? 0 : 2
                    border.color: shell.c.outline
                    Sym { anchors.centerIn: parent; visible: parent.parent.parent.parent.inAll; name: "check"; size: 16; color: shell.c.on_primary }
                }
                T { text: "In All"; font.pixelSize: 13; color: shell.c.on_surface_variant; height: 30 }
            }
            Switch { on: parent.parent.on; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    component Card: Rectangle {
        property string title: ""
        property string icon: ""
        property string note: ""
        default property alias content: cc.data
        width: parent ? parent.width : 600
        height: cc.implicitHeight + 70
        radius: 20
        color: shell.c.surface_container
        Row {
            x: 20; y: 16; spacing: 10
            Sym { name: parent.parent.icon; size: 20; color: shell.c.primary; height: 26 }
            T { text: parent.parent.title; font.pixelSize: 17; font.weight: Font.DemiBold; height: 26 }
            T { text: parent.parent.note; font.pixelSize: 12; color: shell.c.outline; height: 26 }
        }
        Column {
            id: cc
            x: 16; y: 54
            width: parent.width - 32
            spacing: 6
        }
    }
    component SettingLine: Item {
        property string label: ""
        property string desc: ""
        property string value: ""
        property bool isSwitch: false
        property bool on: true
        width: parent ? parent.width : 400
        height: 52
        Column {
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            T { text: parent.parent.label; font.pixelSize: 14 }
            T { visible: parent.parent.desc !== ""; text: parent.parent.desc; font.pixelSize: 12; color: shell.c.on_surface_variant }
        }
        Switch { visible: parent.isSwitch; on: parent.on; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter }
        Rectangle {
            visible: !parent.isSwitch
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            height: 34; width: Math.max(130, vt.implicitWidth + 44); radius: 10
            color: shell.c.surface_container_high
            border.width: 1; border.color: shell.c.outline_variant
            T { id: vt; x: 12; height: 34; text: parent.parent.value; font.pixelSize: 13 }
            Sym { anchors.right: parent.right; anchors.rightMargin: 8; name: "expand_more"; size: 18; height: 34 }
        }
    }

    Component {
        id: sceneSettings
        Rectangle {
            width: 1600
            height: 1180
            color: shell.c.surface
            // DMS Settings side bar (simplified)
            Rectangle {
                id: side
                width: 250
                height: parent.height
                color: shell.c.surface_container_low
                Column {
                    x: 16; y: 24; width: 218; spacing: 4
                    T { text: "Settings"; font.pixelSize: 22; font.weight: Font.DemiBold; height: 44; leftPadding: 10 }
                    Repeater {
                        model: [["palette", "Personalization"], ["schedule", "Time & weather"], ["dock_to_bottom", "Dock"], ["keyboard", "Keybinds"], ["rocket_launch", "Launcher"], ["extension", "Plugins"], ["settings_applications", "System"], ["info", "About"]]
                        Rectangle {
                            width: 218; height: 42; radius: 21
                            color: index === 5 ? shell.c.secondary_container : "transparent"
                            Sym { x: 14; name: modelData[0]; size: 20; height: 42; fill: index === 5; color: index === 5 ? shell.c.on_secondary_container : shell.c.on_surface_variant }
                            T { x: 46; height: 42; text: modelData[1]; font.pixelSize: 14; color: index === 5 ? shell.c.on_secondary_container : shell.c.on_surface_variant }
                        }
                    }
                }
            }
            Flow {
                x: side.width + 28
                y: 24
                width: parent.width - x - 28
                spacing: 18
                // header
                Rectangle {
                    width: parent.width
                    height: 96
                    radius: 22
                    color: shell.c.surface_container
                    Rectangle {
                        x: 20; width: 56; height: 56; radius: 18
                        anchors.verticalCenter: parent.verticalCenter
                        color: shell.c.primary_container
                        Image {
                            anchors.centerIn: parent; width: 32; height: 32; sourceSize: Qt.size(64, 64)
                            source: shell.ic("mark-onpc.svg")
                        }
                    }
                    Column {
                        x: 92; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        T { text: "Launcher"; font.pixelSize: 20; font.weight: Font.DemiBold }
                        T { text: "Oni Blue's launcher: apps, web apps, files, settings, calculator and more. Each part can be turned off."; font.pixelSize: 13; color: shell.c.on_surface_variant }
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 22; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                        T { text: "Open with Super, Super+Space and the dock"; font.pixelSize: 13; color: shell.c.on_surface_variant; height: 26 }
                        Switch { on: true }
                    }
                }
                Card {
                    width: 860
                    title: "Parts"
                    icon: "widgets"
                    note: "Trigger: type it first to show only that part.  In All: shows up while you type anything."
                    PartRow { icon: "apps"; name: "Apps"; desc: "Installed apps, most used first, pinned and hidden apps"; trig: ""; inAll: true; showInAll: false }
                    PartRow { icon: "language"; name: "Web apps"; desc: "Sites installed from a browser, labeled by profile"; trig: ""; inAll: true }
                    PartRow { icon: "terminal"; name: "Run a command"; desc: "Super+R opens this. Ctrl+Enter runs it in Ghostty"; trig: ">"; inAll: false }
                    PartRow { icon: "calculate"; name: "Calculator"; desc: "Math as you type. Enter copies the result"; trig: "="; inAll: true }
                    PartRow { icon: "straighten"; name: "Unit conversion"; desc: "Length, weight, temperature, data and more. Offline"; trig: ""; inAll: true; showInAll: true }
                    PartRow { icon: "folder"; name: "Files and folders"; desc: "Your home folder, through DMS's file index (dsearch)"; trig: "/"; inAll: false }
                    PartRow { icon: "settings"; name: "Settings search"; desc: "Jump to any DMS setting"; trig: "?"; inAll: true }
                    PartRow { icon: "content_paste"; name: "Clipboard history"; desc: "DMS's clipboard. Enter pastes, Shift+Enter copies"; trig: "cb"; inAll: false }
                    PartRow { icon: "mood"; name: "Emoji"; desc: "The Emoji plugin. Super+. opens it"; trig: ":"; inAll: false }
                    PartRow { icon: "power_settings_new"; name: "Power"; desc: "Lock, log out, restart, shut down. Asks once"; trig: "pw"; inAll: true }
                    PartRow { icon: "qr_code_2"; name: "QR code"; desc: "Turns what you type into a QR code"; trig: "qrg"; inAll: false }
                    PartRow { icon: "vpn_key"; name: "VPN"; desc: "Connect or disconnect saved VPNs"; trig: ""; inAll: true }
                    PartRow { icon: "extension"; name: "DMS launcher plugins"; desc: "Every launcher plugin, with its own trigger"; trig: ""; inAll: true; showInAll: false }
                    PartRow { icon: "travel_explore"; name: "Web search"; desc: "Sends what you typed to the engine, only on Enter"; trig: "!"; inAll: false; on: false; privacy: true }
                }
                Column {
                    width: parent.width - 860 - 18
                    spacing: 18
                    Card {
                        title: "Look"
                        icon: "palette"
                        note: "Colors and glass follow DMS"
                        SettingLine { label: "Size"; value: "Comfortable" }
                        SettingLine { label: "Apps view"; desc: "Grid or list"; value: "Grid" }
                        SettingLine { label: "Columns"; value: "8" }
                        SettingLine { label: "Preview pane"; desc: "Details and actions on the right"; isSwitch: true; on: true }
                        SettingLine { label: "Key hints"; desc: "The bar at the bottom"; isSwitch: true; on: true }
                        SettingLine { label: "Category chips"; isSwitch: true; on: true }
                        SettingLine { label: "Animations"; value: "Gentle" }
                    }
                    Card {
                        title: "Behavior"
                        icon: "tune"
                        SettingLine { label: "Enter on a running app"; value: "Focus its window" }
                        SettingLine { label: "Remember what I open"; desc: "Most used first. Kept on this computer"; isSwitch: true; on: true }
                        SettingLine { label: "Web search engine"; desc: "Used only when Web search is on"; value: "DuckDuckGo" }
                        SettingLine { label: "Keys"; desc: "Change them in DMS Keybinds"; value: "Keybinds…" }
                    }
                }
            }
        }
    }

    // ── Stage: wallpaper, blurred, with the launcher on top ──
    FloatingWindow {
        id: win
        implicitWidth: 1600
        implicitHeight: shell.scene === "settings" ? 1180 : 1000
        color: "black"

        Item {
            id: stage
            width: win.implicitWidth
            height: win.implicitHeight

            Image {
                id: wall
                visible: shell.scene !== "settings"
                anchors.fill: parent
                // blurred by render.sh (magick): the software renderer has no blur effect
                source: "file:///tmp/wall-blur.png"
                fillMode: Image.PreserveAspectCrop
            }
            Rectangle {
                visible: wall.visible
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.22)
            }
            Loader {
                id: sceneLoader
                x: shell.scene === "settings" ? 0 : (parent.width - 1000) / 2
                y: shell.scene === "settings" ? 0 : 150
                sourceComponent: ({
                        "grid": sceneGrid,
                        "search": sceneSearch,
                        "calc": sceneCalc,
                        "emoji": sceneEmoji,
                        "webapps": sceneWebApps,
                        "settings": sceneSettings
                    })[shell.scene.replace("-current", "")]
            }
        }

        Timer {
            interval: 2500
            running: true
            onTriggered: stage.grabToImage(r => {
                    r.saveToFile(shell.outFile);
                    console.log("saved", shell.outFile);
                    Qt.callLater(Qt.quit);
                })
        }
    }
}
