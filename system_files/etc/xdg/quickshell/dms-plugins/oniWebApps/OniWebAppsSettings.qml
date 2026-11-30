import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "oniWebApps"

    // Live copies of the settings and of what the plugin found (it shares a "status")
    property string mode: "label"
    property var hiddenProfiles: []
    readonly property var status: (PluginService.globalVars["oniWebApps"] || {})["status"] || ({})
    readonly property var profiles: status.profiles || []

    function refreshValues() {
        mode = loadValue("mode", "label");
        const h = loadValue("hiddenProfiles", []);
        hiddenProfiles = h && typeof h.length === "number" && typeof h !== "string" ? Array.prototype.slice.call(h) : [];
    }

    function profileKey(p) {
        return (p.browser || "") + "/" + (p.profile || "");
    }

    function setProfileShown(p, shown) {
        const key = profileKey(p);
        const list = hiddenProfiles.filter(k => k !== key);
        if (!shown)
            list.push(key);
        saveValue("hiddenProfiles", list);
    }

    function plural(n, one, many) {
        return n + " " + (n === 1 ? one : many);
    }

    Component.onCompleted: {
        refreshValues();
        // Ask for a fresh look at the browsers, so a new profile shows up here
        PluginService.setGlobalVar("oniWebApps", "refresh", Date.now());
    }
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

    StyledText {
        width: parent.width
        text: "Web apps are sites you install from your browser (\"Install as app\"). With more than one profile, the same site shows up once per profile, with the same name and icon. This tells them apart: each one says which browser and profile it opens."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    SelectionSetting {
        settingKey: "mode"
        label: "Web apps in the launcher"
        description: "Hidden: open them from the browser picker (Super+B) under each profile."
        options: [
            { label: "Labeled by profile", value: "label" },
            { label: "As the browser made them", value: "browser" },
            { label: "Hidden", value: "hide" }
        ]
        defaultValue: "label"
    }

    SelectionSetting {
        visible: root.mode === "label"
        settingKey: "nameProfile"
        label: "Profile in the name"
        description: "The grid shows only the name, so this is how you tell Gmail · Work from Gmail · Personal."
        options: [
            { label: "Only when an app is in more than one profile", value: "dupes" },
            { label: "Always", value: "always" },
            { label: "Never", value: "never" }
        ]
        defaultValue: "dupes"
    }

    SelectionSetting {
        visible: root.mode === "label"
        settingKey: "secondLine"
        label: "Second line"
        description: "Shown under the name in list view and in search."
        options: [
            { label: "Browser and profile (Helium · Work)", value: "both" },
            { label: "Profile only (Work)", value: "profile" },
            { label: "Nothing", value: "none" }
        ]
        defaultValue: "both"
    }

    Column {
        visible: root.mode === "label"
        width: parent.width
        spacing: Theme.spacingS

        StyledText {
            text: "Profiles"
            font.pixelSize: Theme.fontSizeLarge
            font.weight: Theme.fontWeightMedium
            color: Theme.surfaceText
        }

        StyledText {
            width: parent.width
            text: root.profiles.length > 0 ? "Switch a profile off to keep its web apps out of the launcher. They stay in the browser picker." : root.status.scanned ? "No web apps yet. In your browser, open a site and choose \"Install as app\" in its menu. It shows up here by itself." : "Looking for web apps…"
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: root.profiles

            DToggle {
                required property var modelData
                width: parent.width
                text: (modelData.browserName ? modelData.browserName + " · " : "") + modelData.profileName
                description: root.plural(modelData.apps || 0, "web app", "web apps")
                checked: root.hiddenProfiles.indexOf(root.profileKey(modelData)) < 0
                onToggled: isChecked => root.setProfileShown(modelData, isChecked)
            }
        }
    }

    StyledText {
        width: parent.width
        visible: !!root.status.scanned
        text: {
            const s = root.status;
            const parts = [];
            if (s.labeled > 0)
                parts.push(root.plural(s.labeled, "web app", "web apps") + " labeled");
            if (s.hidden > 0)
                parts.push(root.plural(s.hidden, "web app", "web apps") + " hidden");
            let line = parts.length ? parts.join(", ") + "." : (s.found > 0 ? "Nothing changed: web apps look as the browser made them." : "");
            if (s.yours > 0)
                line += (line ? " " : "") + "You changed " + root.plural(s.yours, "web app", "web apps") + " yourself, so Oni Blue leaves " + (s.yours === 1 ? "it" : "them") + " alone.";
            return line;
        }
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StyledText {
        width: parent.width
        text: "Your own changes always win. Rename a web app (right-click → Edit) or show a hidden one (Settings → Launcher → Hidden apps), and Oni Blue leaves that app alone. New web apps are labeled within seconds, and removed ones go away by themselves."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    DButton {
        text: "Put everything back"
        iconName: "undo"
        variant: "tonal"
        onClicked: {
            root.saveValue("mode", "browser");
            PluginService.setGlobalVar("oniWebApps", "restore", Date.now());
            ToastService.showInfo("Web apps are back as your browser made them");
        }
    }

    StyledText {
        width: parent.width
        text: "Removes every name Oni Blue added and shows every web app it hid. Switching this plugin off does the same."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }
}
