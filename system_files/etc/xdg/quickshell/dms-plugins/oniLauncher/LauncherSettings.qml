import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "Model.js" as M

// DMS Settings → Plugins → Launcher. Every value here is a plugin setting DMS saves
// (plugin_settings.json). The dock buttons ask the plugin through a global var; the
// plugin then changes DMS's own dock settings, only on that click.
PluginSettings {
    id: root
    pluginId: "oniLauncher"

    property bool webOn: false
    property string webEngine: "duckduckgo"
    property string webCustomUrl: ""
    property bool runOn: true
    property bool calcOn: true
    property bool chipsOn: true
    property var chipOrder: []           // every chip key, "all" first, in the order shown
    property var chipHidden: []
    readonly property var status: (PluginService.globalVars["oniLauncher"] || {})["status"] || ({})
    readonly property string customProblem: webEngine === "custom" ? M.customUrlProblem(webCustomUrl) : ""

    // Arabic, Persian and Hebrew read right to left: the page mirrors, like DMS's
    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true

    function t(s) {
        return I18n.trFor("oniLauncher", s);
    }

    function arr(v) {
        return v && typeof v.length === "number" && typeof v !== "string" ? Array.prototype.slice.call(v) : [];
    }

    function refreshValues() {
        webOn = loadValue("webOn", false) === true;
        webEngine = loadValue("webEngine", "duckduckgo");
        webCustomUrl = loadValue("webCustomUrl", "");
        runOn = loadValue("runOn", true) !== false;
        calcOn = loadValue("calcOn", true) !== false;
        chipsOn = loadValue("chips", true) !== false;
        chipHidden = arr(loadValue("chipHidden", []));
        chipOrder = M.orderChips(["all"].concat(M.chipKeys()), arr(loadValue("chipOrder", [])), []);
    }

    // A chip's name: ours, or DMS's own word for the category
    function chipLabel(key) {
        if (key === "all")
            return I18n.tr("All");
        if (key === "webapps")
            return t("Web apps");
        if (key === "android")
            return "Android";
        return I18n.tr(key, M.chipInfo(key).context || undefined);
    }

    function moveChip(key, step) {
        chipOrder = M.moveChip(chipOrder, key, step);
        saveValue("chipOrder", chipOrder.filter(k => k !== "all"));
    }

    function showChip(key, on) {
        chipHidden = on ? chipHidden.filter(k => k !== key) : chipHidden.concat([key]);
        saveValue("chipHidden", chipHidden);
    }

    function ask(varName, value) {
        PluginService.setGlobalVar("oniLauncher", varName, value);
    }

    Component.onCompleted: refreshValues()
    Connections {
        target: root
        function onPluginServiceChanged() {
            root.refreshValues();
        }
    }
    Connections {
        target: root.pluginService
        enabled: root.pluginService !== null
        function onPluginDataChanged(changedId) {
            if (changedId === root.pluginId)
                root.refreshValues();
        }
    }

    component Heading: StyledText {
        width: parent.width
        topPadding: Theme.spacingM
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    component Note: StyledText {
        width: parent.width
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    // The same blue tag the installer uses next to anything that leaves the computer
    component PrivacyTag: Row {
        property string text: ""
        width: parent.width
        spacing: Theme.spacingS

        Rectangle {
            width: tagText.implicitWidth + 12
            height: 18
            radius: 5
            color: Theme.primary
            anchors.verticalCenter: parent.verticalCenter

            StyledText {
                id: tagText
                anchors.centerIn: parent
                text: root.t("Privacy").toUpperCase()
                font.pixelSize: 10
                font.weight: Theme.fontWeightBold
                color: Theme.onPrimary
            }
        }

        StyledText {
            width: parent.width - 80
            anchors.verticalCenter: parent.verticalCenter
            text: parent.text
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
        }
    }

    Note {
        text: root.t("Oni Blue's launcher. It searches the same apps, files, settings and plugins as DMS's launcher, and adds a calculator, unit conversion, Run and web apps. Super, Super+Space, Super+R, Super+. and the dock button open it.")
    }

    // ── Opening ──
    Heading {
        text: root.t("Opening")
    }

    ToggleSetting {
        settingKey: "takeOver"
        label: root.t("Open this launcher")
        description: root.t("Off: the keys and the dock button open DMS's launcher instead.")
        defaultValue: true
    }

    Column {
        width: parent.width
        spacing: Theme.spacingS

        StyledText {
            text: root.t("Dock button")
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: Theme.surfaceText
        }

        Note {
            text: root.status.dock === "oni" ? root.t("The dock shows this launcher's button.") : root.status.dock === "dms" ? root.t("The dock shows DMS's Applications button.") : root.status.dock === "mixed" ? root.t("The dock shows both buttons.") : root.status.dock === "none" ? root.t("The dock has no launcher button.") : root.t("Checking the dock…")
        }

        Row {
            spacing: Theme.spacingS

            DButton {
                text: root.t("Use this launcher's button")
                iconName: "rocket_launch"
                enabled: root.status.dock !== "oni"
                onClicked: root.ask("dockRequest", {
                    "which": "oni",
                    "t": Date.now()
                })
            }

            DButton {
                text: root.t("Give the dock back to DMS")
                iconName: "undo"
                variant: "outlined"
                enabled: root.status.dock !== "dms"
                onClicked: root.ask("dockRequest", {
                    "which": "dms",
                    "t": Date.now()
                })
            }
        }

        Note {
            text: root.t("Keys too: ujust launcher oni, or ujust launcher dms to go back.")
        }
    }

    // ── What it finds ──
    Heading {
        text: root.t("What it finds")
    }

    Note {
        text: root.t("Apps, files, folders, clipboard, settings and DMS plugins come from DMS's launcher. Change them in DMS Settings → Launcher.")
    }

    ToggleSetting {
        settingKey: "webAppsOn"
        label: root.t("Web apps")
        description: root.t("A Web apps chip and section, grouped by browser and profile.")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "runOn"
        label: root.t("Run a command")
        description: root.t("Type the trigger, then a command. Ctrl+Enter runs it in a terminal.")
        defaultValue: true
    }

    StringSetting {
        visible: root.runOn
        settingKey: "runTrigger"
        label: root.t("Run trigger")
        placeholder: ">"
        defaultValue: ">"
    }

    ToggleSetting {
        visible: root.runOn
        settingKey: "runHistory"
        label: root.t("Remember commands")
        description: root.t("Kept on this computer only.")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "calcOn"
        label: root.t("Calculator")
        description: root.t("Works offline. 2+2, 15% of 80, sqrt(2), 0x1F.")
        defaultValue: true
    }

    StringSetting {
        visible: root.calcOn
        settingKey: "calcTrigger"
        label: root.t("Calculator trigger")
        placeholder: "="
        defaultValue: "="
    }

    ToggleSetting {
        visible: root.calcOn
        settingKey: "calcInAll"
        label: root.t("Answers in every search")
        description: root.t("Type 12*4 anywhere and the answer shows first.")
        defaultValue: true
    }

    ToggleSetting {
        visible: root.calcOn
        settingKey: "unitsOn"
        label: root.t("Unit conversion")
        description: root.t("5 km in mi, 72 F in C, 1.5 GB in MiB. No money: that needs the internet.")
        defaultValue: true
    }

    ToggleSetting {
        visible: root.calcOn
        settingKey: "unitsInAll"
        label: root.t("Conversions in every search")
        defaultValue: true
    }

    ToggleSetting {
        visible: root.calcOn
        settingKey: "calcHistory"
        label: root.t("Remember results")
        description: root.t("The last 12 results you copied. Kept on this computer only.")
        defaultValue: true
    }

    // ── Web search ──
    Heading {
        text: root.t("Web search")
    }

    PrivacyTag {
        text: root.t("When you press Enter, the search engine you pick gets what you typed. Nothing is sent while you type, and there are no suggestions.")
    }

    ToggleSetting {
        settingKey: "webOn"
        label: root.t("Search the web")
        description: root.t("Off at first. On: a Search the web row, and a trigger.")
        defaultValue: false
    }

    SelectionSetting {
        visible: root.webOn
        settingKey: "webEngine"
        label: root.t("Search engine")
        // From Model.js, so an engine added there shows here too
        options: M.engines().map(e => ({ label: e.id === "custom" ? root.t("Custom") : e.name, value: e.id }))
        defaultValue: "duckduckgo"
    }

    StringSetting {
        visible: root.webOn && root.webEngine === "custom"
        settingKey: "webCustomUrl"
        label: root.t("Search address")
        description: root.t("Put %s where the words go.")
        placeholder: "https://example.com/search?q=%s"
        defaultValue: ""
    }

    Note {
        visible: root.webOn && root.webEngine === "custom"
        text: root.t(root.customProblem ? root.customProblem : "Looks good.")
        color: root.customProblem ? Theme.error : Theme.primary
    }

    StringSetting {
        visible: root.webOn
        settingKey: "webTrigger"
        label: root.t("Web trigger")
        placeholder: "!"
        defaultValue: "!"
    }

    ToggleSetting {
        visible: root.webOn
        settingKey: "webInAll"
        label: root.t("Offer it in every search")
        description: root.t("A Search the web row at the end. It still sends only on Enter.")
        defaultValue: true
    }

    // ── Look ──
    Heading {
        text: root.t("Look")
    }

    SelectionSetting {
        settingKey: "size"
        label: root.t("Size")
        options: [
            { label: root.t("Compact"), value: "compact" },
            { label: root.t("Comfortable"), value: "comfortable" },
            { label: root.t("Large"), value: "large" }
        ]
        defaultValue: "comfortable"
    }

    SelectionSetting {
        settingKey: "appsView"
        label: root.t("Apps")
        options: [
            { label: root.t("Grid"), value: "grid" },
            { label: root.t("List"), value: "list" }
        ]
        defaultValue: "grid"
    }

    ToggleSetting {
        settingKey: "preview"
        label: root.t("Details on the right")
        description: root.t("While you search: the selected item and what you can do with it.")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "chips"
        label: root.t("Filter chips")
        defaultValue: true
    }

    // Which chips show, and their order (ONI-174). Saved as chipOrder and chipHidden.
    Column {
        visible: root.chipsOn
        width: parent.width
        spacing: 2

        Note {
            text: root.t("Pick the chips and their order. All stays first. Chips that don't fit go in More.")
        }

        Repeater {
            model: root.chipOrder

            Rectangle {
                id: chipRow
                required property string modelData
                required property int index
                readonly property bool shown: root.chipHidden.indexOf(modelData) < 0
                readonly property var info: M.chipInfo(modelData)
                width: parent.width
                height: 48
                radius: Theme.cornerRadius
                color: index % 2 ? "transparent" : Theme.withAlpha(Theme.surfaceText, 0.03)

                Rectangle {
                    id: chipCircle
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 15
                    color: Theme.withAlpha(Theme.primary, chipRow.shown ? 0.1 : 0.04)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.primary, chipRow.shown ? 0.22 : 0.1)

                    Glyph {
                        anchors.centerIn: parent
                        name: chipRow.modelData === "all" ? "squares-four" : chipRow.info.icon
                        fallback: chipRow.modelData === "all" ? "apps" : chipRow.info.fallback
                        size: 18
                        color: chipRow.shown ? Theme.primary : Theme.outline
                    }
                }

                StyledText {
                    anchors.left: chipCircle.right
                    anchors.leftMargin: Theme.spacingM
                    anchors.right: chipTools.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.chipLabel(chipRow.modelData) + (chipRow.modelData === "all" ? " · " + root.t("always first") : "")
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeMedium
                    color: chipRow.shown ? Theme.surfaceText : Theme.outline
                }

                Row {
                    id: chipTools
                    visible: chipRow.modelData !== "all"
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingXS

                    DIconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "arrow_upward"
                        tooltipText: root.t("Move up")
                        enabled: chipRow.index > 1
                        onClicked: root.moveChip(chipRow.modelData, -1)
                    }

                    DIconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "arrow_downward"
                        tooltipText: root.t("Move down")
                        enabled: chipRow.index < root.chipOrder.length - 1
                        onClicked: root.moveChip(chipRow.modelData, 1)
                    }

                    DToggle {
                        anchors.verticalCenter: parent.verticalCenter
                        hideText: true
                        text: root.chipLabel(chipRow.modelData)
                        checked: chipRow.shown
                        onToggled: checked => root.showChip(chipRow.modelData, checked)
                    }
                }
            }
        }

        Note {
            text: root.t("Web apps and Android show only when you have some.")
        }
    }

    ToggleSetting {
        settingKey: "hints"
        label: root.t("Key hints at the bottom")
        defaultValue: true
    }

    SelectionSetting {
        settingKey: "animations"
        label: root.t("Opening")
        description: root.t("Reduce motion in DMS Settings turns it off too.")
        options: [
            { label: root.t("Gentle"), value: "gentle" },
            { label: root.t("Lively"), value: "lively" },
            { label: root.t("Off"), value: "off" }
        ]
        defaultValue: "gentle"
    }

    // ── Behavior ──
    Heading {
        text: root.t("Memory")
    }

    ToggleSetting {
        settingKey: "unloadOnClose"
        label: root.t("Free memory when closed")
        description: root.t("Opens a little slower. Off: it stays ready.")
        defaultValue: false
    }

    Row {
        spacing: Theme.spacingS

        DButton {
            text: root.t("Clear history")
            iconName: "delete_sweep"
            variant: "outlined"
            onClicked: root.ask("clearHistory", Date.now())
        }

        Note {
            width: 320
            anchors.verticalCenter: parent.verticalCenter
            text: root.t("Removes remembered commands and results.")
        }
    }
}
