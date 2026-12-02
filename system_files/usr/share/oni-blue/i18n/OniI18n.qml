// Oni Blue's translations for our own Quickshell apps (they run outside DMS, so
// DMS's I18n isn't there). Each app links this file into its folder (Quickshell only
// loads QML from the program's own folder) and keeps its words in translations/<lang>.json,
// in DMS's format: { "English": { "English": "translation" } }.
//
//   OniI18n { id: i18n }                       // reads ./translations
//   text: i18n.tr("%1 pictures").arg(n)       // English when there's no translation
//   LayoutMirroring.enabled: i18n.rtl; LayoutMirroring.childrenInherit: true
//
// Language: DMS's Language setting (session.json "locale"), then the system locale
// (LC_ALL, LC_MESSAGES, LANG), then English: the order DMS uses (Common/I18n.qml).
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property string folder: Qt.resolvedUrl("translations")

    property string dmsLocale: ""
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/dms/session.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.dmsLocale = JSON.parse(text()).locale || "" } catch (e) { root.dmsLocale = "" } }
        onLoadFailed: root.dmsLocale = ""
    }

    // "de_DE.UTF-8" -> "de_DE"; "C" and "POSIX" are English
    readonly property string locale: {
        const raw = dmsLocale || Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || Qt.locale().name
        const l = String(raw).split(".")[0].split("@")[0]
        return (l === "C" || l === "POSIX") ? "en" : l
    }
    readonly property string lang: locale.split(/[_-]/)[0]
    readonly property bool rtl: ["ar", "fa", "he", "iw"].includes(lang)
    readonly property var candidates: [locale, locale.replace("_", "-"), lang].filter(c => c && !c.startsWith("en"))

    // One reader per candidate ("pt_BR", "pt-BR", "pt"); the first that loads wins
    readonly property var table: c0.data !== null ? c0.data : c1.data !== null ? c1.data : (c2.data || ({}))
    component Catalog: FileView {
        property int n
        property var data: null
        path: n < root.candidates.length ? root.folder + "/" + root.candidates[n] + ".json" : ""
        blockLoading: true
        printErrors: false
        onPathChanged: data = null
        onLoaded: { try { data = JSON.parse(text()) } catch (e) { data = null } }
        onLoadFailed: data = null
    }
    Catalog { id: c0; n: 0 }
    Catalog { id: c1; n: 1 }
    Catalog { id: c2; n: 2 }

    function tr(s) {
        const b = table[s]
        return (b && b[s]) || s
    }
}
