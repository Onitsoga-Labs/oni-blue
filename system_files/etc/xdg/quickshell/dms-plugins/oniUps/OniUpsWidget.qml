import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets

// Oni UPS, bar half. Shows what OniUpsDaemon.qml shares in the "state" global
// variable. Hidden until a battery backup answers (NUT, or UPower for one on USB); quiet on wall power, clear
// on battery.
PluginComponent {
    id: root

    function t(s) {
        return I18n.trFor("oniUps", s);
    }

    layerNamespacePlugin: "oni-ups"
    popoutWidth: 380

    readonly property var s: PluginService.globalVars["oniUps"]?.state ?? null
    readonly property bool present: !!s && s.status !== "none"
    readonly property bool ok: !!s && s.status === "ok"
    readonly property bool onBattery: ok && s.onBattery
    readonly property bool low: ok && s.low
    readonly property int charge: ok ? s.charge : -1
    readonly property int runtime: ok ? s.runtime : -1
    readonly property bool showChargeOnMains: pluginData.showChargeOnMains ?? false

    // Hide the whole pill (no empty gap) until a UPS answers.
    onPresentChanged: syncVisible()
    Component.onCompleted: syncVisible()
    function syncVisible() {
        if (present)
            clearVisibilityOverride();
        else
            setVisibilityOverride(false);
    }

    // Quiet on wall power (the bar's own icon color), warm on battery, red when low.
    readonly property color accent: !ok ? Theme.widgetInactiveIconColor : low ? Theme.error : onBattery ? Theme.warning : s.charging ? Theme.primary : Theme.widgetIconColor

    readonly property string icon: {
        if (!ok)
            return "power_off";
        if (low)
            return "battery_alert";
        if (onBattery) {
            if (charge < 0)
                return "battery_full";
            return "battery_" + Math.min(6, Math.floor(charge / 15)) + "_bar";
        }
        if (s.charging)
            return "battery_charging_full";
        return "power";
    }

    readonly property string barText: {
        if (!ok)
            return "";
        if (onBattery) {
            const parts = [];
            if (charge >= 0)
                parts.push(charge + "%");
            if (runtime > 0)
                parts.push(shortTime(runtime));
            return parts.join(" · ");
        }
        if ((showChargeOnMains || s.charging) && charge >= 0 && charge < 100)
            return charge + "%";
        return "";
    }

    // Whole minutes first: 119.5 minutes is "2h 0m", not "1h 60m"
    function shortTime(sec) {
        if (sec < 60)
            return t("%1m").arg("<1");
        const mins = Math.round(sec / 60);
        const h = Math.floor(mins / 60);
        return h > 0 ? t("%1h %2m").arg(h).arg(mins % 60) : t("%1m").arg(mins);
    }

    function longTime(sec) {
        if (sec < 0)
            return "";
        // DMS's own words for hours and minutes
        return sec < 60 ? t("less than a minute") : I18n.duration(Math.round(sec / 60) * 60);
    }

    function clock(ms) {
        return Qt.formatTime(new Date(ms), SettingsData.use24HourClock ? "HH:mm" : "h:mm AP");
    }

    function when(ms) {
        const d = new Date(ms);
        const today = new Date();
        const yesterday = new Date(today.getFullYear(), today.getMonth(), today.getDate() - 1);
        if (d.toDateString() === today.toDateString())
            return t("Today %1").arg(clock(ms));
        if (d.toDateString() === yesterday.toDateString())
            return t("Yesterday %1").arg(clock(ms));
        return I18n.locale().toString(d, "ddd d MMM") + " " + clock(ms);
    }

    // A fresh reading each time the popout opens.
    onInteractionActiveChanged: if (interactionActive) refresh()

    function refresh() {
        PluginService.setGlobalVar("oniUps", "refresh", Date.now());
    }

    // ── Bar ──
    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS

            DIcon {
                name: root.icon
                size: root.iconSize
                color: root.accent
                filled: root.onBattery
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                text: root.barText
                visible: text !== ""
                font.pixelSize: root.textSize
                font.weight: root.onBattery ? Theme.fontWeightMedium : Font.Normal
                color: root.low ? Theme.error : Theme.widgetTextColor
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: 1

            DIcon {
                name: root.icon
                size: root.iconSize
                color: root.accent
                filled: root.onBattery
                anchors.horizontalCenter: parent.horizontalCenter
            }

            StyledText {
                text: root.charge >= 0 && (root.onBattery || root.barText !== "") ? String(root.charge) : ""
                visible: text !== ""
                font.pixelSize: root.textSize
                color: root.low ? Theme.error : Theme.widgetTextColor
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    // ── Popout ──
    popoutContent: Component {
        PopoutComponent {
            id: pop
            LayoutMirroring.enabled: I18n.isRtl
            LayoutMirroring.childrenInherit: true

            headerText: root.t("Battery backup")
            detailsText: root.s?.name || root.s?.device || ""
            headerActions: Component {
                DActionButton {
                    iconName: "refresh"
                    tooltipText: root.t("Check now")
                    onClicked: root.refresh()
                }
            }

            readonly property var tiles: {
                const t = [];
                if (!root.ok)
                    return t;
                if (root.runtime > 0)
                    t.push({
                        "label": root.onBattery ? root.t("Time left") : root.t("Backup time"),
                        "value": root.longTime(root.runtime),
                        "icon": "schedule",
                        "ratio": -1,
                        "alert": root.low
                    });
                if (root.s.load >= 0)
                    t.push({
                        "label": root.t("Load"),
                        "value": Math.round(root.s.load) + "%",
                        "icon": "speed",
                        "ratio": Math.min(1, root.s.load / 100),
                        "alert": root.s.load >= 90
                    });
                if (root.s.watts >= 0)
                    t.push({
                        "label": root.t("Power use"),
                        "value": Math.round(root.s.watts) + " W",
                        "icon": "bolt",
                        "ratio": -1,
                        "alert": false
                    });
                return t;
            }

            readonly property var notes: {
                const n = [];
                if (!root.s)
                    return n;
                if (root.s.status === "lost")
                    n.push(root.s.message || root.t("No signal from the battery backup."));
                if (root.s.replaceBattery)
                    n.push(root.t("Its battery is worn out. Replace it soon."));
                if (root.s.overload)
                    n.push(root.t("Too much is plugged into it. Unplug something."));
                if (root.s.shuttingDown)
                    n.push(root.t("Shutting down to keep your files safe."));
                return n;
            }

            readonly property var hist: (root.s?.history ?? []).filter(p => p && p.t >= Date.now() - 24 * 3600 * 1000)
            readonly property bool histMoved: {
                if (hist.length < 2)
                    return false;
                let lo = 101, hi = -1;
                for (const p of hist) {
                    lo = Math.min(lo, p.c);
                    hi = Math.max(hi, p.c);
                }
                return hi - lo >= 2;
            }
            readonly property int histLow: {
                let lo = 101;
                for (const p of hist)
                    lo = Math.min(lo, p.c);
                return lo;
            }

            Column {
                width: parent.width
                spacing: PopoutMetrics.contentGap

                // Charge and where the power comes from
                DCard {
                    width: parent.width
                    height: hero.implicitHeight + pad * 2
                    restRadius: Theme.cornerRadiusL

                    Row {
                        id: hero
                        width: parent.width
                        spacing: Theme.spacingM

                        DRingGauge {
                            id: ring
                            width: Theme.iconButtonSize + Theme.spacingL
                            height: width
                            anchors.verticalCenter: parent.verticalCenter
                            value: root.charge >= 0 ? root.charge / 100 : (root.ok ? -1 : 0)
                            trackGap: Theme.spacingXXS
                            ringColor: root.low ? Theme.error : root.onBattery ? Theme.warning : Theme.primary

                            DIcon {
                                anchors.centerIn: parent
                                name: root.ok && !root.onBattery ? (root.s.charging ? "bolt" : "power") : root.icon
                                size: Theme.iconSize
                                filled: true
                                color: root.ok ? ring.ringColor : Theme.onSurfaceVariant
                            }
                        }

                        Column {
                            width: parent.width - ring.width - parent.spacing
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingXXS

                            StyledText {
                                width: parent.width
                                text: root.ok ? (root.charge >= 0 ? root.charge + "%" : root.t("Ready")) : root.t("No signal")
                                font.pixelSize: Theme.fontSizeXXLarge
                                color: root.low ? Theme.error : Theme.onSurface
                            }

                            StyledText {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.onSurfaceVariant
                                text: {
                                    if (!root.ok)
                                        return root.s?.status === "lost" ? root.t("It stopped answering.") : "";
                                    if (root.onBattery)
                                        return (root.s.outageStart > 0 ? root.t("On battery since %1").arg(root.clock(root.s.outageStart)) : root.t("On battery")) + (root.runtime > 0 ? " · " + root.t("about %1 left").arg(root.longTime(root.runtime)) : "");
                                    return root.t("On wall power") + " · " + (root.s.charging ? root.t("Charging") : root.t("Ready"));
                                }
                            }
                        }
                    }
                }

                // Time left, load, power use
                Row {
                    id: tileRow
                    width: parent.width
                    spacing: Theme.groupedListGap
                    visible: pop.tiles.length > 0

                    Repeater {
                        model: pop.tiles

                        DCard {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property real outer: Theme.cornerRadiusL
                            readonly property real inner: Theme.groupedListInnerRadius
                            // The row's ends are round; right to left, the first tile is on the right
                            readonly property real startRadius: index === 0 ? outer : inner
                            readonly property real endRadius: index === pop.tiles.length - 1 ? outer : inner
                            readonly property color tint: modelData.alert ? Theme.error : Theme.primary

                            width: (tileRow.width - tileRow.spacing * (pop.tiles.length - 1)) / pop.tiles.length
                            height: tileCol.implicitHeight + pad * 2
                            restRadius: inner
                            topLeftRadius: I18n.isRtl ? endRadius : startRadius
                            bottomLeftRadius: topLeftRadius
                            topRightRadius: I18n.isRtl ? startRadius : endRadius
                            bottomRightRadius: topRightRadius

                            Column {
                                id: tileCol
                                width: parent.width
                                spacing: Theme.spacingXS

                                DRingGauge {
                                    width: Theme.buttonHeightXS
                                    height: width
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    value: tile.modelData.ratio
                                    strokeWidth: Theme.outlineWidthFocused + Theme.dividerWidth
                                    trackGap: Theme.spacingXXS
                                    ringColor: tile.tint

                                    DIcon {
                                        anchors.centerIn: parent
                                        name: tile.modelData.icon
                                        size: tile.modelData.ratio >= 0 ? Theme.iconSizeSmall : Theme.iconSize
                                        color: tile.tint
                                    }
                                }

                                StyledText {
                                    width: parent.width
                                    text: tile.modelData.value
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Theme.fontWeightMedium
                                    color: tile.modelData.alert ? Theme.error : Theme.onSurface
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    width: parent.width
                                    text: tile.modelData.label
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.onSurfaceVariant
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                // Things that need a hand
                DCard {
                    width: parent.width
                    height: noteCol.implicitHeight + pad * 2
                    restRadius: Theme.cornerRadiusL
                    color: Theme.errorContainer
                    visible: pop.notes.length > 0

                    Column {
                        id: noteCol
                        width: parent.width
                        spacing: Theme.spacingXS

                        Repeater {
                            model: pop.notes

                            Row {
                                required property string modelData
                                width: noteCol.width
                                spacing: Theme.spacingS

                                DIcon {
                                    id: noteIcon
                                    name: "warning"
                                    size: Theme.iconSizeSmall + 2
                                    color: Theme.onErrorContainer
                                }

                                StyledText {
                                    width: parent.width - noteIcon.width - parent.spacing
                                    text: modelData
                                    wrapMode: Text.WordWrap
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.onErrorContainer
                                }
                            }
                        }
                    }
                }

                // The last day, only when something happened
                DCard {
                    width: parent.width
                    height: histCol.implicitHeight + pad * 2
                    restRadius: Theme.cornerRadiusL
                    visible: pop.histMoved

                    Column {
                        id: histCol
                        width: parent.width
                        spacing: Theme.spacingS

                        Item {
                            width: parent.width
                            height: histTitle.implicitHeight

                            StyledText {
                                id: histTitle
                                anchors.left: parent.left
                                text: root.t("Last 24 hours")
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Theme.fontWeightMedium
                                color: Theme.primary
                            }

                            StyledText {
                                anchors.right: parent.right
                                text: root.t("Lowest %1%").arg(pop.histLow)
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.onSurfaceVariant
                            }
                        }

                        DSparkline {
                            width: parent.width
                            height: Theme.iconButtonSize + Theme.spacingL
                            values: pop.hist.map(p => p.c)
                            xValues: pop.hist.map(p => p.t)
                            minimumX: Date.now() - 24 * 3600 * 1000
                            maximumX: Date.now()
                            minimum: 0
                            maximum: 100
                            lineColor: Theme.primary
                        }
                    }
                }

                // Small print
                StyledText {
                    width: parent.width
                    leftPadding: Theme.spacingS
                    rightPadding: Theme.spacingS
                    wrapMode: Text.WordWrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.onSurfaceVariant
                    visible: text !== ""
                    text: {
                        const o = root.s?.lastOutage;
                        if (!o || !o.start || root.onBattery)
                            return "";
                        if (o.end > o.start)
                            return root.t("Last power cut: %1, for %2").arg(root.when(o.start)).arg(root.longTime(Math.round((o.end - o.start) / 1000)));
                        return root.t("Last power cut: %1").arg(root.when(o.start));
                    }
                }
            }
        }
    }
}
