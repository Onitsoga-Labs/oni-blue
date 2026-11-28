// Oni Blue emoji picker: a DMS launcher plugin. Super+. opens the launcher with ":"
// typed; search by name ("heart", "thumbs up", "flag japan"). Enter types the emoji
// into the app you were in and copies it. The list is Unicode's own
// (/usr/share/unicode/emoji/emoji-test.txt from the unicode-emoji package).
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property var pluginService: null
    property string trigger: ":"
    property var emojis: []          // [{ char, name, group }]
    property var recent: []          // chars, newest first
    readonly property int maxResults: 60

    signal itemsChanged()

    Component.onCompleted: {
        if (pluginService)
            recent = pluginService.loadPluginData("emojiPicker", "recent", []) || []
    }

    // DMS asks for results the moment the plugin is created, and doesn't ask again
    // when a background load finishes. So the list is read on the first search.
    FileView {
        id: emojiFile
        path: "/usr/share/unicode/emoji/emoji-test.txt"
        blockLoading: true
    }

    function ensureLoaded() {
        if (emojis.length === 0)
            parse(emojiFile.text())
    }

    // Lines look like: 1F600 ; fully-qualified # 😀 E1.0 grinning face
    function parse(data) {
        const out = []
        let group = ""
        for (const line of data.split("\n")) {
            if (line.startsWith("# group: ")) { group = line.slice(9).trim(); continue }
            if (line.indexOf("; fully-qualified") < 0) continue
            const hash = line.indexOf("# ")
            if (hash < 0) continue
            const m = line.slice(hash + 2).match(/^(\S+) E\d+\.\d+ (.+)$/)
            if (m) out.push({ char: m[1], name: m[2], group: group })
        }
        emojis = out
        itemsChanged()
    }

    function toItem(e) {
        return {
            name: e.name.charAt(0).toUpperCase() + e.name.slice(1),
            icon: "unicode:" + e.char,
            comment: e.group,
            action: e.char,
            categories: ["Emoji"]
        }
    }

    function getItems(query) {
        ensureLoaded()
        const q = (query || "").toLowerCase().trim()
        if (q === "") {
            // Recently used first, then the first faces and hands
            const seen = {}
            const items = []
            for (const c of recent) {
                const e = emojis.find(x => x.char === c)
                if (e) { items.push(toItem(e)); seen[c] = true }
            }
            for (const e of emojis) {
                if (items.length >= maxResults) break
                if (!seen[e.char]) items.push(toItem(e))
            }
            return items
        }
        // Every word must match; names that start with the query come first
        const words = q.split(/\s+/)
        const starts = [], contains = []
        for (const e of emojis) {
            const n = e.name.toLowerCase()
            if (!words.every(w => n.indexOf(w) >= 0)) continue
            if (n.startsWith(q) || n.split(" ").some(w => w === words[0])) starts.push(e)
            else contains.push(e)
            if (starts.length >= maxResults) break
        }
        return starts.concat(contains).slice(0, maxResults).map(toItem)
    }

    function executeItem(item) {
        if (!item || !item.action) return
        const c = item.action
        Quickshell.execDetached(["dms", "cl", "copy", c])
        // Type it into the app that had focus, once the launcher has closed
        Quickshell.execDetached(["sh", "-c", "sleep 0.2; exec wtype -- \"$1\"", "wtype", c])
        recent = [c].concat(recent.filter(x => x !== c)).slice(0, 16)
        if (pluginService)
            pluginService.savePluginData("emojiPicker", "recent", recent)
    }
}
