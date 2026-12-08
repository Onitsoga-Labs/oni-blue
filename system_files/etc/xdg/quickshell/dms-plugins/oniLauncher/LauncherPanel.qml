import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as DmsWidgets
import qs.Modals.DLauncherV2 as DmsLauncher
import "Model.js" as M

// The launcher itself: search pill, chips, results, preview pane, key hints.
// Colors are DMS's Theme tokens only, so light mode and every wallpaper scheme work.
Item {
    id: root

    required property var api            // LauncherModel
    required property var cfg            // settings
    signal closeRequested

    // Arabic, Persian and Hebrew read right to left: the layout mirrors, like DMS's
    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniLauncher", s);
    }

    // Glass like the windows: DMS's Window opacity (Settings → Hyprland), read only.
    // DMS's Background blur shows through it (LauncherWindow's WindowBlur).
    readonly property real glass: Math.max(0.3, Math.min(1, (SettingsData.hyprlandWindowOpacity ?? 100) / 100))

    readonly property bool showPreview: cfg.preview && !api.home && width >= 720
    readonly property real tileW: cfg.size === "compact" ? 100 : cfg.size === "large" ? 124 : 112
    readonly property real tileH: cfg.size === "compact" ? 104 : cfg.size === "large" ? 128 : 116
    property alias searchField: field
    property bool menuOpen: false
    property bool moreOpen: false        // the More chip's list
    property bool editing: false
    property var editApp: null

    function focusField() {
        field.forceActiveFocus();
    }

    function reset(initialText) {
        menuOpen = false;
        moreOpen = false;
        closeEdit();
        field.text = initialText || "";
        field.cursorPosition = field.text.length;
        list.positionViewAtBeginning();
    }

    function openEdit(app) {
        editApp = app;
        editing = true;
    }

    function closeEdit() {
        editing = false;
        editApp = null;
        Qt.callLater(() => field.forceActiveFocus());
    }

    Connections {
        target: root.api
        function onEditRequested(app) {
            root.openEdit(app);
        }
        function onSelChanged() {
            root.menuOpen = false;
            const s = root.api.sel;
            if (!s)
                return;
            const r = M.rowOf(root.api.rows, s.s, s.i);
            if (r < 0)
                return;
            // Show the section title too when the first row is selected
            const top = r > 0 && root.api.rows[r - 1].type === "header" ? r - 1 : r;
            list.positionViewAtIndex(top, ListView.Contain);
            list.positionViewAtIndex(r, ListView.Contain);
        }
    }

    // ── The panel ──
    Rectangle {
        id: bg
        anchors.fill: parent
        radius: 30
        color: Theme.withAlpha(Theme.surfaceContainer, root.glass)
        border.width: 1
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.8)
    }

    // ── Search pill ──
    Rectangle {
        id: pill
        x: 20
        y: 20
        width: parent.width - 40
        height: 64
        radius: 22
        color: Theme.surfaceContainerHigh
        border.width: 2
        border.color: Theme.withAlpha(Theme.primary, field.activeFocus ? 0.55 : 0.3)

        DmsWidgets.LauncherLogo {
            id: mark
            visible: !root.api.mode
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            mode: "custom"
            size: 30
            customPath: "/usr/share/oni-blue/logo/oni-blue-mark-white.svg"
            colorOverride: "primary"
            brightness: 0
            contrast: 1
            fallbackToApps: true
        }

        Rectangle {
            id: modeChip
            visible: !!root.api.mode
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            height: 40
            width: modeRow.implicitWidth + 24
            radius: 14
            color: Theme.primaryContainer

            Row {
                id: modeRow
                anchors.centerIn: parent
                spacing: 6

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.api.mode ? root.api.mode.icon : ""
                    size: 20
                    filled: true
                    color: Theme.onPrimaryContainer
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.api.mode ? root.api.mode.name : ""
                    font.pixelSize: 15
                    font.weight: Theme.fontWeightBold
                    color: Theme.onPrimaryContainer
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.api.leaveMode();
                    field.forceActiveFocus();
                }
            }
        }

        TextInput {
            id: field
            anchors.left: root.api.mode ? modeChip.right : mark.right
            anchors.leftMargin: 16
            anchors.right: statusRow.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            font.family: Theme.fontFamily
            font.pixelSize: 21
            color: Theme.surfaceText
            selectionColor: Theme.withAlpha(Theme.primary, 0.35)
            selectedTextColor: Theme.surfaceText
            clip: true
            focus: true

            onTextChanged: {
                const shown = root.api.setText(text);
                if (shown !== text) {
                    text = shown;
                    cursorPosition = text.length;
                }
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text === ""
                text: {
                    const m = root.api.mode;
                    if (!m)
                        return root.t("Search apps, files, settings and more");
                    if (m.kind === "run")
                        return root.t("Type a command");
                    if (m.kind === "calc")
                        return root.t("Type a sum or a conversion");
                    if (m.kind === "web")
                        return root.t("Search the web");
                    return root.t("Search %1").arg(m.name);
                }
                font.pixelSize: 21
                color: Theme.outline
            }

            Keys.onPressed: event => root.handleKey(event)
        }

        Row {
            id: statusRow
            anchors.right: gear.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.api.status
                font.pixelSize: 13
                color: Theme.outline
            }

            Kbd {
                anchors.verticalCenter: parent.verticalCenter
                k: "Esc"
            }
        }

        // The launcher's settings: DMS Settings → Plugins → Oni Launcher (ONI-174)
        Rectangle {
            id: gear
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 40
            radius: 20
            color: Theme.withAlpha(Theme.primary, gearArea.containsMouse ? 0.18 : 0.08)
            border.width: 1
            border.color: Theme.withAlpha(Theme.primary, gearArea.containsMouse ? 0.45 : 0.22)
            Accessible.role: Accessible.Button
            Accessible.name: root.t("Launcher settings")

            Behavior on color {
                ColorAnimation {
                    duration: Theme.shortDuration
                }
            }

            Glyph {
                anchors.centerIn: parent
                name: "gear-six"
                fallback: "settings"
                size: 21
                color: Theme.primary
            }

            MouseArea {
                id: gearArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.api.openSettings()
            }
        }
    }

    // ── Chips: one row of the chips that fit whole, then More ▾ with the rest. The
    // wheel, Ctrl+Tab and Ctrl+1–9 step through all of them, in this order (ONI-174).
    Item {
        id: chipBar
        visible: root.api.chips.length > 0
        x: 24
        y: pill.y + pill.height + 12
        width: parent.width - 48
        height: 38

        readonly property int gap: 8
        property int fitCount: 0
        readonly property int activeIndex: root.api.chips.findIndex(c => c.active)
        readonly property var activeChip: activeIndex >= 0 ? root.api.chips[activeIndex] : null
        readonly property bool activeInMore: activeIndex >= fitCount
        readonly property var moreChips: root.api.chips.slice(fitCount)

        function refit() {
            const w = [];
            for (let i = 0; i < chipRepeater.count; i++) {
                const c = chipRepeater.itemAt(i);
                w.push(c ? c.implicitWidth : 0);
            }
            fitCount = M.fitChips(w, width, gap, moreMeasure.implicitWidth, moreActiveMeasure.implicitWidth, activeIndex);
        }

        onWidthChanged: Qt.callLater(refit)

        // Only measured: the More chip, plain and showing the active chip
        Chip {
            id: moreMeasure
            visible: false
            label: root.t("More")
            icon: "dots-three"
            fallback: "more_horiz"
            caret: true
        }

        Chip {
            id: moreActiveMeasure
            visible: false
            label: chipBar.activeChip ? chipBar.activeChip.label : ""
            icon: chipBar.activeChip ? (chipBar.activeChip.icon || "") : ""
            fallback: chipBar.activeChip ? (chipBar.activeChip.fallback || "") : ""
            count: chipBar.activeChip && chipBar.activeChip.count !== undefined ? String(chipBar.activeChip.count) : ""
            active: true
            caret: true
            onImplicitWidthChanged: Qt.callLater(chipBar.refit)
        }

        // Wheel steps the chips. A MouseArea under them: a WheelHandler here never got the wheel (VM, 2026-12-01).
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            property real acc: 0
            onWheel: wheel => {
                acc += wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
                while (Math.abs(acc) >= 120) {
                    root.api.nextChip(acc > 0 ? -1 : 1);
                    acc -= acc > 0 ? 120 : -120;
                }
                wheel.accepted = true;
            }
        }

        Row {
            spacing: chipBar.gap

            Repeater {
                id: chipRepeater
                model: root.api.chips
                onItemAdded: Qt.callLater(chipBar.refit)
                onItemRemoved: Qt.callLater(chipBar.refit)

                Chip {
                    required property var modelData
                    required property int index
                    visible: index < chipBar.fitCount
                    label: modelData.label
                    icon: modelData.icon || ""
                    fallback: modelData.fallback || ""
                    active: modelData.active === true
                    count: modelData.count !== undefined ? String(modelData.count) : ""
                    onClicked: {
                        root.moreOpen = false;
                        root.api.setChip(modelData.id);
                        field.forceActiveFocus();
                    }
                }
            }

            Chip {
                id: moreChip
                readonly property var shows: chipBar.activeInMore ? chipBar.activeChip : null
                visible: chipBar.fitCount < root.api.chips.length
                caret: true
                active: !!shows
                label: shows ? shows.label : root.t("More")
                icon: shows ? (shows.icon || "") : "dots-three"
                fallback: shows ? (shows.fallback || "") : "more_horiz"
                count: shows && shows.count !== undefined ? String(shows.count) : ""
                onClicked: {
                    const p = moreChip.mapToItem(root, 0, moreChip.height + 6);
                    root.moreX = Math.max(12, Math.min(I18n.isRtl ? p.x + moreChip.width - moreMenu.width : p.x, root.width - moreMenu.width - 12));
                    root.moreY = p.y;
                    root.moreOpen = !root.moreOpen;
                    field.forceActiveFocus();
                }
            }
        }
    }

    // ── Results ──
    Item {
        id: body
        x: 20
        y: (chipBar.visible ? chipBar.y + chipBar.height : pill.y + pill.height) + 14
        width: parent.width - 40
        height: (foot.visible ? foot.y : parent.height - 12) - y - 8

        ListView {
            id: list
            x: I18n.isRtl && root.showPreview ? parent.width - width : 0
            width: root.showPreview ? Math.round(parent.width * 0.58) : parent.width
            height: parent.height
            clip: true
            model: root.api.rows
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 600
            reuseItems: false

            readonly property int cols: Math.max(1, Math.floor((width - 4) / (root.tileW + 8)))
            // Tiles stretch a little so a row fills the width
            readonly property real cellW: Math.floor((width - 4 - (cols - 1) * 8) / cols)
            onColsChanged: root.api.columns = cols
            Component.onCompleted: root.api.columns = cols

            delegate: Loader {
                id: rowLoader
                required property var modelData
                required property int index
                readonly property var sec: root.api.sections[modelData.s]
                width: list.width
                sourceComponent: modelData.type === "header" ? headerRow : modelData.type === "grid" ? gridRow : modelData.type === "hero" ? heroRow : listRow
            }

            StyledText {
                anchors.centerIn: parent
                visible: root.api.rows.length === 0 && !root.api.bridge.searching
                text: root.api.query === "" ? root.t("Nothing here yet") : root.t("No results for “%1”").arg(root.api.query)
                font.pixelSize: 15
                color: Theme.outline
            }
        }

        PreviewPane {
            visible: root.showPreview && !!root.api.current
            api: root.api
            x: I18n.isRtl ? 0 : list.width + 16
            width: parent.width - list.width - 16
            height: parent.height - 6
        }
    }

    Component {
        id: headerRow
        Item {
            height: 36
            SectionTitle {
                y: 4
                x: 4
                label: parent.parent.sec ? (parent.parent.sec.title || "") : ""
                icon: parent.parent.sec ? (parent.parent.sec.icon || "") : ""
                extra: parent.parent.sec ? (parent.parent.sec.extra || "") : ""
            }
        }
    }

    Component {
        id: gridRow
        Item {
            id: gr
            readonly property var row: parent.modelData
            height: root.tileH + 6

            Row {
                spacing: 8

                Repeater {
                    model: gr.row.count

                    Tile {
                        required property int index
                        readonly property int i: gr.row.start + index
                        width: list.cellW
                        height: root.tileH
                        iconSize: root.cfg.size === "compact" ? 44 : root.cfg.size === "large" ? 60 : 52
                        entry: root.api.sections[gr.row.s] ? root.api.sections[gr.row.s].items[i] : null
                        selected: !!root.api.sel && root.api.sel.s === gr.row.s && root.api.sel.i === i
                        onHovered: root.api.select(gr.row.s, i)
                        onActivated: {
                            root.api.select(gr.row.s, i);
                            root.api.activate(root.api.current, false, false);
                        }
                        onMenuRequested: (mx, my) => {
                            root.api.select(gr.row.s, i);
                            root.showMenu(mapToItem(root, mx, my));
                        }
                    }
                }
            }
        }
    }

    Component {
        id: listRow
        Item {
            id: lr
            readonly property var row: parent.modelData
            height: 58

            ResultRow {
                width: parent.width
                entry: root.api.sections[lr.row.s] ? root.api.sections[lr.row.s].items[lr.row.start] : null
                selected: !!root.api.sel && root.api.sel.s === lr.row.s && root.api.sel.i === lr.row.start
                trailing: "↵"
                warn: selected && root.api.confirmKey !== "" && entry && root.api.confirmKey === entry.key
                onHovered: root.api.select(lr.row.s, lr.row.start)
                onActivated: {
                    root.api.select(lr.row.s, lr.row.start);
                    root.api.activate(root.api.current, false, false);
                }
                onMenuRequested: (mx, my) => {
                    root.api.select(lr.row.s, lr.row.start);
                    root.showMenu(mapToItem(root, mx, my));
                }
            }
        }
    }

    Component {
        id: heroRow
        Item {
            id: hr
            readonly property var row: parent.modelData
            height: 180

            HeroCard {
                width: parent.width
                entry: root.api.sections[hr.row.s] ? root.api.sections[hr.row.s].items[hr.row.start] : null
                selected: !!root.api.sel && root.api.sel.s === hr.row.s && root.api.sel.i === hr.row.start
                onHovered: root.api.select(hr.row.s, hr.row.start)
                onActivated: {
                    root.api.select(hr.row.s, hr.row.start);
                    root.api.activate(root.api.current, false, false);
                }
            }
        }
    }

    // ── Key hints ──
    Rectangle {
        id: foot
        visible: root.cfg.hints
        x: 1
        width: parent.width - 2
        height: 48
        y: parent.height - height - 1
        color: Theme.withAlpha(Theme.surfaceContainerLow, 0.75)
        bottomLeftRadius: 29
        bottomRightRadius: 29

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.withAlpha(Theme.outlineVariant, 0.7)
        }

        Row {
            id: hintRow
            anchors.left: parent.left
            anchors.leftMargin: 24
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.verticalCenter: parent.verticalCenter
            spacing: 22

            Repeater {
                model: root.api.hints
                KeyHint {
                    required property var modelData
                    keys: modelData[0]
                    label: modelData[1]
                    // A hint that doesn't fit whole isn't shown at all (opacity, so the
                    // row's layout doesn't change and loop). Right to left, the row
                    // runs out past its left edge (x below 0).
                    opacity: x >= 0 && x + width <= hintRow.width ? 1 : 0
                }
            }
        }
    }

    // ── Right-click / Menu key: the same actions as the preview pane ──
    property real menuX: 0
    property real menuY: 0
    property int menuIndex: 0

    function showMenu(pt) {
        if (api.currentActions.length === 0)
            return;
        menuIndex = 0;
        menuX = Math.min(pt.x, width - menu.width - 12);
        menuY = Math.min(pt.y, height - menu.height - 12);
        menuOpen = true;
    }

    function showMenuAtSelection() {
        const s = api.sel;
        if (!s)
            return;
        const r = M.rowOf(api.rows, s.s, s.i);
        const item = list.itemAtIndex(r);
        const pt = item ? item.mapToItem(root, 60, 40) : Qt.point(body.x + 60, body.y + 40);
        showMenu(pt);
    }

    // A click outside a menu closes it; hovering stays with the menu
    MouseArea {
        anchors.fill: parent
        visible: root.menuOpen || root.moreOpen
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onClicked: {
            root.menuOpen = false;
            root.moreOpen = false;
        }
    }

    Rectangle {
        id: menu
        visible: root.menuOpen
        x: root.menuX
        y: root.menuY
        width: 280
        height: menuCol.implicitHeight + 12
        radius: 16
        color: Theme.surfaceContainerHighest
        border.width: 1
        border.color: Theme.outlineVariant

        Column {
            id: menuCol
            x: 6
            y: 6
            width: parent.width - 12

            Repeater {
                model: root.menuOpen ? root.api.currentActions : []

                Rectangle {
                    id: mi
                    required property var modelData
                    required property int index
                    width: menuCol.width
                    height: 36
                    radius: 10
                    color: index === root.menuIndex ? Theme.withAlpha(Theme.primary, 0.14) : "transparent"

                    DIcon {
                        id: miIcon
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        name: mi.modelData.icon
                        size: 18
                        color: mi.modelData.danger ? Theme.error : Theme.surfaceVariantText
                    }

                    StyledText {
                        anchors.left: miIcon.right
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: mi.modelData.label
                        elide: Text.ElideRight
                        font.pixelSize: 14
                        color: mi.modelData.danger ? Theme.error : Theme.surfaceText
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.menuIndex = mi.index
                        onClicked: {
                            root.menuOpen = false;
                            root.api.run(root.api.current, mi.modelData.id);
                        }
                    }
                }
            }
        }
    }

    // ── The More chip's list: the chips that didn't fit ──
    property real moreX: 0
    property real moreY: 0

    Rectangle {
        id: moreMenu
        visible: root.moreOpen && chipBar.moreChips.length > 0
        x: root.moreX
        y: root.moreY
        width: 260
        height: Math.min(moreCol.implicitHeight + 12, root.height - y - 12)
        radius: 18
        color: Theme.surfaceContainerHighest
        border.width: 1
        border.color: Theme.outlineVariant
        clip: true

        Column {
            id: moreCol
            x: 6
            y: 6
            width: parent.width - 12

            Repeater {
                model: root.moreOpen ? chipBar.moreChips : []

                Rectangle {
                    id: mc
                    required property var modelData
                    readonly property color ink: modelData.active ? Theme.onPrimaryContainer : Theme.primary
                    width: moreCol.width
                    height: 42
                    radius: 12
                    color: modelData.active ? Theme.primaryContainer : (mcArea.containsMouse ? Theme.withAlpha(Theme.primary, 0.1) : "transparent")

                    Rectangle {
                        id: mcCircle
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        radius: 14
                        color: Theme.withAlpha(mc.ink, 0.1)
                        border.width: 1
                        border.color: Theme.withAlpha(mc.ink, 0.22)

                        Glyph {
                            anchors.centerIn: parent
                            name: mc.modelData.icon || ""
                            fallback: mc.modelData.fallback || ""
                            size: 17
                            color: mc.ink
                        }
                    }

                    StyledText {
                        anchors.left: mcCircle.right
                        anchors.leftMargin: 10
                        anchors.right: mcCount.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: mc.modelData.label
                        elide: Text.ElideRight
                        font.pixelSize: 14
                        font.weight: mc.modelData.active ? Theme.fontWeightBold : Font.Normal
                        color: mc.modelData.active ? Theme.onPrimaryContainer : Theme.surfaceText
                    }

                    StyledText {
                        id: mcCount
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: mc.modelData.count !== undefined ? String(mc.modelData.count) : ""
                        font.pixelSize: 12
                        color: mc.modelData.active ? Theme.onPrimaryContainer : Theme.outline
                    }

                    MouseArea {
                        id: mcArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.moreOpen = false;
                            root.api.setChip(mc.modelData.id);
                            field.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }

    // ── Edit an app: DMS's own editor, so the same fields and data ──
    Rectangle {
        anchors.fill: parent
        visible: root.editing
        radius: 30
        color: Theme.withAlpha(Theme.surfaceContainer, 0.96)

        MouseArea {
            anchors.fill: parent
        }

        Loader {
            id: editLoader
            anchors.fill: parent
            anchors.margins: 28
            active: root.editing && !!root.editApp
            focus: root.editing

            sourceComponent: DmsLauncher.AppEditView {
                focus: true
                editingApp: root.editApp
                editAppId: root.editApp ? (root.editApp.id || root.editApp.execString || "") : ""
                onCloseRequested: root.closeEdit()
            }

            onLoaded: item.loadOverride()
        }
    }

    // ── Keys (DMS's launcher keys kept, so muscle memory carries over) ──
    function handleKey(event) {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const alt = (event.modifiers & Qt.AltModifier) !== 0;
        const grid = api.isGrid();

        if (moreOpen) {
            moreOpen = false;
            if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                return;
            }
        }

        if (menuOpen) {
            const n = api.currentActions.length;
            if (event.key === Qt.Key_Escape) {
                menuOpen = false;
            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                menuIndex = (menuIndex + 1) % Math.max(1, n);
            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                menuIndex = (menuIndex - 1 + n) % Math.max(1, n);
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                menuOpen = false;
                const a = api.currentActions[menuIndex];
                if (a)
                    api.run(api.current, a.id);
            }
            event.accepted = true;
            return;
        }

        // Ctrl+1–9: jump to a chip
        if ((ctrl || alt) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            api.chipByNumber(event.key - Qt.Key_1);
            event.accepted = true;
            return;
        }

        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Escape:
            if (api.actionIndex > 0)
                api.actionIndex = 0;
            else if (api.confirmKey !== "")
                api.confirmKey = "";
            else if (api.mode) {
                api.leaveMode();
                field.text = "";
            } else
                root.closeRequested();
            return;
        case Qt.Key_Backspace:
            if (field.text.length === 0 && api.leaveMode())
                return;
            event.accepted = false;
            return;
        case Qt.Key_Down:
            api.move("down");
            return;
        case Qt.Key_Up:
            api.move("up");
            return;
        case Qt.Key_PageDown:
            api.move("pageDown", Math.max(1, Math.floor(list.height / 60)));
            return;
        case Qt.Key_PageUp:
            api.move("pageUp", Math.max(1, Math.floor(list.height / 60)));
            return;
        case Qt.Key_Right:
        case Qt.Key_Left: {
            // Right to left (Arabic, Persian, Hebrew): the grid mirrors, so ← goes to the next tile, like DMS
            const next = (event.key === Qt.Key_Right) !== I18n.isRtl;
            if (grid && (next ? field.cursorPosition === field.text.length : field.cursorPosition === 0 || field.text === "")) {
                api.move(next ? "right" : "left");
                return;
            }
            event.accepted = false;
            return;
        }
        case Qt.Key_J:
        case Qt.Key_K:
        case Qt.Key_H:
        case Qt.Key_L:
            if (!ctrl) {
                event.accepted = false;
                return;
            }
            api.move(event.key === Qt.Key_J ? "down" : event.key === Qt.Key_K ? "up" : (event.key === Qt.Key_L) !== I18n.isRtl ? "right" : "left");
            return;
        case Qt.Key_N:
            if (ctrl) {
                api.move("nextSection");
                return;
            }
            event.accepted = false;
            return;
        case Qt.Key_P:
            if (ctrl) {
                api.move("prevSection");
                return;
            }
            event.accepted = false;
            return;
        case Qt.Key_D:
            if (ctrl && api.shortcut("pin"))
                return;
            event.accepted = false;
            return;
        case Qt.Key_E:
            if (ctrl && api.shortcut("edit"))
                return;
            event.accepted = false;
            return;
        case Qt.Key_Delete:
            if (ctrl && api.shortcut("hide"))
                return;
            event.accepted = false;
            return;
        case Qt.Key_Tab:
            if (ctrl)
                api.nextChip(1);
            else
                api.cycleAction(1);
            return;
        case Qt.Key_Backtab:
            if (ctrl)
                api.nextChip(-1);
            else
                api.cycleAction(-1);
            return;
        case Qt.Key_Home:
            if (ctrl) {
                api.move("first");
                return;
            }
            event.accepted = false;
            return;
        case Qt.Key_End:
            if (ctrl) {
                api.move("last");
                return;
            }
            event.accepted = false;
            return;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            api.activate(api.current, ctrl, shift);
            return;
        case Qt.Key_Menu:
        case Qt.Key_F10:
            showMenuAtSelection();
            return;
        default:
            event.accepted = false;
        }
    }
}
