// Oni Blue installer. Runs full screen in the live session (oni-installer.service)
// and drives /usr/libexec/oni-blue/oni-install (as root, through sudo -n).
//
// Screens: Welcome (keyboard) -> Internet (optional) -> Disk (+ encryption) ->
// Confirm erase -> Account (the copy already runs here) -> Wallpapers -> Internet ->
// Apps -> Browser and Android apps (only with internet) -> Privacy -> Installing -> Done.
// Privacy in setup (owner, 2026-11-29): every choice that sends something off this
// computer, uses your location or signs in to an account carries a PrivacyNote, and
// the Privacy screen lists the ones from other screens (privacyElsewhere). Add, change
// or remove such a choice: update both. See docs/MAINTAINING.md → Privacy in setup.
// The copy starts the moment the erase is confirmed, so most of it happens while
// the person types their name and password.
// The mark moves as in branding/BRAND.md (OniMark.qml, a link to the copy the
// start-up screen shares in /usr/share/oni-blue/mark): Boot on the welcome screen,
// Progress while installing, the Spin-up finish when done, Needs attention on errors.
// Brand colors only: night #0A1020, cream #F3ECE0, Onibi blue #4F8DF5.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property string backend: "/usr/libexec/oni-blue/oni-install"
    readonly property color night: "#0A1020"
    readonly property color panel: "#121A2E"
    readonly property color panel2: "#17213A"
    readonly property color line: "#25314F"
    readonly property color cream: "#F3ECE0"
    readonly property color muted: "#A9B0C2"
    readonly property color dim: "#6F7891"
    readonly property color blue: "#4F8DF5"
    readonly property color warn: "#F5B44F"
    readonly property string font: "Inter"
    readonly property string mono: "JetBrains Mono"

    // ---- state --------------------------------------------------------------
    property int page: 0            // 0 welcome, 1 disk, 2 confirm, 3 account, 7 wallpapers, 9 internet, 12 apps, 10 browser, 11 android, 8 privacy, 4 installing, 5 done, 6 error
    property var disks: []
    property var disk: null
    property bool encrypt: true
    property string keymap: "us"
    property string fullName: ""
    property string userName: ""
    property bool userNameEdited: false
    property string password: ""
    property string password2: ""
    property bool showPassword: false
    // Done screen: the drive the installer started from (oni-install unplug-watch).
    // "" until known, "none" when there's nothing to take out (a DVD, a VM's disc).
    property string stickDisk: ""
    property bool stickUsb: false
    property bool unplugged: false      // taken out: the computer restarts by itself
    readonly property bool hasStick: stickDisk !== "" && stickDisk !== "none"
    property string hostName: ""
    property string timezone: "America/New_York"
    property bool tzPicked: false
    property var zones: []              // every time zone the system knows
    property var tzOff: ({})            // zone -> minutes from UTC, right now
    property double now: Date.now()
    property bool tzOpen: false
    // Weather on the bar: the person picks ("location", "city" or "off"); no default
    property string weather: "location" // starts picked, so Install works at once (owner, 2026-11-29)
    property string weatherCity: ""
    // Privacy screen: what this PC shares. All off; the person turns single things on.
    property bool shareCountme: false   // Fedora's weekly install count
    property bool shareBrew: false      // Homebrew analytics
    property bool netCheck: false       // NetworkManager's connectivity check
    // Wallpapers screen: every picture starts picked; the kept ones go in the new home folder
    property var wallList: []           // /usr/share/oni-blue/wallpapers/index.json (installer/build.sh)
    property var wallsOff: ({})         // id -> true when the person left it out
    // Internet screen: optional. A cable just works; Wi-Fi is joined here, and the
    // installed system keeps the network (oni-install finish copies it).
    property bool online: false
    property bool cable: false
    property string wifiNow: ""         // the Wi-Fi network joined, if any
    property bool hasWifi: false
    property var wifiList: []           // [{ ssid, signal, secure, on }], strongest first
    property string wifiPick: ""        // the network whose password is being typed
    property string wifiErr: ""
    property bool wifiBusy: false
    // Browser screen: only shown with internet. Picks from /usr/share/oni-blue/browsers.json;
    // first login installs them. Without the screen, first login installs Helium.
    property var browserList: []
    property var browsers: []           // picked ids; empty: "I'll install my own later"
    property bool browserAsked: false   // the screen was shown, so its answer counts
    readonly property bool askBrowser: (online || browserAsked) && browserList.length > 0
    // Android screen: only with internet, after Browser. Nothing is picked to start with;
    // first boot downloads Android only if asked (oni-android-setup.service).
    property string android: ""         // "" (not now), "nogoogle" or "google"
    property bool androidAsked: false   // the screen was shown, so its answer counts
    readonly property bool askAndroid: online || androidAsked
    readonly property var androidChoices: [
        { id: "", name: "Not now", tag: "",
          text: "Nothing downloads. Add Android apps any time: type ujust setup-android in a terminal.",
          privacy: "", source: "" },
        { id: "nogoogle", name: "Android without Google", tag: "Oni Blue's pick",
          text: "Aurora Store gets you apps from the Play Store with no Google account. F-Droid has free, open-source apps. You can also double-click any .apk file to install it.",
          privacy: "Aurora Store borrows a shared, anonymous Google account from Aurora's own server, then downloads from Google Play. Aurora and Google see your internet address and device type, not who you are. F-Droid needs no account.",
          source: "Aurora Store and F-Droid come from f-droid.org" },
        { id: "google", name: "Google Play", tag: "",
          text: "The real Play Store, signed in with your Google account. One step after setup: register this computer on Google's own page. Oni Blue copies the code for you.",
          privacy: "You sign in to Google, and Google Play Services run inside Android. Google sees your account, your apps and this computer, as on an Android phone.",
          source: "From Waydroid's servers: Google doesn't license Play for PCs, so Oni Blue can't include it" }
    ]
    // Apps screen: the apps on this stick (installer/build.sh lists them), copied while the
    // person types, and the ArtCraft launcher, an extra: not picked to start with. It's a
    // download (first boot, once online), never on the stick.
    property var stickApps: []          // app names, /usr/share/oni-blue/installer/apps.json
    property bool artcraft: false
    readonly property string artcraftNote: "The launcher and the apps you pick download from ArtCraft (getartcraft.com) and GitHub, and check there for updates. Font previews come from ArtCraft's preview server. These servers see your internet address, as any website does. ArtCraft and its apps have their own privacy settings, which you manage in each app."
    // What the launcher offers, grouped so the choice is clear before picking it
    readonly property var artcraftSuites: [
        { t: "Office", apps: "Documents (WordCraft), spreadsheets (GridCraft), slides (DeckCraft), PDFs (PdfCraft)" },
        { t: "Photo, video and sound", apps: "Photo editing (PhotoCraft), photo library and raw (LightCraft), video (FilmCraft), audio (SoundCraft), animation (AniCraft), effects (EffectCraft)" },
        { t: "Design", apps: "Illustration (VectorCraft), page layout (DesignCraft), app and web design (FigCraft)" },
        { t: "3D and industrial design", apps: "CAD (CADCraft), materials (MaterialCraft), 3D texture painting (TextureCraft)" }
    ]
    function androidChoice(id) {
        for (const c of androidChoices) if (c.id === id) return c
        return androidChoices[0]
    }
    // Privacy choices made on other screens, listed on the Privacy screen with a way back
    readonly property var privacyElsewhere: {
        const out = [{
            page: askBrowser ? 10 : -1, what: "Browser",
            picked: !askBrowser ? "Helium, at first start" : browsers.length === 0 ? "None for now" : browsers.map(id => browserName(id)).join(", "),
            note: "Each browser has its own privacy settings: tracking, sync, sign-in and what it reports to its maker. Oni Blue leaves them to you."
        }]
        if (askAndroid) {
            const c = androidChoice(android)
            out.push({ page: 11, what: "Android apps", picked: c.name, note: c.privacy || "Nothing downloads, nothing is shared." })
        }
        out.push({ page: 12, what: "ArtCraft apps", picked: artcraft ? "Launcher added" : "Not added",
                   note: artcraft ? artcraftNote : "Not added, so nothing asks ArtCraft's servers." })
        out.push({
            page: 3, what: "Computer name", picked: hostName,
            note: "Other devices on your network see this name. It doesn't include your own name unless you type it in."
        })
        return out
    }

    property string copyState: "idle"   // idle, running, done, failed
    property real copyPct: 0
    property double copyBytes: 0
    property double copyTotal: 0
    property double rateT0: -1          // first progress sample, for the time left
    property double rateB0: 0
    property var rateSamples: []        // the last 20 seconds of progress, for the speed
    property int startIdx: -1           // how far the copy step got (startOrder)
    property int finishIdx: -1          // how far the finish step got (finishOrder)
    property bool installed: false
    property var details: ({})          // step id -> latest detail line
    property string errorText: ""
    property int elapsed: 0

    readonly property var startOrder: ["prepare", "format", "encrypt", "copy", "apps", "copied"]
    readonly property var finishOrder: ["wait", "password", "account", "settings", "unmount", "done"]

    readonly property var keymaps: [
        { k: "us", t: "English (US)", tz: "America/New_York" }, { k: "gb", t: "English (UK)", tz: "Europe/London" },
        { k: "de", t: "Deutsch", tz: "Europe/Berlin" }, { k: "fr", t: "Français", tz: "Europe/Paris" },
        { k: "es", t: "Español", tz: "Europe/Madrid" }, { k: "latam", t: "Español (Latinoamérica)", tz: "America/Mexico_City" },
        { k: "it", t: "Italiano", tz: "Europe/Rome" }, { k: "pt", t: "Português", tz: "Europe/Lisbon" },
        { k: "br", t: "Português (Brasil)", tz: "America/Sao_Paulo" }, { k: "ch", t: "Schweiz", tz: "Europe/Zurich" },
        { k: "nl", t: "Nederlands (US layout)", tz: "Europe/Amsterdam" }, { k: "se", t: "Svenska", tz: "Europe/Stockholm" },
        { k: "no", t: "Norsk", tz: "Europe/Oslo" }, { k: "dk", t: "Dansk", tz: "Europe/Copenhagen" },
        { k: "fi", t: "Suomi", tz: "Europe/Helsinki" }, { k: "pl", t: "Polski", tz: "Europe/Warsaw" },
        { k: "cz", t: "Čeština", tz: "Europe/Prague" }, { k: "jp", t: "日本語", tz: "Asia/Tokyo" }
    ]
    // Time zones most people need, by a name they'd recognize
    readonly property var popular: [
        { z: "America/New_York", n: "US Eastern (New York)" }, { z: "America/Chicago", n: "US Central (Chicago)" },
        { z: "America/Denver", n: "US Mountain (Denver)" }, { z: "America/Phoenix", n: "Arizona (Phoenix)" },
        { z: "America/Los_Angeles", n: "US Pacific (Los Angeles)" }, { z: "America/Anchorage", n: "Alaska (Anchorage)" },
        { z: "Pacific/Honolulu", n: "Hawaii (Honolulu)" }, { z: "America/Toronto", n: "Canada Eastern (Toronto)" },
        { z: "America/Vancouver", n: "Canada Pacific (Vancouver)" }, { z: "America/Mexico_City", n: "Mexico (Mexico City)" },
        { z: "America/Sao_Paulo", n: "Brazil (São Paulo)" }, { z: "Europe/London", n: "UK and Ireland (London)" },
        { z: "Europe/Berlin", n: "Central Europe (Berlin)" }, { z: "Europe/Paris", n: "France (Paris)" },
        { z: "Europe/Athens", n: "Eastern Europe (Athens)" }, { z: "Africa/Lagos", n: "West Africa (Lagos)" },
        { z: "Africa/Johannesburg", n: "South Africa (Johannesburg)" }, { z: "Asia/Dubai", n: "Gulf (Dubai)" },
        { z: "Asia/Kolkata", n: "India (Kolkata)" }, { z: "Asia/Singapore", n: "Singapore" },
        { z: "Asia/Shanghai", n: "China (Shanghai)" }, { z: "Asia/Tokyo", n: "Japan (Tokyo)" },
        { z: "Asia/Seoul", n: "Korea (Seoul)" }, { z: "Australia/Sydney", n: "Australia Eastern (Sydney)" },
        { z: "Pacific/Auckland", n: "New Zealand (Auckland)" }, { z: "UTC", n: "UTC (no time zone)" }
    ]
    // Computer names start as oni-blue-<word>; the whole name can be changed.
    // Words: light, space, fire, elements, gems and stones.
    readonly property var words: [
        "neon", "argon", "xenon", "krypton", "radon", "cobalt", "titan", "ion", "photon", "plasma",
        "quasar", "pulsar", "nebula", "nova", "comet", "orbit", "zenith", "aurora", "lumen", "halo",
        "ember", "flare", "blaze", "cinder", "spark", "ignis", "prism", "eclipse", "meteor", "vortex",
        "vega", "lyra", "orion", "sirius", "rigel", "altair", "deneb", "polaris", "andromeda", "cosmos",
        "onyx", "opal", "jade", "garnet", "topaz", "quartz", "beryl", "jasper", "obsidian", "basalt",
        "granite", "sapphire", "ruby", "amber", "citrine", "peridot", "zircon", "agate", "pyrite", "lapis"
    ]

    function human(bytes) {
        const gb = bytes / 1e9
        return gb >= 1000 ? (gb / 1000).toFixed(1) + " TB" : (gb >= 10 ? Math.round(gb) : gb.toFixed(1)) + " GB"
    }
    function slug(s) {
        return s.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
                .replace(/[^a-z0-9]+/g, "").slice(0, 24)
    }
    function initials(s) {
        const p = s.trim().split(/\s+/).filter(x => x !== "")
        if (p.length === 0) return "?"
        return (p[0][0] + (p.length > 1 ? p[p.length - 1][0] : "")).toUpperCase()
    }
    // Shuffle keeps the first part (yours, if you typed one) and changes only the word
    // at the end: "ago-laptop" -> "ago-laptop-ember" -> "ago-laptop-quartz".
    function newHostName() {
        const parts = hostName.replace(/^-+|-+$/g, "").split("-").filter(p => p !== "")
        if (parts.length > 1 && words.indexOf(parts[parts.length - 1].toLowerCase()) >= 0) parts.pop()
        const base = parts.join("-") || "oni-blue"
        let w = hostName
        while (w === hostName) {
            const word = words[Math.floor(Math.random() * words.length)]
            w = base.slice(0, 62 - word.length).replace(/-+$/, "") + "-" + word
        }
        hostName = w
    }
    readonly property bool userOk: /^[a-z_][a-z0-9_-]{0,31}$/.test(userName)
    readonly property bool hostOk: /^[A-Za-z0-9][A-Za-z0-9-]{0,62}$/.test(hostName)
    readonly property bool passOk: password.length >= 1 && password === password2
    readonly property bool weatherOk: weather === "location" || weather === "off" || (weather === "city" && weatherCity.trim() !== "")
    readonly property bool accountOk: fullName.trim() !== "" && userOk && passOk && hostOk
    // Oni Blue's own wallpapers ("always" in the list) always come along and aren't
    // shown; the Wallpapers screen offers only the extras.
    readonly property var wallChoices: wallList.filter(w => !w.always)
    readonly property var wallsKept: wallList.filter(w => w.always || !wallsOff[w.id])
    readonly property var extrasKept: wallChoices.filter(w => !wallsOff[w.id])
    readonly property bool wallsOk: wallList.length === 0 || wallsKept.length > 0
    readonly property var wallStyles: {
        const s = []
        for (const w of wallChoices) if (s.indexOf(w.style) < 0) s.push(w.style)
        return s
    }
    // [picked, all] for the pictures that match, and switching them all on or off
    function wallCount(match) {
        let on = 0, all = 0
        for (const w of wallChoices) if (match(w)) { all++; if (!wallsOff[w.id]) on++ }
        return [on, all]
    }
    function toggleWalls(match) {
        const c = wallCount(match), o = Object.assign({}, wallsOff)
        for (const w of wallChoices) if (match(w)) { if (c[0] < c[1]) delete o[w.id]; else o[w.id] = true }
        wallsOff = o
    }
    function accountNext() {
        if (!accountOk) return
        page = wallChoices.length > 0 ? 7 : 9
    }
    function toggleBrowser(id) {
        const b = browsers.slice(), i = b.indexOf(id)
        if (i >= 0) b.splice(i, 1); else b.push(id)
        browsers = b
    }
    function browserName(id) {
        for (const b of browserList) if (b.id === id) return b.name
        return id
    }
    // nmcli -t lines: fields split at ":", with "\:" and "\\" inside a field
    function nmFields(l) {
        const out = []
        let cur = ""
        for (let i = 0; i < l.length; i++) {
            const ch = l[i]
            if (ch === "\\" && i + 1 < l.length) { cur += l[++i]; continue }
            if (ch === ":") { out.push(cur); cur = ""; continue }
            cur += ch
        }
        out.push(cur)
        return out
    }
    function mmss(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

    // Password strength: only a tip. Any password is allowed.
    function strength(p) {
        if (p.length === 0) return 0
        const common = ["password", "123456", "12345678", "123456789", "qwerty", "letmein", "welcome", "admin",
                        "iloveyou", "monkey", "dragon", "111111", "abc123", "oni", "oniblue", "changeme", "passw0rd"]
        if (common.indexOf(p.toLowerCase()) >= 0) return 1
        let pool = 0
        if (/[a-z]/.test(p)) pool += 26
        if (/[A-Z]/.test(p)) pool += 26
        if (/[0-9]/.test(p)) pool += 10
        if (/[^A-Za-z0-9]/.test(p)) pool += 33
        const uniq = new Set(p.split("")).size
        const bits = Math.min(p.length, uniq * 2) * Math.log2(Math.max(pool, 2))
        return bits < 28 ? 1 : bits < 45 ? 2 : bits < 65 ? 3 : 4
    }
    readonly property int pwLevel: strength(password)

    // Time zones
    readonly property bool clock12: keymap === "us"
    function zoneName(z) {
        for (const p of popular) if (p.z === z) return p.n
        const parts = z.split("/")
        return parts[parts.length - 1].replace(/_/g, " ")
    }
    function zoneTime(z) {
        const off = tzOff[z]
        if (off === undefined) return ""
        const d = new Date(now + off * 60000)
        let h = d.getUTCHours()
        const mi = String(d.getUTCMinutes()).padStart(2, "0")
        if (clock12) { const ap = h < 12 ? "AM" : "PM"; h = h % 12 || 12; return h + ":" + mi + " " + ap }
        return String(h).padStart(2, "0") + ":" + mi
    }
    function tzItems(q) {
        q = q.toLowerCase().trim()
        const match = s => s.toLowerCase().replace(/_/g, " ").indexOf(q) >= 0
        const out = []
        const pop = popular.filter(p => q === "" || match(p.n) || match(p.z))
        if (pop.length > 0) {
            out.push({ head: "Popular" })
            for (const p of pop) out.push({ z: p.z, n: p.n, sub: p.z.replace(/_/g, " ") })
        }
        let last = ""
        for (const z of zones) {
            if (q !== "" && !match(z)) continue
            const parts = z.split("/")
            const region = parts.length > 1 ? parts[0] : "Other"
            if (region !== last) { out.push({ head: region }); last = region }
            out.push({ z: z, n: parts[parts.length - 1].replace(/_/g, " "), sub: parts.length > 2 ? parts.slice(1, -1).join(" · ").replace(/_/g, " ") : region })
        }
        return out
    }

    function setKeymap(k) {
        keymap = k
        // Type in the chosen layout right away (the password too)
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ input = { kb_layout = \"" + k.split("-")[0] + "\" } })"])
        // A first guess at the time zone, until the person picks one
        if (!tzPicked) for (const m of keymaps) if (m.k === k) timezone = m.tz
    }

    // Install steps as the person sees them
    readonly property var plan: [
        { key: "disk", proc: "start", ids: ["prepare", "format"], t: "Get the disk ready" },
        { key: "encrypt", proc: "start", ids: ["encrypt"], t: "Encrypt the disk", only: "encrypt" },
        { key: "copy", proc: "start", ids: ["copy"], t: "Copy Oni Blue" },
        { key: "apps", proc: "start", ids: ["apps", "copied"], t: "Add your apps" },
        { key: "password", proc: "finish", ids: ["password"], t: "Lock the disk with your password", only: "encrypt" },
        { key: "account", proc: "finish", ids: ["account"], t: "Create your account" },
        { key: "settings", proc: "finish", ids: ["settings"], t: "Save your settings" },
        { key: "wrap", proc: "finish", ids: ["unmount", "done"], t: "Wrap up" }
    ].filter(s => !s.only || encrypt)
    function stepState(s) {
        const order = s.proc === "start" ? startOrder : finishOrder
        const at = s.proc === "start" ? startIdx : finishIdx
        const first = order.indexOf(s.ids[0]), last = order.indexOf(s.ids[s.ids.length - 1])
        if (installed) return "done"
        if (s.proc === "start" && copyState === "done") return "done"
        if (s.key === "apps" && at >= first) return "now"
        if (at > last) return "done"
        if (at >= first) return "now"
        return "todo"
    }
    function stepDetail(s) {
        if (s.key === "copy" && stepState(s) === "now") {
            if (copyTotal <= 0) return details["copy"] || ""
            // The disk holds a bit more than the image (file system overhead), and
            // bootc still writes the boot loader after the last byte lands
            if (copyBytes >= copyTotal * 0.98) return human(copyTotal) + " copied · getting it ready to start"
            let d = human(copyBytes) + " of " + human(copyTotal)
            // The first seconds are slow (the copy is still starting up), so a guess then is
            // far off. Say nothing until 20 seconds and 3% are in, then use the last 20
            // seconds' speed.
            const t = elapsed - rateT0
            if (rateT0 < 0 || t < 20 || copyBytes - rateB0 < copyTotal * 0.03) return d + " · working out the time left"
            const s0 = rateSamples.length ? rateSamples[0] : null
            const rate = s0 && elapsed - s0.t >= 5 && copyBytes > s0.b ? (copyBytes - s0.b) / (elapsed - s0.t)
                                                                      : (copyBytes - rateB0) / t
            const left = (copyTotal - copyBytes) / rate
            d += left < 60 ? " · less than a minute left" : " · about " + Math.ceil(left / 60) + " min left"
            return d
        }
        if (s.key === "copy" && stepState(s) === "done") return "Copied in " + mmss(copyTime)
        for (let i = s.ids.length - 1; i >= 0; i--) if (details[s.ids[i]]) return details[s.ids[i]]
        return ""
    }
    property int copyTime: 0
    readonly property real overall: installed ? 1 : Math.min(0.99,
        0.06 * Math.min(1, (startIdx + 1) / 3) +
        0.80 * (copyState === "done" ? 1 : Math.min(0.99, copyPct / 100)) +
        0.14 * Math.max(0, (finishIdx + 1) / finishOrder.length))
    readonly property var current: {
        for (const s of plan) if (stepState(s) === "now") return s
        return null
    }

    // ---- backend ------------------------------------------------------------
    Process {
        id: listDisks
        command: ["sudo", "-n", root.backend, "disks"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { root.disks = JSON.parse(text) } catch (e) { root.disks = [] } } }
    }
    Process {
        id: listZones
        // Each zone with its offset from UTC right now, for the clocks in the list
        command: ["sh", "-c", "for z in $(timedatectl list-timezones); do printf '%s %s\\n' \"$z\" \"$(TZ=$z date +%z)\"; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const zs = [], off = {}
                for (const l of text.split("\n")) {
                    const p = l.split(" ")
                    if (p.length < 2 || p[0] === "") continue
                    const s = p[1]
                    zs.push(p[0])
                    off[p[0]] = (s[0] === "-" ? -1 : 1) * (parseInt(s.substr(1, 2)) * 60 + parseInt(s.substr(3, 2)))
                }
                if (off["UTC"] === undefined) off["UTC"] = 0
                root.zones = zs
                root.tzOff = off
            }
        }
    }
    Process {
        id: listStickApps
        command: ["cat", "/usr/share/oni-blue/installer/apps.json"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { root.stickApps = JSON.parse(text) } catch (e) { root.stickApps = [] } } }
    }
    Process {
        id: listWalls
        command: ["cat", "/usr/share/oni-blue/wallpapers/index.json"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { root.wallList = JSON.parse(text) } catch (e) { root.wallList = [] } } }
    }
    Process {
        id: listBrowsers
        command: ["cat", "/usr/share/oni-blue/browsers.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.browserList = JSON.parse(text) } catch (e) { root.browserList = [] }
                root.browsers = root.browserList.filter(b => b.pick).map(b => b.id)
            }
        }
    }
    Timer { interval: 15000; repeat: true; running: true; onTriggered: root.now = Date.now() }

    // Internet: what's connected, checked every few seconds until the install starts
    Process {
        id: netState
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                let cable = false, wifi = "", hasWifi = false
                for (const l of text.split("\n")) {
                    const f = root.nmFields(l)
                    if (f.length < 3) continue
                    if (f[0] === "wifi") hasWifi = true
                    if (f[1] !== "connected") continue
                    if (f[0] === "ethernet") cable = true
                    else if (f[0] === "wifi") wifi = f[2]
                }
                root.cable = cable; root.wifiNow = wifi; root.hasWifi = hasWifi
                root.online = cable || wifi !== ""
            }
        }
    }
    Timer {
        interval: root.page === 9 ? 3000 : 8000; repeat: true; triggeredOnStart: true
        running: root.page !== 4 && root.page !== 5 && root.page !== 6
        onTriggered: if (!netState.running) netState.running = true
    }
    Process {
        id: wifiScan
        property bool rescan: false
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", rescan ? "yes" : "auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                const best = {}
                for (const l of text.split("\n")) {
                    const f = root.nmFields(l)
                    if (f.length < 4 || f[1] === "") continue
                    const w = { ssid: f[1], signal: parseInt(f[2]) || 0, secure: f[3] !== "" && f[3] !== "--", on: f[0] === "*" }
                    const o = best[w.ssid]
                    if (!o || w.on || (!o.on && w.signal > o.signal)) best[w.ssid] = w
                }
                root.wifiList = Object.values(best).sort((a, b) => (b.on - a.on) || (b.signal - a.signal)).slice(0, 12)
            }
        }
        onExited: rescan = false
    }
    Timer {
        interval: 12000; repeat: true; triggeredOnStart: true
        running: root.page === 9 && root.hasWifi
        onTriggered: if (!wifiScan.running) wifiScan.running = true
    }
    // Joining a Wi-Fi network: the password goes to the backend in a file only this
    // account can read (never on a command line), and the file is removed at once
    FileView { id: wifiFile; blockWrites: true; path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/oni-wifi.json" }
    Process {
        id: wifiJoin
        command: ["sh", "-c", "sudo -n \"$0\" wifi < \"$1\"; rc=$?; rm -f \"$1\"; exit $rc", root.backend, wifiFile.path]
        stdout: SplitParser { onRead: l => { if (l.startsWith("ERROR ")) root.wifiErr = l.slice(6) } }
        onExited: code => {
            root.wifiBusy = false
            if (code === 0) { root.wifiErr = ""; root.wifiPick = "" }
            else if (root.wifiErr === "") root.wifiErr = "Couldn't join that network. Try again."
            netState.running = true
            wifiScan.running = true
        }
    }
    function joinWifi(ssid, pass) {
        if (wifiBusy) return
        wifiErr = ""; wifiBusy = true
        wifiFile.setText(JSON.stringify({ ssid: ssid, password: pass }))
        wifiJoin.running = true
    }

    function handle(l, proc) {
        if (l.startsWith("STEP ")) {
            const parts = l.split(" ")
            const id = parts[1]
            if (proc === "start") root.startIdx = Math.max(root.startIdx, root.startOrder.indexOf(id))
            if (proc === "start" && (id === "apps" || id === "copied") && !root.copyTime) root.copyTime = root.elapsed
            else root.finishIdx = Math.max(root.finishIdx, root.finishOrder.indexOf(id))
            root.lastStep = id
        } else if (l.startsWith("DETAIL ")) {
            const d = Object.assign({}, root.details)
            d[root.lastStep] = l.slice(7)
            root.details = d
        } else if (l.startsWith("PROGRESS ")) {
            const p = l.split(" ")
            root.copyPct = Math.min(99, parseFloat(p[1]))
            root.copyBytes = parseFloat(p[2]); root.copyTotal = parseFloat(p[3])
            if (root.rateT0 < 0 && root.copyBytes > 0) { root.rateT0 = root.elapsed; root.rateB0 = root.copyBytes }
            const keep = root.rateSamples.filter(x => root.elapsed - x.t <= 20)
            keep.push({ t: root.elapsed, b: root.copyBytes })
            root.rateSamples = keep
        } else if (l.startsWith("ERROR ")) root.errorText += l.slice(6) + "\n"
    }
    property string lastStep: ""

    Process {
        id: startCopy
        command: ["sudo", "-n", root.backend, "start", root.disk ? root.disk.path : "/dev/null"].concat(root.encrypt ? ["--encrypt"] : [])
        stdout: SplitParser { onRead: l => root.handle(l, "start") }
        stderr: StdioCollector { id: startErr }
        onExited: code => {
            root.copyState = code === 0 ? "done" : "failed"
            if (code === 0) { root.copyPct = 100; if (!root.copyTime) root.copyTime = root.elapsed }
            else {
                if (root.errorText === "") root.errorText = startErr.text || ("Copying stopped unexpectedly (code " + code + ").")
                if (root.page !== 6) root.page = 6
            }
        }
    }
    FileView { id: accountFile; blockWrites: true; path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/oni-account.json" }
    Process {
        id: finish
        command: ["sh", "-c", "sudo -n \"$0\" finish < \"$1\"; rc=$?; rm -f \"$1\"; exit $rc", root.backend, accountFile.path]
        stdout: SplitParser { onRead: l => root.handle(l, "finish") }
        stderr: StdioCollector { id: finishErr }
        onExited: code => {
            if (code === 0) { root.installed = true; return }   // the mark lands, then Done
            if (root.errorText === "") root.errorText = finishErr.text || ("The last step stopped unexpectedly (code " + code + ").")
            root.page = 6
        }
    }
    // Done: the backend restarts the computer once the stick is out (it watches from
    // RAM); here the card says so. The disk's size file in /sys goes when it's out.
    Process {
        id: unplugWatch
        command: ["sudo", "-n", root.backend, "unplug-watch"]
        stdout: SplitParser {
            onRead: l => {
                const p = l.split(" ")
                if (p[0] !== "STICK") return
                root.stickUsb = p[2] === "usb"
                root.stickDisk = p[1] || "none"
            }
        }
        onExited: code => { if (root.stickDisk === "") root.stickDisk = "none" }
    }
    FileView {
        id: stickSize
        path: root.hasStick ? "/sys/class/block/" + root.stickDisk + "/size" : ""
        printErrors: false
        onLoadFailed: if (root.hasStick) root.unplugged = true
    }
    Timer {
        interval: 400; repeat: true
        running: root.page === 5 && root.hasStick && !root.unplugged
        onTriggered: stickSize.reload()
    }
    function confirmErase() {
        copyState = "running"
        elapsed = 0; copyPct = 0; copyBytes = 0; copyTotal = 0; rateT0 = -1; rateSamples = []; copyTime = 0
        startIdx = -1; finishIdx = -1; details = ({}); errorText = ""
        startCopy.running = true
        page = 3
    }
    function install() {
        if (!accountOk || !wallsOk || !weatherOk) return
        accountFile.setText(JSON.stringify({
            username: userName, fullname: fullName.trim(), password: password,
            hostname: hostName, timezone: timezone, keymap: keymap,
            weather: weather, weathercity: weather === "city" ? weatherCity.trim() : "",
            walls: wallsKept.map(w => w.id).join(" "),
            countme: shareCountme ? "1" : "", brewanalytics: shareBrew ? "1" : "", netcheck: netCheck ? "1" : "",
            browserasked: browserAsked ? "1" : "", browsers: browsers.join(" "),
            androidasked: androidAsked ? "1" : "", android: androidAsked ? android : "",
            artcraft: artcraft ? "1" : ""
        }))
        password = ""; password2 = ""   // the backend has it now; keep no copy in memory
        page = 4
        finish.running = true
    }
    function tryAgain() {
        copyState = "idle"; installed = false; errorText = ""
        startIdx = -1; finishIdx = -1; details = ({})
        page = 1
    }
    Timer { interval: 1000; repeat: true; running: root.copyState === "running" || (root.page === 4 && !root.installed); onTriggered: root.elapsed++ }
    Timer { id: tryQuit; interval: 1200; onTriggered: Qt.quit() }

    // Each page puts the keyboard on its main action. The erase page starts on Back,
    // so Enter alone never erases a disk.
    onPageChanged: {
        focusTimer.start()
        if (page === 10) browserAsked = true
        if (page === 11) androidAsked = true
        if (page === 5 && stickDisk === "") unplugWatch.running = true
    }
    Timer {
        id: focusTimer; interval: 280
        onTriggered: {
            if (root.page === 0) installBtn.forceActiveFocus()
            else if (root.page === 1) { if (!root.disk) { const own = root.disks.filter(d => !d.removable); if (own.length === 1) root.disk = own[0] } nextBtn.forceActiveFocus() }
            else if (root.page === 2) backBtn.forceActiveFocus()
            else if (root.page === 3) nameField.focusIt()
            else if (root.page === 9) netNext.forceActiveFocus()
            else if (root.page === 7) { wallFlick.contentY = 0; wallAll.forceActiveFocus() }
            else if (root.page === 10) { browserFlick.contentY = 0; browserNext.forceActiveFocus() }
            else if (root.page === 11) androidNext.forceActiveFocus()
            else if (root.page === 12) appsNext.forceActiveFocus()
            else if (root.page === 8) wLoc.forceActiveFocus()
            else if (root.page === 5) restartBtn.forceActiveFocus()
            else if (root.page === 6) againBtn.forceActiveFocus()
        }
    }
    Component.onCompleted: { newHostName(); focusTimer.start() }

    // ---- window -------------------------------------------------------------
    PanelWindow {
        id: win
        anchors { top: true; bottom: true; left: true; right: true }
        color: root.night
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "oni-installer"

        // Soft glow behind the content (flat brand blue, very faint)
        Rectangle {
            width: parent.width * 0.9; height: width
            radius: width / 2
            x: parent.width * 0.55; y: -height * 0.55
            color: root.blue; opacity: 0.07
        }

        // Header: logo, name, steps
        RowLayout {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 36 }
            spacing: 14
            Image {
                source: "file:///usr/share/oni-blue/logo/oni-blue-mark-on-dark.svg"
                sourceSize.width: 40; sourceSize.height: 40
                Layout.preferredWidth: 40; Layout.preferredHeight: 40
            }
            Text { text: "Oni Blue"; color: root.cream; font.family: root.font; font.pixelSize: 22; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            Repeater {
                id: stepsRep
                // Each step and its pages; Apps: the stick's apps, then browser and Android
                // (those two only with internet)
                readonly property var steps: [
                    { t: "Welcome", p: [0] }, { t: "Disk", p: [1, 2] }, { t: "Account", p: [3] },
                    { t: "Wallpapers", p: [7] }, { t: "Internet", p: [9] }, { t: "Apps", p: [12, 10, 11] },
                    { t: "Privacy", p: [8] }, { t: "Install", p: [4, 6] }
                ]
                readonly property int stepOf: {
                    if (root.page === 5) return steps.length          // done: every step ticked
                    for (let i = 0; i < steps.length; i++) if (steps[i].p.indexOf(root.page) >= 0) return i
                    return 0
                }
                model: steps.map(x => x.t)
                delegate: RowLayout {
                    required property int index
                    required property string modelData
                    readonly property int stepOf: stepsRep.stepOf
                    spacing: 8
                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: index < stepOf ? root.blue : "transparent"
                        border.color: index <= stepOf ? root.blue : root.line; border.width: 2
                        Behavior on color { ColorAnimation { duration: 200 } }
                        Text {
                            anchors.centerIn: parent
                            text: index < stepOf ? "✓" : (index + 1)
                            color: index < stepOf ? root.night : (index === stepOf ? root.cream : root.muted)
                            font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold
                        }
                    }
                    Text { text: modelData; color: index === stepOf ? root.cream : root.muted; font.family: root.font; font.pixelSize: 14 }
                    Rectangle { visible: index < stepsRep.count - 1; width: stepsRep.count > 7 ? 18 : 28; height: 2; color: index < stepOf ? root.blue : root.line }
                }
            }
        }

        // Pages
        Item {
            id: pages
            anchors { top: header.bottom; bottom: footer.top; left: parent.left; right: parent.right }
            Item {
                id: stage
                anchors.centerIn: parent
                width: Math.min(parent.width - 80, 1040)
                height: Math.min(parent.height - 30, 660)

                // 0 — Welcome
                Page {
                    pages: [0]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 18
                        Item { Layout.fillHeight: true }
                        OniMark {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 168; Layout.preferredHeight: 168
                            mode: "boot"
                        }
                        Title { text: "Welcome to Oni Blue"; Layout.alignment: Qt.AlignHCenter }
                        Sub { text: "A calm, fast desktop that looks after itself. Installing takes a few minutes and needs no internet."; Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560 }
                        Item { height: 6 }
                        Label { text: "Keyboard"; Layout.alignment: Qt.AlignHCenter }
                        Flow {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 640
                            spacing: 8
                            Repeater {
                                model: root.keymaps
                                delegate: Chip { required property var modelData; text: modelData.t; on: root.keymap === modelData.k; onPicked: root.setKeymap(modelData.k) }
                            }
                        }
                        Field { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 360; placeholder: "Try your keyboard here" }
                        Item { Layout.fillHeight: true }
                    }
                }

                // 1 — Disk
                Page {
                    pages: [1]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 16
                        Title { text: "Where should Oni Blue go?" }
                        Sub { text: "Pick the disk inside this computer. The drive you started from isn't listed." }
                        Repeater {
                            model: root.disks
                            delegate: Rectangle {
                                id: dk
                                required property var modelData
                                readonly property bool picked: root.disk !== null && root.disk.path === modelData.path
                                Layout.fillWidth: true
                                height: 84; radius: 16
                                color: picked ? Qt.rgba(0.31, 0.55, 0.96, 0.16) : (dka.containsMouse ? root.panel2 : root.panel)
                                border.color: activeFocus ? root.cream : (picked ? root.blue : root.line)
                                border.width: 2
                                activeFocusOnTab: true
                                Keys.onReturnPressed: root.disk = dk.modelData
                                Keys.onSpacePressed: root.disk = dk.modelData
                                Behavior on color { ColorAnimation { duration: 140 } }
                                RowLayout {
                                    anchors { fill: parent; leftMargin: 22; rightMargin: 22 }
                                    spacing: 18
                                    Text { text: dk.modelData.removable ? "⏏" : "▤"; color: root.blue; font.pixelSize: 30 }
                                    ColumnLayout {
                                        spacing: 2
                                        Text { text: dk.modelData.model; color: root.cream; font.family: root.font; font.pixelSize: 18; font.weight: Font.DemiBold }
                                        Text { text: root.human(dk.modelData.size) + "  ·  " + dk.modelData.path + (dk.modelData.removable ? "  ·  external" : ""); color: root.muted; font.family: root.font; font.pixelSize: 14 }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text { visible: dk.picked; text: "✓"; color: root.blue; font.pixelSize: 22; font.weight: Font.Bold }
                                }
                                MouseArea { id: dka; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.disk = dk.modelData }
                            }
                        }
                        Text {
                            visible: root.disks.length === 0
                            text: listDisks.running ? "Looking for disks…" : "No disk big enough was found. Oni Blue needs one of at least 30 GB."
                            color: root.muted; font.family: root.font; font.pixelSize: 16
                        }
                        Item { height: 4 }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16
                            Toggle { on: root.encrypt; onPicked: root.encrypt = !root.encrypt }
                            ColumnLayout {
                                spacing: 2
                                Text { text: "Encrypt the disk"; color: root.cream; font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold }
                                Text { text: "Recommended. Your password unlocks it each time the computer starts, so a lost laptop keeps your files private."; color: root.muted; font.family: root.font; font.pixelSize: 14; wrapMode: Text.WordWrap; Layout.maximumWidth: 600 }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                // 2 — Confirm
                Page {
                    pages: [2]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 18
                        Item { Layout.fillHeight: true }
                        Text { text: "⚠"; color: root.warn; font.pixelSize: 56; Layout.alignment: Qt.AlignHCenter }
                        Title { text: "Erase " + (root.disk ? root.disk.model : "") + "?"; Layout.alignment: Qt.AlignHCenter }
                        Sub {
                            Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560
                            text: "Everything on this " + (root.disk ? root.human(root.disk.size) : "") + " disk will be erased, including Windows or any other system on it. This can't be undone, so copy anything you want to keep first."
                        }
                        Sub {
                            Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter
                            text: root.encrypt ? "Your files will be encrypted. Only your password, which you choose next, can unlock them." : "The disk won't be encrypted, so anyone who has it can read your files."
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                // 3 — Account
                Page {
                    pages: [3]
                    wide: true
                    RowLayout {
                        anchors.fill: parent
                        spacing: 32
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 14
                            Title { text: "Make your account" }
                            Sub { text: "You're in charge of this computer: you can install apps and change any setting." + (root.encrypt ? " Your password also unlocks the disk each time it starts." : "") }
                            Item { height: 2 }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 16
                                Labeled {
                                    Layout.fillWidth: true
                                    label: "Your name"
                                    hint: "Shown on the login and lock screens."
                                    Field {
                                        id: nameField
                                        Layout.fillWidth: true
                                        placeholder: "Ada Lovelace"
                                        onEdited: t => {
                                            root.fullName = t
                                            if (!root.userNameEdited) root.userName = root.slug(t.split(" ")[0] || "")
                                        }
                                        onAccepted: root.accountOk ? root.accountNext() : focusNext()
                                    }
                                }
                                Labeled {
                                    Layout.fillWidth: true
                                    label: "Username"
                                    hint: root.userName !== "" && !root.userOk ? "Use small letters, numbers, - or _, and start with a letter." : "A short name for your home folder and the terminal."
                                    hintWarn: root.userName !== "" && !root.userOk
                                    Field {
                                        Layout.fillWidth: true
                                        text: root.userName
                                        placeholder: "ada"
                                        mono: true
                                        bad: root.userName !== "" && !root.userOk
                                        onEdited: t => { root.userName = t; root.userNameEdited = true }
                                        onAccepted: root.accountOk ? root.accountNext() : focusNext()
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 16
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    spacing: 6
                                    Label { text: "Password" }
                                    Field {
                                        Layout.fillWidth: true; secret: true; placeholder: "Choose a password"
                                        revealed: root.showPassword; sharedReveal: true
                                        onRevealClicked: root.showPassword = !root.showPassword
                                        onEdited: t => root.password = t
                                        onAccepted: root.accountOk ? root.accountNext() : focusNext()
                                    }
                                    // Strength: a tip, never a rule
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 4
                                        Repeater {
                                            model: 4
                                            Rectangle {
                                                required property int index
                                                Layout.fillWidth: true
                                                height: 4; radius: 2
                                                color: index < root.pwLevel ? (root.pwLevel <= 1 ? root.warn : root.pwLevel === 2 ? Qt.lighter(root.warn, 1.15) : root.blue) : root.line
                                                Behavior on color { ColorAnimation { duration: 160 } }
                                            }
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        font.family: root.font; font.pixelSize: 13
                                        color: root.pwLevel === 0 ? root.dim : root.muted
                                        text: (["Any password works. A few words with spaces are easy to remember and hard to guess.",
                                                "Easy to guess. A longer one, or a few words, is safer.",
                                                "Fair. A few more letters or another word make it stronger.",
                                                "Good password.",
                                                "Strong password."][root.pwLevel]) + (root.pwLevel > 0 ? " Just a tip: any password works." : "")
                                    }
                                }
                                Labeled {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.alignment: Qt.AlignTop
                                    label: "Type it again"
                                    hint: root.password2 === "" ? "To make sure there's no typo." : (root.password2 === root.password ? "✓ They match." : "They don't match yet.")
                                    hintWarn: root.password2 !== "" && root.password2 !== root.password
                                    Field {
                                        Layout.fillWidth: true; secret: true; placeholder: "Same password"
                                        revealed: root.showPassword; sharedReveal: true
                                        onRevealClicked: root.showPassword = !root.showPassword
                                        bad: root.password2 !== "" && root.password2 !== root.password
                                        onEdited: t => root.password2 = t
                                        onAccepted: root.accountOk ? root.accountNext() : focusNext()
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 16
                                Labeled {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    label: "Computer name"
                                    hint: root.hostOk ? "How other devices on your network see it. Change it if you like." : "Use only letters, numbers and -."
                                    hintWarn: !root.hostOk
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Field {
                                            Layout.fillWidth: true
                                            text: root.hostName
                                            mono: true
                                            bad: !root.hostOk
                                            placeholder: "oni-blue"
                                            onEdited: t => root.hostName = t.replace(/[^A-Za-z0-9-]/g, "-")
                                            onAccepted: root.accountOk ? root.accountNext() : focusNext()
                                        }
                                        Chip { tabStop: false; text: "🎲  Shuffle"; onPicked: root.newHostName() }
                                    }
                                }
                                Labeled {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    label: "Time zone"
                                    hint: "Pick the one whose clock matches yours."
                                    Rectangle {
                                        id: tzButton
                                        Layout.fillWidth: true
                                        implicitHeight: 46; radius: 12
                                        color: tzba.containsMouse ? root.panel2 : root.panel
                                        border.color: root.tzOpen || activeFocus ? root.blue : root.line; border.width: 2
                                        activeFocusOnTab: true
                                        Keys.onReturnPressed: root.tzOpen = true
                                        Keys.onSpacePressed: root.tzOpen = true
                                        Keys.onDownPressed: root.tzOpen = true
                                        RowLayout {
                                            anchors { fill: parent; leftMargin: 14; rightMargin: 12 }
                                            spacing: 8
                                            Text { text: "🌐"; font.pixelSize: 15 }
                                            Text {
                                                Layout.fillWidth: true
                                                text: root.zoneName(root.timezone)
                                                elide: Text.ElideRight
                                                color: root.cream; font.family: root.font; font.pixelSize: 15
                                            }
                                            Text { text: root.zoneTime(root.timezone); color: root.blue; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                                            Text { text: root.tzOpen ? "▴" : "▾"; color: root.muted; font.pixelSize: 14 }
                                        }
                                        MouseArea { id: tzba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.tzOpen = !root.tzOpen }
                                    }
                                }
                            }
                            PrivacyNote { Layout.topMargin: 6; text: "Other devices on your network (Wi-Fi at home, work or a café) see your computer name. Oni Blue picks a random one, so it doesn't include your name unless you type it in." }
                            Item { Layout.fillHeight: true }
                        }

                        // Preview: what the choices look like on the finished computer
                        Rectangle {
                            Layout.preferredWidth: 320
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 4
                            implicitHeight: pv.implicitHeight + 44
                            radius: 20
                            color: root.panel
                            border.color: root.line
                            ColumnLayout {
                                id: pv
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 22 }
                                spacing: 10
                                Cap { text: "How it will look" ; color: root.blue }
                                Cap { text: "Login screen" }
                                RowLayout {
                                    spacing: 14
                                    Rectangle {
                                        width: 52; height: 52; radius: 26
                                        gradient: Gradient {
                                            GradientStop { position: 0; color: root.blue }
                                            GradientStop { position: 1; color: "#2B5FD0" }
                                        }
                                        Text { anchors.centerIn: parent; text: root.initials(root.fullName); color: root.cream; font.family: root.font; font.pixelSize: 19; font.weight: Font.Bold }
                                    }
                                    ColumnLayout {
                                        spacing: 4
                                        Text {
                                            Layout.maximumWidth: 200; elide: Text.ElideRight
                                            text: root.fullName.trim() || "Your name"
                                            color: root.fullName.trim() ? root.cream : root.dim
                                            font.family: root.font; font.pixelSize: 17; font.weight: Font.DemiBold
                                        }
                                        Rectangle {
                                            width: 150; height: 26; radius: 13
                                            color: root.night; border.color: root.line
                                            Text { anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 12 } text: "•".repeat(Math.min(12, root.password.length)) || "Password"; color: root.password ? root.cream : root.dim; font.family: root.font; font.pixelSize: 12 }
                                        }
                                    }
                                }
                                Item { height: 2 }
                                Cap { text: "Text console" }
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: con.implicitHeight + 22
                                    radius: 10
                                    color: "#070B16"; border.color: root.line
                                    Column {
                                        id: con
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 11; leftMargin: 13 }
                                        spacing: 3
                                        Text { width: parent.width; elide: Text.ElideRight; text: "Oni Blue 45"; color: root.dim; font.family: root.mono; font.pixelSize: 12 }
                                        Text {
                                            width: parent.width; elide: Text.ElideRight; textFormat: Text.StyledText
                                            text: "<font color='#A9B0C2'>" + (root.hostName || "oni-blue") + " login:</font> " + (root.userName || "you")
                                            color: root.cream; font.family: root.mono; font.pixelSize: 12
                                        }
                                        Text { text: "Password:"; color: root.muted; font.family: root.mono; font.pixelSize: 12 }
                                    }
                                }
                                Item { height: 2 }
                                Cap { text: "Your files" }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "/home/" + (root.userName || "you"); color: root.cream; font.family: root.mono; font.pixelSize: 13 }
                                Item { height: 2 }
                                Cap { text: "Clock" }
                                Text {
                                    Layout.fillWidth: true; elide: Text.ElideRight
                                    text: (root.zoneTime(root.timezone) || "—") + "  ·  " + root.zoneName(root.timezone)
                                    color: root.cream; font.family: root.font; font.pixelSize: 14
                                }
                            }
                        }
                    }
                }

                // 7 — Wallpapers: all picked; leave out a look, a style or single pictures
                Page {
                    pages: [7]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Title { text: "Pick extra wallpapers" }
                        Sub {
                            text: "Oni Blue's own wallpapers always come along, and all of these extras are picked too. Leave out any you don't want: the dark or light ones, a whole style, or one at a time. "
                                + "Dark ones show in dark mode, light ones in light mode and the colorful ones (◐) in both, with a new one every 15 minutes. "
                                + "They go in your Pictures → Wallpapers folder, yours to keep or delete. Updates never add more."
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Chip {
                                id: wallAll
                                readonly property var c: root.wallCount(w => true)
                                text: "All  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                onPicked: root.toggleWalls(w => true)
                            }
                            Chip {
                                readonly property var c: root.wallCount(w => w.tone === "dark")
                                text: "☾  Dark  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                onPicked: root.toggleWalls(w => w.tone === "dark")
                            }
                            Chip {
                                readonly property var c: root.wallCount(w => w.tone === "light")
                                text: "☀  Light  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                onPicked: root.toggleWalls(w => w.tone === "light")
                            }
                            Chip {
                                // Colorful ones that suit both modes: they show up in dark and in light.
                                readonly property var c: root.wallCount(w => w.tone === "any")
                                visible: c[1] > 0
                                text: "◐  Any  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                onPicked: root.toggleWalls(w => w.tone === "any")
                            }
                            Rectangle { width: 1; height: 36; color: root.line }
                            Repeater {
                                model: root.wallStyles
                                Chip {
                                    required property string modelData
                                    readonly property var c: root.wallCount(w => w.style === modelData)
                                    text: modelData + "  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                    onPicked: root.toggleWalls(w => w.style === modelData)
                                }
                            }
                        }
                        Text {
                            text: root.extrasKept.length + " of " + root.wallChoices.length + " picked · "
                                + Math.round(root.extrasKept.reduce((a, w) => a + w.bytes, 0) / 1e6) + " MB"
                            color: root.muted; font.family: root.font; font.pixelSize: 14
                        }
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            Flickable {
                                id: wallFlick
                                anchors.fill: parent
                                contentHeight: wallCol.implicitHeight + 8
                                boundsBehavior: Flickable.StopAtBounds
                                Column {
                                    id: wallCol
                                    width: wallFlick.width - 14
                                    spacing: 6
                                    Repeater {
                                        model: root.wallStyles
                                        Column {
                                            id: sec
                                            required property string modelData
                                            width: wallCol.width
                                            spacing: 8
                                            Cap { text: sec.modelData; topPadding: 8 }
                                            Flow {
                                                width: sec.width
                                                spacing: 10
                                                Repeater {
                                                    model: root.wallChoices.filter(w => w.style === sec.modelData)
                                                    Rectangle {
                                                        id: wt
                                                        required property var modelData
                                                        readonly property bool on: !root.wallsOff[modelData.id]
                                                        function toggle() {
                                                            const o = Object.assign({}, root.wallsOff)
                                                            if (o[modelData.id]) delete o[modelData.id]; else o[modelData.id] = true
                                                            root.wallsOff = o
                                                        }
                                                        width: 156; height: 98; radius: 10
                                                        color: root.panel
                                                        border.color: activeFocus ? root.cream : (on ? root.blue : root.line); border.width: activeFocus || on ? 2 : 1
                                                        activeFocusOnTab: true
                                                        Keys.onReturnPressed: toggle()
                                                        Keys.onSpacePressed: toggle()
                                                        // Keep the focused picture in view while tabbing
                                                        onActiveFocusChanged: if (activeFocus) {
                                                            const y = mapToItem(wallCol, 0, 0).y
                                                            if (y < wallFlick.contentY) wallFlick.contentY = Math.max(0, y - 30)
                                                            else if (y + height > wallFlick.contentY + wallFlick.height)
                                                                wallFlick.contentY = y + height - wallFlick.height + 12
                                                        }
                                                        scale: wma.pressed ? 0.96 : 1
                                                        Behavior on scale { NumberAnimation { duration: 90 } }
                                                        Image {
                                                            anchors { fill: parent; margins: 4 }
                                                            source: "file://" + wt.modelData.thumb
                                                            fillMode: Image.PreserveAspectCrop
                                                            asynchronous: true
                                                            opacity: wt.on ? 1 : 0.25
                                                            Behavior on opacity { NumberAnimation { duration: 140 } }
                                                        }
                                                        Rectangle {
                                                            visible: wt.on
                                                            anchors { right: parent.right; top: parent.top; margins: 8 }
                                                            width: 20; height: 20; radius: 10
                                                            color: root.blue
                                                            Text { anchors.centerIn: parent; text: "✓"; color: root.night; font.pixelSize: 12; font.weight: Font.Bold }
                                                        }
                                                        Rectangle {
                                                            anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
                                                            width: 22; height: 20; radius: 10
                                                            color: Qt.rgba(0.04, 0.06, 0.13, 0.75)
                                                            Text { anchors.centerIn: parent; text: wt.modelData.tone === "dark" ? "☾" : wt.modelData.tone === "any" ? "◐" : "☀"; color: root.cream; font.pixelSize: 12 }
                                                        }
                                                        MouseArea { id: wma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wt.toggle() }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            // Scroll position
                            Rectangle {
                                visible: wallFlick.contentHeight > wallFlick.height
                                anchors.right: parent.right
                                width: 4; radius: 2
                                color: root.line
                                y: wallFlick.visibleArea.yPosition * wallFlick.height
                                height: wallFlick.visibleArea.heightRatio * wallFlick.height
                            }
                        }
                    }
                }

                // 8 — Privacy: weather and location (no default), and what this PC shares (all off)
                Page {
                    pages: [8]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 14
                        Title { text: "Your privacy" }
                        Sub { text: "Choose how the weather finds you. Anything that shares data stays off unless you switch it on. Everything in setup that touches your privacy is listed here. Change your mind any time: type ujust privacy in a terminal." }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 28
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 3
                                Layout.alignment: Qt.AlignTop
                                spacing: 14
                                Labeled {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 4
                                    label: "Weather on the bar"
                                    hint: root.weather === "location" ? "The forecast follows you when you travel. Your location comes from nearby Wi-Fi networks or your internet address, looked up at BeaconDB. Open-Meteo sends the forecast and OpenStreetMap the place name."
                                    : root.weather === "city" ? "Only your city's name is sent, to Open-Meteo, for its forecast."
                                    : root.weather === "off" ? "No weather. You can turn it on later in Settings → Weather."
                                    : "Your choice. You can change it later in Settings → Weather."
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Chip { id: wLoc; text: "📍  Use my location"; on: root.weather === "location"; onPicked: root.weather = "location" }
                                        Chip { text: "🏙  Type a city"; on: root.weather === "city"; onPicked: { root.weather = "city"; cityField.focusIt() } }
                                        Chip { text: "No weather"; on: root.weather === "off"; onPicked: root.weather = "off" }
                                        Field {
                                            id: cityField
                                            visible: root.weather === "city"
                                            Layout.fillWidth: true
                                            text: root.weatherCity
                                            placeholder: "Your city"
                                            onEdited: t => root.weatherCity = t
                                            onAccepted: focusNext()
                                        }
                                        Item { visible: root.weather !== "city"; Layout.fillWidth: true; implicitHeight: 46 }
                                    }
                                }
                                Label { text: "Sharing"; Layout.topMargin: 6 }
                                ShareRow {
                                    title: "Help Fedora count its users"
                                    text: "Once a week, this computer tells Fedora it's in use, with its Fedora version and roughly how long it's been installed. No name or ID is sent. Fedora sees your internet address, as any website does."
                                    on: root.shareCountme; onPicked: root.shareCountme = !root.shareCountme
                                }
                                ShareRow {
                                    title: "Homebrew analytics"
                                    text: "When you install a terminal app with Homebrew, it tells Homebrew which app, and your system's version. No name or ID. It helps Homebrew decide what to support."
                                    on: root.shareBrew; onPicked: root.shareBrew = !root.shareBrew
                                }
                                ShareRow {
                                    title: "Check for Wi-Fi sign-in pages"
                                    text: "Every 5 minutes, this computer asks fedoraproject.org if the internet works, so it notices when hotel or café Wi‑Fi wants you to sign in. Without it, just open any website to sign in."
                                    on: root.netCheck; onPicked: root.netCheck = !root.netCheck
                                }
                                Item { Layout.fillHeight: true }
                            }
                            // Privacy choices from the other screens, each with a way back to it
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 2
                                Layout.alignment: Qt.AlignTop
                                spacing: 10
                                Label { text: "Also in setup"; Layout.topMargin: 4 }
                                Repeater {
                                    model: root.privacyElsewhere
                                    Rectangle {
                                        id: pe
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: pel.implicitHeight + 24
                                        radius: 14
                                        color: Qt.rgba(0.31, 0.55, 0.96, 0.06)
                                        border.color: Qt.rgba(0.31, 0.55, 0.96, 0.45)
                                        ColumnLayout {
                                            id: pel
                                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 12 }
                                            spacing: 6
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 10
                                                PrivacyTag {}
                                                Label { text: pe.modelData.what; Layout.fillWidth: true; elide: Text.ElideRight }
                                                Chip { visible: pe.modelData.page >= 0; text: "Change"; onPicked: root.page = pe.modelData.page }
                                            }
                                            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: pe.modelData.picked; color: root.cream; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                                            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: pe.modelData.note; color: root.muted; font.family: root.font; font.pixelSize: 12 }
                                        }
                                    }
                                }
                                Item { Layout.fillHeight: true }
                            }
                        }
                    }
                }

                // 9 — Internet: optional. A cable just works; join Wi-Fi here, or skip
                Page {
                    pages: [9]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 14
                        Title { text: "Connect to the internet" }
                        Sub { text: "Optional, but handy: once you're online, you can pick your browser in a moment. No internet here? Skip this step. Your apps come with the installer, and your browser downloads the first time you connect." }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 64; radius: 14
                            color: root.panel
                            border.color: root.online ? root.blue : root.line
                            RowLayout {
                                anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
                                spacing: 14
                                Rectangle { width: 12; height: 12; radius: 6; color: root.online ? root.blue : root.dim }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Label { text: root.cable ? "Connected by cable" : root.wifiNow !== "" ? "Connected to " + root.wifiNow : "Not connected" }
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        text: root.online ? (root.cable ? "You're online. Nothing to set up here." : "You're online. Oni Blue remembers this Wi-Fi, so you'll be connected after you install too.")
                                            : root.hasWifi ? "Plug in a cable, or pick a Wi-Fi network below."
                                            : "This computer has no Wi-Fi. Plug in a network cable, or skip this step."
                                        color: root.muted; font.family: root.font; font.pixelSize: 13
                                    }
                                }
                            }
                        }
                        RowLayout {
                            visible: root.hasWifi
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            Label { text: "Wi-Fi networks" }
                            Item { Layout.fillWidth: true }
                            Chip {
                                text: wifiScan.running ? "Looking…" : "↻  Look again"
                                onPicked: if (!wifiScan.running) { wifiScan.rescan = true; wifiScan.running = true }
                            }
                        }
                        Item {
                            visible: root.hasWifi
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: wifiCol.implicitHeight // the password goes right below it
                            Layout.maximumHeight: wifiCol.implicitHeight
                            clip: true
                            Flickable {
                                id: wifiFlick
                                anchors.fill: parent
                                contentHeight: wifiCol.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds
                                Column {
                                    id: wifiCol
                                    width: wifiFlick.width
                                    spacing: 6
                                    Text {
                                        visible: root.wifiList.length === 0
                                        text: wifiScan.running ? "Looking for networks…" : "No networks found yet. Move closer to your router, or look again."
                                        color: root.muted; font.family: root.font; font.pixelSize: 14
                                    }
                                    Repeater {
                                        model: root.wifiList
                                        Rectangle {
                                            id: wr
                                            required property var modelData
                                            required property int index
                                            readonly property bool picked: root.wifiPick === modelData.ssid
                                            function choose() {
                                                if (modelData.on) return
                                                root.wifiErr = ""
                                                if (modelData.secure) { root.wifiPick = modelData.ssid; wifiPassField.text = ""; wifiPassField.focusIt() }
                                                else { root.wifiPick = modelData.ssid; root.joinWifi(modelData.ssid, "") }
                                            }
                                            width: wifiCol.width
                                            height: 50; radius: 12
                                            color: picked || modelData.on ? Qt.rgba(0.31, 0.55, 0.96, 0.14) : (wra.containsMouse ? root.panel2 : root.panel)
                                            border.color: activeFocus ? root.cream : (picked || modelData.on ? root.blue : root.line)
                                            border.width: activeFocus ? 2 : 1
                                            activeFocusOnTab: true
                                            Keys.onReturnPressed: choose()
                                            Keys.onSpacePressed: choose()
                                            RowLayout {
                                                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                                                spacing: 14
                                                // Signal: four bars
                                                Row {
                                                    spacing: 2
                                                    Layout.alignment: Qt.AlignVCenter
                                                    Repeater {
                                                        model: 4
                                                        Rectangle {
                                                            required property int index
                                                            width: 4; height: 5 + index * 4; radius: 1
                                                            anchors.bottom: parent.bottom
                                                            color: wr.modelData.signal > index * 25 ? root.blue : root.line
                                                        }
                                                    }
                                                }
                                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: wr.modelData.ssid; color: root.cream; font.family: root.font; font.pixelSize: 15 }
                                                Text {
                                                    visible: text !== ""
                                                    text: wr.modelData.on ? "Connected" : (root.wifiBusy && wr.picked ? "Joining…" : "")
                                                    color: root.blue; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold
                                                }
                                                // Same place on every row: a lock for a network with a password
                                                Item {
                                                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                                                    Text { anchors.centerIn: parent; visible: wr.modelData.secure; text: "🔒"; font.pixelSize: 13 }
                                                }
                                            }
                                            MouseArea { id: wra; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wr.choose() }
                                        }
                                    }
                                }
                            }
                        }
                        // The password for the picked network
                        RowLayout {
                            visible: root.hasWifi && root.wifiPick !== "" && root.wifiPick !== root.wifiNow
                                     && root.wifiList.some(w => w.ssid === root.wifiPick && w.secure)
                            Layout.fillWidth: true
                            spacing: 10
                            Field {
                                id: wifiPassField
                                Layout.fillWidth: true
                                secret: true
                                placeholder: "Password for " + root.wifiPick
                                onAccepted: if (text !== "") root.joinWifi(root.wifiPick, text)
                            }
                            Btn {
                                text: root.wifiBusy ? "Joining…" : "Join"
                                enabled: !root.wifiBusy && wifiPassField.text !== ""
                                onPicked: root.joinWifi(root.wifiPick, wifiPassField.text)
                            }
                        }
                        Text {
                            visible: root.wifiErr !== ""
                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                            text: root.wifiErr
                            color: root.warn; font.family: root.font; font.pixelSize: 14
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                // 10 — Browser: shown only with internet; first login installs the picks
                Page {
                    pages: [10]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Title { text: "Pick your browser" }
                        Sub { text: "Pick as many as you like, or none. They download the first time you start Oni Blue and keep themselves up to date. Add or remove them later in Bazaar, the app store. Helium and Thorium aren't in Bazaar: their cards say how to remove them." }
                        PrivacyNote { text: "Browsers can report to their maker and sync with your account. Each one has its own privacy settings, which you manage in the browser. Oni Blue never changes them." }
                        Text {
                            text: root.browsers.length === 0 ? "None picked: you'll install your own later"
                                : root.browsers.length + " picked: " + root.browsers.map(id => root.browserName(id)).join(", ")
                            color: root.muted; font.family: root.font; font.pixelSize: 14
                        }
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            Flickable {
                                id: browserFlick
                                anchors.fill: parent
                                contentHeight: browserCol.implicitHeight + 8
                                boundsBehavior: Flickable.StopAtBounds
                                Column {
                                id: browserCol
                                width: browserFlick.width - 14
                                spacing: 12
                                // The browser picker: why several browsers and profiles are easy here
                                Rectangle {
                                    width: browserCol.width
                                    height: Math.max(pkText.implicitHeight, pkDemo.implicitHeight) + 28
                                    radius: 14
                                    color: Qt.rgba(0.31, 0.55, 0.96, 0.08)
                                    border.color: Qt.rgba(0.31, 0.55, 0.96, 0.45)
                                    RowLayout {
                                        anchors { fill: parent; margins: 14; leftMargin: 18; rightMargin: 18 }
                                        spacing: 20
                                        ColumnLayout {
                                            id: pkText
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Cap { text: "Built in: the browser picker"; color: root.blue }
                                            Label { text: "Every link lands in the right profile"; font.pixelSize: 17 }
                                            Text {
                                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                                text: "Work, personal, school: click a link anywhere (chat, email, a PDF) and the picker slides up with a card "
                                                    + "for every profile in every browser you have, each with its own name, color and photo. One click or a number key, "
                                                    + "and the link opens where it belongs. Press R and a site always opens in the same profile. "
                                                    + "Super+B summons it any time. Works with every browser here, so picking several is easy."
                                                color: root.muted; font.family: root.font; font.pixelSize: 13; lineHeight: 1.1
                                            }
                                        }
                                        // A tiny picker: the picked browsers, each with a profile or two
                                        Row {
                                            id: pkDemo
                                            spacing: 8
                                            Layout.alignment: Qt.AlignVCenter
                                            readonly property var cards: {
                                                const ids = root.browsers.length > 0 ? root.browsers : ["helium"]
                                                const by = {}
                                                for (const b of root.browserList) by[b.id] = b
                                                const names = ["Personal", "Work", "School"], colors = ["#7FA8FF", "#5ED3B5", "#F2C25B"]
                                                const out = []
                                                for (let i = 0; out.length < 3 && i < 6; i++) {
                                                    const b = by[ids[i % ids.length]]
                                                    if (!b) break
                                                    const k = Math.floor(i / ids.length)
                                                    if (ids.length >= 3 && k > 0) break
                                                    out.push({ icon: b.icon || "", letter: b.name[0], color: b.color || root.blue, profile: names[k], pc: colors[k] })
                                                }
                                                return out
                                            }
                                            Repeater {
                                                model: pkDemo.cards
                                                Rectangle {
                                                    required property var modelData
                                                    width: 76; height: 84; radius: 12
                                                    color: root.panel; border.color: root.line
                                                    Column {
                                                        anchors.centerIn: parent
                                                        spacing: 6
                                                        Item {
                                                            width: 36; height: 36
                                                            anchors.horizontalCenter: parent.horizontalCenter
                                                            Rectangle {
                                                                anchors.fill: parent; radius: 18; color: modelData.pc
                                                                Text { anchors.centerIn: parent; text: modelData.profile[0]; color: root.night; font.family: root.font; font.pixelSize: 15; font.weight: Font.Bold }
                                                            }
                                                            Image {
                                                                width: 18; height: 18
                                                                anchors { right: parent.right; bottom: parent.bottom; rightMargin: -4; bottomMargin: -4 }
                                                                source: modelData.icon; sourceSize.width: 36; sourceSize.height: 36
                                                                asynchronous: true; smooth: true; mipmap: true
                                                            }
                                                        }
                                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.profile; color: root.cream; font.family: root.font; font.pixelSize: 12 }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                Grid {
                                    id: browserGrid
                                    width: browserCol.width
                                    columns: 2
                                    spacing: 10
                                    Repeater {
                                        model: root.browserList.concat([{ id: "", name: "I'll install my own later", maker: "", engine: "",
                                            text: "No browser for now. Get one any time from Bazaar, the app store, or from the browser's own website.",
                                            source: "Until then, clicking a link tells you how to get one" }])
                                        Rectangle {
                                            id: bc
                                            required property var modelData
                                            readonly property bool none: modelData.id === ""
                                            readonly property bool on: none ? root.browsers.length === 0 : root.browsers.indexOf(modelData.id) >= 0
                                            function toggle() { if (none) root.browsers = []; else root.toggleBrowser(modelData.id) }
                                            width: (browserGrid.width - browserGrid.spacing) / 2
                                            height: Math.max(bcl.implicitHeight + 28, 150)
                                            radius: 14
                                            color: on ? Qt.rgba(0.31, 0.55, 0.96, 0.12) : (bcm.containsMouse ? root.panel2 : root.panel)
                                            border.color: activeFocus ? root.cream : (on ? root.blue : root.line)
                                            border.width: activeFocus || on ? 2 : 1
                                            activeFocusOnTab: true
                                            Keys.onReturnPressed: toggle()
                                            Keys.onSpacePressed: toggle()
                                            onActiveFocusChanged: if (activeFocus) {
                                                const y = mapToItem(browserCol, 0, 0).y
                                                if (y < browserFlick.contentY) browserFlick.contentY = Math.max(0, y - 10)
                                                else if (y + height > browserFlick.contentY + browserFlick.height)
                                                    browserFlick.contentY = y + height - browserFlick.height + 10
                                            }
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            MouseArea { id: bcm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bc.toggle() }
                                            ColumnLayout {
                                                id: bcl
                                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14; leftMargin: 16 }
                                                spacing: 5
                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 10
                                                    // The browser's own icon, as it publishes it (Flathub's listing, or its
                                                    // code repository); its letter until that loads, or without internet
                                                    Item {
                                                        width: 34; height: 34
                                                        Rectangle {
                                                            anchors.centerIn: parent
                                                            visible: bcIcon.status !== Image.Ready
                                                            width: 30; height: 30; radius: 15
                                                            color: bc.none ? root.line : (bc.modelData.color || root.blue)
                                                            Text {
                                                                anchors.centerIn: parent
                                                                text: bc.none ? "…" : bc.modelData.name[0]
                                                                color: "white"; font.family: root.font; font.pixelSize: 15; font.weight: Font.Bold
                                                            }
                                                        }
                                                        Image {
                                                            id: bcIcon
                                                            anchors.fill: parent
                                                            source: bc.modelData.icon || ""
                                                            sourceSize.width: 68; sourceSize.height: 68
                                                            fillMode: Image.PreserveAspectFit
                                                            smooth: true; mipmap: true
                                                            asynchronous: true
                                                            visible: status === Image.Ready
                                                        }
                                                    }
                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 0
                                                        Label { text: bc.modelData.name; Layout.fillWidth: true; elide: Text.ElideRight }
                                                        Text {
                                                            visible: !bc.none
                                                            text: bc.modelData.maker + "  ·  " + bc.modelData.engine + " engine"
                                                            color: root.dim; font.family: root.font; font.pixelSize: 12
                                                        }
                                                    }
                                                    Rectangle {
                                                        visible: !!bc.modelData.pick
                                                        implicitWidth: pickT.implicitWidth + 16; implicitHeight: 22; radius: 11
                                                        color: "transparent"; border.color: root.blue
                                                        Text { id: pickT; anchors.centerIn: parent; text: "Oni Blue's pick"; color: root.blue; font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                                                    }
                                                    Rectangle {
                                                        width: 22; height: 22; radius: bc.none ? 11 : 6
                                                        color: bc.on ? root.blue : "transparent"
                                                        border.color: bc.on ? root.blue : root.line; border.width: 2
                                                        Text { visible: bc.on; anchors.centerIn: parent; text: "✓"; color: root.night; font.pixelSize: 12; font.weight: Font.Bold }
                                                    }
                                                }
                                                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: bc.modelData.text; color: root.muted; font.family: root.font; font.pixelSize: 13; lineHeight: 1.1 }
                                                Text {
                                                    visible: !!bc.modelData.warn
                                                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                                                    text: "⚠  " + (bc.modelData.warn || "")
                                                    color: root.warn; font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold
                                                }
                                                // How Bazaar rates it, as Bazaar shows it (scripts/check-browsers.py saves it)
                                                Text {
                                                    visible: !!bc.modelData.bazaar
                                                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                                                    text: "Bazaar says " + (bc.modelData.bazaar || "") + (bc.modelData.verified ? ", verified" : ", not verified")
                                                        + (bc.modelData.bazaarWhy ? ": " + bc.modelData.bazaarWhy : "") + "."
                                                    color: bc.modelData.bazaar === "High Risk" ? root.warn : root.muted
                                                    font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold
                                                }
                                                // Not from Flathub, so Bazaar can't remove it: say how, where it's easy to see
                                                Rectangle {
                                                    visible: !!bc.modelData.remove
                                                    Layout.fillWidth: true
                                                    implicitHeight: rmT.implicitHeight + 12
                                                    radius: 8
                                                    color: Qt.rgba(0.31, 0.55, 0.96, 0.10)
                                                    border.color: Qt.rgba(0.31, 0.55, 0.96, 0.55)
                                                    Text {
                                                        id: rmT
                                                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
                                                        wrapMode: Text.WordWrap
                                                        text: "Not in Bazaar. To remove it, type " + (bc.modelData.remove || "") + " in a terminal."
                                                        color: root.cream; font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold
                                                    }
                                                }
                                                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: bc.modelData.source; color: root.dim; font.family: root.font; font.pixelSize: 11 }
                                            }
                                        }
                                    }
                                }
                                }
                            }
                            Rectangle {
                                visible: browserFlick.contentHeight > browserFlick.height
                                anchors.right: parent.right
                                width: 4; radius: 2
                                color: root.line
                                y: browserFlick.visibleArea.yPosition * browserFlick.height
                                height: browserFlick.visibleArea.heightRatio * browserFlick.height
                            }
                        }
                    }
                }

                // 11 — Android apps: only with internet, after Browser. "Not now" to start with;
                // first boot downloads Android only if asked (oni-android-setup.service)
                Page {
                    pages: [11]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Title { text: "Android apps?" }
                        Sub { text: "Run Android apps in their own windows, next to your other apps. If you want them, Android downloads after you first start Oni Blue (about 1 GB), and a notice says when it's ready. It uses no memory until you open an Android app. Change your mind any time: type ujust setup-android in a terminal." }
                        RowLayout {
                            id: andRow
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 10
                            Repeater {
                                model: root.androidChoices
                                Rectangle {
                                    id: ac
                                    required property var modelData
                                    readonly property bool on: root.android === modelData.id
                                    function choose() { root.android = modelData.id }
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.alignment: Qt.AlignTop
                                    implicitHeight: acl.implicitHeight + 28
                                    radius: 14
                                    color: on ? Qt.rgba(0.31, 0.55, 0.96, 0.12) : (acm.containsMouse ? root.panel2 : root.panel)
                                    border.color: activeFocus ? root.cream : (on ? root.blue : root.line)
                                    border.width: activeFocus || on ? 2 : 1
                                    activeFocusOnTab: true
                                    Keys.onReturnPressed: choose()
                                    Keys.onSpacePressed: choose()
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    MouseArea { id: acm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ac.choose() }
                                    ColumnLayout {
                                        id: acl
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14; leftMargin: 16 }
                                        spacing: 6
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 10
                                            Label { text: ac.modelData.name; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                            Rectangle {
                                                visible: ac.modelData.tag !== ""
                                                implicitWidth: acTag.implicitWidth + 16; implicitHeight: 22; radius: 11
                                                color: "transparent"; border.color: root.blue
                                                Text { id: acTag; anchors.centerIn: parent; text: ac.modelData.tag; color: root.blue; font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                                            }
                                            Rectangle {
                                                width: 22; height: 22; radius: 11
                                                color: ac.on ? root.blue : "transparent"
                                                border.color: ac.on ? root.blue : root.line; border.width: 2
                                                Text { visible: ac.on; anchors.centerIn: parent; text: "✓"; color: root.night; font.pixelSize: 12; font.weight: Font.Bold }
                                            }
                                        }
                                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: ac.modelData.text; color: root.muted; font.family: root.font; font.pixelSize: 13; lineHeight: 1.1 }
                                        PrivacyNote { visible: ac.modelData.privacy !== ""; text: ac.modelData.privacy }
                                        Text { visible: ac.modelData.source !== ""; Layout.fillWidth: true; wrapMode: Text.WordWrap; text: ac.modelData.source; color: root.dim; font.family: root.font; font.pixelSize: 11 }
                                    }
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                            text: "Good to know: some apps refuse to run on a PC, such as many banking apps, Netflix in HD and games with strict checks."
                            color: root.dim; font.family: root.font; font.pixelSize: 13
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                // 12 — Apps: what comes on this stick (copied while the person types, so it's
                // there with no internet), and the ArtCraft launcher: an extra download, not
                // picked to start with
                Page {
                    pages: [12]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Title { text: "Your apps" }
                        Sub { text: "These come with Oni Blue, right in the installer, so they're ready the first time you start. No internet needed. Once you're online they keep themselves up to date, and Bazaar, the app store, has thousands more." }
                        Flow {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 8
                            Repeater {
                                model: root.stickApps
                                Rectangle {
                                    required property var modelData
                                    implicitWidth: saT.implicitWidth + 22; implicitHeight: 32; radius: 16
                                    color: root.panel; border.color: root.line
                                    Text { id: saT; anchors.centerIn: parent; text: parent.modelData; color: root.cream; font.family: root.font; font.pixelSize: 13 }
                                }
                            }
                        }
                        Label { text: "Want more?"; Layout.topMargin: 10 }
                        ShareRow {
                            title: "ArtCraft: office, media and design apps"
                            text: "Adds the ArtCraft launcher. Open it to pick the apps you want; each one downloads then and keeps itself up to date. The launcher downloads the first time you're online. Free and open source. Add or remove it later: ujust artcraft on|off."
                            on: root.artcraft; onPicked: root.artcraft = !root.artcraft
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 10; rowSpacing: 8
                            Repeater {
                                model: root.artcraftSuites
                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    implicitHeight: suL.implicitHeight + 18
                                    radius: 12
                                    color: "transparent"; border.color: root.line
                                    ColumnLayout {
                                        id: suL
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9; leftMargin: 14; rightMargin: 14 }
                                        spacing: 2
                                        Text { text: parent.parent.modelData.t; color: root.cream; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: parent.parent.modelData.apps; color: root.muted; font.family: root.font; font.pixelSize: 12 }
                                    }
                                }
                            }
                        }
                        PrivacyNote { text: root.artcraftNote }
                        Text {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                            text: "From ArtCraft (storytold on GitHub), signed by them. Young and still early: the launcher says alpha. Bazaar shows its apps as not from Flathub."
                            color: root.dim; font.family: root.font; font.pixelSize: 11
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                // 4 — Installing, 5 — Done (one screen, so the mark lands where it spun)
                Page {
                    pages: [4, 5]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 10
                        Item { Layout.fillHeight: true }
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 190; Layout.preferredHeight: 190
                            OniMark {
                                id: bigMark
                                anchors.fill: parent
                                mode: root.page === 5 ? "drift" : root.installed ? "finish" : "progress"
                                progress: root.overall
                                onLanded: root.page = 5
                            }
                        }
                        Item { height: 6 }
                        Title {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.page === 5 ? "All set, " + (root.fullName.trim().split(" ")[0] || "friend") + "." : root.installed ? "Done" : "Installing Oni Blue"
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            visible: root.page === 4
                            text: Math.round(root.overall * 100) + "%"
                            color: root.blue; font.family: root.font; font.pixelSize: 20; font.weight: Font.DemiBold
                        }
                        Sub {
                            visible: root.page === 5
                            Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560
                            text: root.hasStick ? "Oni Blue is installed. One last step:"
                                : root.stickDisk === "" ? "Oni Blue is installed."
                                : "Oni Blue is installed. Restart, and take out the drive you installed from when the screen goes dark." + (root.encrypt ? " Then type your password to unlock the disk." : "")
                        }
                        Item { height: 8 }
                        // Done, from a stick: take it out now, and the computer restarts by
                        // itself (oni-install unplug-watch), so when to unplug is never a guess
                        Rectangle {
                            visible: root.page === 5 && root.hasStick
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 560
                            implicitHeight: unplugCol.implicitHeight + 40
                            radius: 18
                            color: root.panel; border.color: root.unplugged ? root.blue : root.line
                            Behavior on border.color { ColorAnimation { duration: 300 } }
                            ColumnLayout {
                                id: unplugCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                                spacing: 8
                                Unplug { Layout.alignment: Qt.AlignHCenter; done: root.unplugged }
                                Text {
                                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                    text: root.unplugged ? "Restarting…" : root.stickUsb ? "Take out the USB stick now" : "Take out the drive you installed from now"
                                    color: root.cream; font.family: root.font; font.pixelSize: 20; font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                    text: root.unplugged ? "Oni Blue starts in a moment." + (root.encrypt ? " Type your password to unlock the disk." : "")
                                        : "Your computer then restarts into Oni Blue by itself." + (root.encrypt ? " Type your password to unlock the disk." : "")
                                    color: root.muted; font.family: root.font; font.pixelSize: 15
                                }
                            }
                        }
                        // The steps, with what each one is doing right now
                        Rectangle {
                            visible: !(root.page === 5 && root.hasStick)
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 560
                            implicitHeight: stepList.implicitHeight + 32
                            radius: 18
                            color: root.panel; border.color: root.line
                            ColumnLayout {
                                id: stepList
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16; leftMargin: 22; rightMargin: 22 }
                                spacing: 9
                                Repeater {
                                    model: root.plan
                                    delegate: RowLayout {
                                        id: srow
                                        required property var modelData
                                        readonly property string st: root.stepState(modelData)
                                        Layout.fillWidth: true
                                        spacing: 12
                                        Item {
                                            Layout.preferredWidth: 22; Layout.preferredHeight: 22
                                            Layout.alignment: Qt.AlignTop
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 20; height: 20; radius: 10
                                                color: srow.st === "done" ? root.blue : "transparent"
                                                border.color: srow.st === "todo" ? root.line : root.blue; border.width: 2
                                                Text { anchors.centerIn: parent; visible: srow.st === "done"; text: "✓"; color: root.night; font.pixelSize: 12; font.weight: Font.Bold }
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    visible: srow.st === "now"
                                                    width: 8; height: 8; radius: 4; color: root.blue
                                                    SequentialAnimation on opacity {
                                                        running: srow.st === "now"; loops: Animation.Infinite
                                                        NumberAnimation { to: 0.25; duration: 700; easing.type: Easing.InOutSine }
                                                        NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                                                    }
                                                }
                                            }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            Text {
                                                text: srow.modelData.t
                                                color: srow.st === "todo" ? root.dim : root.cream
                                                font.family: root.font; font.pixelSize: 15
                                                font.weight: srow.st === "now" ? Font.DemiBold : Font.Normal
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                visible: text !== "" && srow.st !== "todo"
                                                text: root.stepDetail(srow.modelData)
                                                elide: Text.ElideRight
                                                color: srow.st === "now" ? root.muted : root.dim
                                                font.family: root.font; font.pixelSize: 13
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Item { height: 6 }
                        // Install time, centred
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: timeRow.implicitWidth + 32; implicitHeight: 34; radius: 17
                            color: "transparent"; border.color: root.line
                            Row {
                                id: timeRow
                                anchors.centerIn: parent
                                spacing: 8
                                Text { text: root.page === 5 || root.installed ? "Installed in" : "Install time"; color: root.muted; font.family: root.font; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: root.mmss(root.elapsed); color: root.cream; font.family: root.mono; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }
                }

                // 6 — Error: Needs attention
                Page {
                    pages: [6]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 14
                        Item { Layout.fillHeight: true }
                        OniMark {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 110; Layout.preferredHeight: 110
                            built: true
                            mode: "attention"
                        }
                        Title { text: "Something went wrong"; Layout.alignment: Qt.AlignHCenter }
                        Sub { text: "Nothing on your computer was changed except the disk you picked. You can try again, or restart."; Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560 }
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 180
                            radius: 12; color: root.panel; border.color: root.line
                            clip: true
                            Flickable {
                                anchors { fill: parent; margins: 14 }
                                contentHeight: errText.implicitHeight
                                Text {
                                    id: errText
                                    width: parent.width
                                    text: root.errorText || "No details."
                                    color: root.cream; font.family: root.mono; font.pixelSize: 13; wrapMode: Text.WrapAnywhere
                                }
                            }
                        }
                        Sub { text: "If you ask someone for help, share the logs in /run/oni-install (install.log and bootc.log)."; Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter }
                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }

        // Footer: back / next
        RowLayout {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 36 }
            spacing: 12
            Btn {
                visible: root.page === 0
                text: "Try Oni Blue first"
                ghost: true
                // The live session starts without DMS (lighter). Start it and the
                // start-up screen, then step aside once that screen is up.
                onPicked: {
                    Quickshell.execDetached(["systemctl", "--user", "start", "oni-startup-screen.service", "dms.service"])
                    tryQuit.start()
                }
            }
            Btn {
                id: backBtn
                visible: [1, 2, 7, 12, 9, 10, 11, 8].indexOf(root.page) >= 0
                text: "Back"
                ghost: true
                onPicked: root.page = root.page === 1 ? 0 : root.page === 2 ? 1 : root.page === 7 ? 3
                    : root.page === 9 ? (root.wallChoices.length > 0 ? 7 : 3)
                    : root.page === 12 ? 9
                    : root.page === 10 ? 12
                    : root.page === 11 ? (root.askBrowser ? 10 : 12)
                    : root.askAndroid ? 11 : root.askBrowser ? 10 : 12
            }
            CopyBar { visible: [3, 7, 12, 9, 10, 11, 8].indexOf(root.page) >= 0; Layout.fillWidth: true; Layout.maximumWidth: 520 }
            Item { Layout.fillWidth: true }
            Text {
                visible: root.page === 3 && !root.accountOk
                text: root.password2 !== "" && !root.passOk ? "The passwords don't match" : ""
                color: root.warn; font.family: root.font; font.pixelSize: 14
            }
            Btn {
                id: installBtn
                visible: root.page === 0
                text: "Install Oni Blue"
                onPicked: root.page = 1
            }
            Btn {
                id: netNext
                visible: root.page === 9
                text: root.online ? "Next" : "Skip"
                ghost: !root.online
                onPicked: root.page = 12
            }
            Btn {
                id: nextBtn
                visible: root.page === 1
                text: "Next"
                enabled: root.disk !== null
                onPicked: root.page = 2
            }
            Btn {
                visible: root.page === 2
                text: "Erase and install"
                danger: true
                onPicked: root.confirmErase()
            }
            Text {
                visible: root.page === 7 && !root.wallsOk
                text: "Pick at least one wallpaper"
                color: root.warn; font.family: root.font; font.pixelSize: 14
            }
            Text {
                visible: root.page === 8 && !root.weatherOk
                text: root.weather === "city" ? "Type your city for the weather" : "Pick an option for the weather"
                color: root.warn; font.family: root.font; font.pixelSize: 14
            }
            Btn {
                visible: root.page === 3
                text: "Next"
                enabled: root.accountOk
                onPicked: root.accountNext()
            }
            Btn {
                visible: root.page === 7
                text: "Next"
                enabled: root.wallsOk
                onPicked: root.page = 9
            }
            Btn {
                id: appsNext
                visible: root.page === 12
                text: "Next"
                onPicked: root.page = root.askBrowser ? 10 : root.askAndroid ? 11 : 8
            }
            Btn {
                id: browserNext
                visible: root.page === 10
                text: "Next"
                onPicked: root.page = root.askAndroid ? 11 : 8
            }
            Btn {
                id: androidNext
                visible: root.page === 11
                text: "Next"
                onPicked: root.page = 8
            }
            Btn {
                visible: root.page === 8
                text: "Install"
                enabled: root.accountOk && root.wallsOk && root.weatherOk
                onPicked: root.install()
            }
            Btn {
                id: againBtn
                visible: root.page === 6
                text: "Try again"
                ghost: true
                onPicked: root.tryAgain()
            }
            Btn {
                id: restartBtn
                visible: root.page === 5 || root.page === 6
                // With a stick to take out, taking it out restarts; this is for keeping it in
                text: root.page === 5 && root.hasStick ? "Restart now" : "Restart"
                ghost: root.page === 5 && root.hasStick
                onPicked: Quickshell.execDetached(["systemctl", "reboot"])
            }
        }

        // Time zone list: drops down from the time zone button
        MouseArea {
            anchors.fill: parent
            visible: root.tzOpen
            onClicked: root.tzOpen = false
        }
        Rectangle {
            id: tzDrop
            visible: root.tzOpen
            z: 20
            readonly property point at: root.tzOpen ? tzButton.mapToItem(null, 0, 0) : Qt.point(0, 0)
            readonly property real below: win.height - (at.y + tzButton.height) - 24
            width: Math.max(tzButton.width, 380)
            height: Math.min(420, below >= 260 ? below : at.y - 24)
            x: Math.min(at.x, win.width - width - 24)
            y: below >= 260 ? at.y + tzButton.height + 6 : at.y - height - 6
            radius: 14
            color: root.panel
            border.color: root.blue; border.width: 2
            onVisibleChanged: if (visible) { tzSearch.text = ""; tzSearch.focusIt(); tzList.currentIndex = -1 }
            MouseArea { anchors.fill: parent }   // clicks inside don't close it
            ColumnLayout {
                anchors { fill: parent; margins: 10 }
                spacing: 8
                Field {
                    id: tzSearch
                    Layout.fillWidth: true
                    placeholder: "Search a city or region…"
                    onEdited: t => { tzList.model = root.tzItems(t); tzList.currentIndex = -1 }
                    onAccepted: {
                        const i = tzList.currentIndex >= 0 ? tzList.currentIndex : tzList.firstZone()
                        if (i >= 0) tzList.pick(tzList.model[i])
                    }
                    Keys.onDownPressed: tzList.move(1)
                    Keys.onUpPressed: tzList.move(-1)
                    Keys.onEscapePressed: root.tzOpen = false
                }
                ListView {
                    id: tzList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: root.tzOpen ? root.tzItems("") : []
                    boundsBehavior: Flickable.StopAtBounds
                    function firstZone() { for (let i = 0; i < model.length; i++) if (!model[i].head) return i; return -1 }
                    function move(d) {
                        let i = currentIndex
                        do { i += d } while (i >= 0 && i < model.length && model[i].head)
                        if (i >= 0 && i < model.length) { currentIndex = i; positionViewAtIndex(i, ListView.Contain) }
                    }
                    function pick(it) { root.timezone = it.z; root.tzPicked = true; root.tzOpen = false; tzButton.forceActiveFocus() }
                    delegate: Item {
                        id: zrow
                        required property var modelData
                        required property int index
                        width: tzList.width
                        height: modelData.head ? 30 : 44
                        Text {
                            visible: !!zrow.modelData.head
                            anchors { left: parent.left; leftMargin: 10; bottom: parent.bottom; bottomMargin: 6 }
                            text: (zrow.modelData.head || "").toUpperCase()
                            color: root.blue; font.family: root.font; font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.2
                        }
                        Rectangle {
                            visible: !zrow.modelData.head
                            anchors { fill: parent; margins: 2 }
                            radius: 9
                            color: root.timezone === zrow.modelData.z ? Qt.rgba(0.31, 0.55, 0.96, 0.18)
                                 : (za.containsMouse || tzList.currentIndex === zrow.index) ? root.panel2 : "transparent"
                            RowLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                spacing: 10
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: zrow.modelData.n || ""; color: root.cream; font.family: root.font; font.pixelSize: 14 }
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: zrow.modelData.sub || ""; color: root.dim; font.family: root.font; font.pixelSize: 11 }
                                }
                                Text { text: zrow.modelData.z ? root.zoneTime(zrow.modelData.z) : ""; color: root.muted; font.family: root.font; font.pixelSize: 13 }
                                Text { visible: root.timezone === zrow.modelData.z; text: "✓"; color: root.blue; font.pixelSize: 14; font.weight: Font.Bold }
                            }
                            MouseArea { id: za; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tzList.pick(zrow.modelData) }
                        }
                    }
                }
            }
        }
    }

    // ---- components ---------------------------------------------------------
    // A page that fades and rises in when its number comes up
    component Page: Item {
        id: pg
        property var pages: []
        property bool wide: false
        readonly property bool on: pages.indexOf(root.page) >= 0
        width: wide ? stage.width : Math.min(stage.width, 760)
        height: stage.height
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: on ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        transform: Translate { y: pg.on ? 0 : 14; Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }
    }
    component Title: Text {
        color: root.cream; font.family: root.font; font.pixelSize: 34; font.weight: Font.Bold
        wrapMode: Text.WordWrap
    }
    component Sub: Text {
        color: root.muted; font.family: root.font; font.pixelSize: 16; wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
    component Label: Text {
        color: root.cream; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold
    }
    component Cap: Text {
        color: root.dim; font.family: root.font; font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.2
        font.capitalization: Font.AllUppercase
    }
    // A label, the control(s) given as children, and a short hint below
    component Labeled: ColumnLayout {
        id: lb
        property string label: ""
        property string hint: ""
        property bool hintWarn: false
        default property alias content: slot.data
        spacing: 6
        Label { text: lb.label }
        ColumnLayout { id: slot; Layout.fillWidth: true; spacing: 0 }
        Text {
            Layout.fillWidth: true
            visible: lb.hint !== ""
            text: lb.hint
            wrapMode: Text.WordWrap
            color: lb.hintWarn ? root.warn : root.dim
            font.family: root.font; font.pixelSize: 13
        }
    }
    component Btn: Rectangle {
        id: b
        property string text: ""
        property bool ghost: false
        property bool danger: false
        signal picked()
        implicitWidth: bl.implicitWidth + 48; implicitHeight: 48; radius: 24
        opacity: enabled ? 1 : 0.4
        activeFocusOnTab: visible && enabled
        Keys.onReturnPressed: if (enabled) picked()
        Keys.onEnterPressed: if (enabled) picked()
        Keys.onSpacePressed: if (enabled) picked()
        color: ghost ? (ba.containsMouse ? root.panel : "transparent") : (danger ? root.warn : (ba.containsMouse ? Qt.lighter(root.blue, 1.1) : root.blue))
        border.color: activeFocus ? root.cream : (ghost ? root.line : "transparent"); border.width: 2
        scale: ba.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Behavior on color { ColorAnimation { duration: 120 } }
        Text { id: bl; anchors.centerIn: parent; text: b.text; color: b.ghost ? root.cream : root.night; font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold }
        MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; enabled: b.enabled; cursorShape: Qt.PointingHandCursor; onClicked: b.picked() }
    }
    component Chip: Rectangle {
        id: c
        property string text: ""
        property bool on: false
        property bool tabStop: true     // false: Tab skips it (buttons beside a text field)
        signal picked()
        implicitWidth: cl.implicitWidth + 28; implicitHeight: 36; radius: 18
        activeFocusOnTab: tabStop
        Keys.onReturnPressed: picked()
        Keys.onSpacePressed: picked()
        color: on ? root.blue : (cma.containsMouse ? root.panel2 : root.panel)
        border.color: activeFocus ? root.cream : (on ? root.blue : root.line); border.width: activeFocus ? 2 : 1
        scale: cma.pressed ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Text { id: cl; anchors.centerIn: parent; text: c.text; color: c.on ? root.night : root.cream; font.family: root.font; font.pixelSize: 14 }
        MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: c.picked() }
    }
    component Toggle: Rectangle {
        id: t
        property bool on: false
        signal picked()
        width: 52; height: 30; radius: 15
        activeFocusOnTab: true
        Keys.onReturnPressed: picked()
        Keys.onSpacePressed: picked()
        border.color: activeFocus ? root.cream : "transparent"; border.width: 2
        color: on ? root.blue : root.line
        Rectangle {
            width: 24; height: 24; radius: 12; y: 3
            x: t.on ? t.width - width - 3 : 3
            color: root.cream
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.picked() }
    }
    // Privacy in setup: a choice that sends something off this computer, uses your location
    // or signs in to an account gets this tag and a note saying who gets what. The same
    // look everywhere, so it's easy to spot (owner, 2026-11-29; docs/MAINTAINING.md).
    component PrivacyTag: Rectangle {
        implicitWidth: ptT.implicitWidth + 14; implicitHeight: 20; radius: 10
        color: root.blue
        Text { id: ptT; anchors.centerIn: parent; text: "PRIVACY"; color: root.night; font.family: root.font; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1 }
    }
    component PrivacyNote: Rectangle {
        id: pn
        property string text: ""
        Layout.fillWidth: true
        implicitHeight: pnl.implicitHeight + 14
        radius: 8
        color: Qt.rgba(0.31, 0.55, 0.96, 0.10)
        border.color: Qt.rgba(0.31, 0.55, 0.96, 0.55)
        RowLayout {
            id: pnl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
            spacing: 10
            PrivacyTag { Layout.alignment: Qt.AlignTop }
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: pn.text; color: root.cream; font.family: root.font; font.pixelSize: 12 }
        }
    }
    // One thing this PC could share: what it is, what it sends, and a switch (off at first).
    // The whole row is clickable; Tab stops on the switch.
    component ShareRow: Rectangle {
        id: sr
        property string title: ""
        property string text: ""
        property bool on: false
        signal picked()
        Layout.fillWidth: true
        implicitHeight: srl.implicitHeight + 24
        radius: 14
        color: srm.containsMouse ? root.panel2 : root.panel
        border.color: sr.on ? root.blue : root.line
        Behavior on border.color { ColorAnimation { duration: 140 } }
        MouseArea { id: srm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sr.picked() }
        RowLayout {
            id: srl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 18; rightMargin: 16 }
            spacing: 16
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Label { text: sr.title }
                Text { Layout.fillWidth: true; text: sr.text; wrapMode: Text.WordWrap; color: root.muted; font.family: root.font; font.pixelSize: 13 }
            }
            Toggle { on: sr.on; onPicked: sr.picked() }
        }
    }
    // A text field. Tab and Shift+Tab move between fields; Enter says accepted().
    component Field: Rectangle {
        id: f
        property alias text: input.text
        property string placeholder: ""
        property bool secret: false
        property bool revealed: false       // a secret field showing its text (the eye button)
        property bool sharedReveal: false   // true: the page keeps 'revealed' (two fields, one state)
        property bool bad: false
        property bool mono: false
        signal edited(string t)
        signal accepted()
        signal revealClicked()
        function focusIt() { input.forceActiveFocus() }
        function focusNext() { input.nextItemInFocusChain(true).forceActiveFocus() }
        implicitHeight: 46; radius: 12
        color: root.panel
        border.color: bad ? root.warn : (input.activeFocus ? root.blue : root.line); border.width: 2
        Behavior on border.color { ColorAnimation { duration: 120 } }
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 14; rightMargin: f.secret ? 46 : 14 }
            verticalAlignment: TextInput.AlignVCenter
            activeFocusOnTab: true
            color: root.cream; font.family: f.mono ? root.mono : root.font; font.pixelSize: f.mono ? 15 : 16
            selectionColor: root.blue
            selectByMouse: true
            echoMode: f.secret && !f.revealed ? TextInput.Password : TextInput.Normal
            passwordCharacter: "•"
            clip: true
            onTextEdited: f.edited(text)
            Keys.onReturnPressed: f.accepted()
            Keys.onEnterPressed: f.accepted()
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: f.placeholder; color: root.dim; font: input.font
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: mouse => { input.forceActiveFocus(); mouse.accepted = false } }
        // Show or hide the password: an eye, and the eye with a slash while it shows.
        // Out of the Tab order, like the old Show button, so Tab goes field to field.
        Item {
            visible: f.secret
            anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
            width: 36; height: 36
            Accessible.role: Accessible.Button
            Accessible.name: f.revealed ? "Hide password" : "Show password"
            Image {
                anchors.centerIn: parent
                width: 20; height: 20; sourceSize: Qt.size(40, 40)
                source: "file:///usr/share/oni-blue/installer/" + (f.revealed ? "eye-off.svg" : "eye.svg")
                opacity: eyeMa.containsMouse ? 1 : 0.6
                scale: eyeMa.pressed ? 0.9 : 1
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Behavior on scale { NumberAnimation { duration: 90 } }
            }
            MouseArea {
                id: eyeMa
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { if (f.sharedReveal) f.revealClicked(); else f.revealed = !f.revealed; input.forceActiveFocus() }
            }
        }
    }
    // The copy, shown while the person fills in the account page
    component CopyBar: Rectangle {
        implicitHeight: 52; radius: 14
        color: root.panel; border.color: root.line
        visible: root.copyState !== "idle"
        clip: true
        Rectangle {
            anchors { left: parent.left; bottom: parent.bottom }
            height: 3
            width: parent.width * (root.copyState === "done" ? 1 : root.copyPct / 100)
            color: root.blue
            Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        }
        RowLayout {
            anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
            spacing: 12
            OniMark { Layout.preferredWidth: 26; Layout.preferredHeight: 26; built: true; mode: root.copyState === "done" ? "drift" : "progress"; progress: root.copyPct / 100 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: root.copyState === "done" ? "Oni Blue is on the disk"
                        : root.startIdx >= root.startOrder.indexOf("apps") ? "Adding your apps in the background" : "Copying Oni Blue in the background"
                    color: root.cream; font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: root.copyState === "done" ? "Ready when you are"
                        : root.startIdx >= root.startOrder.indexOf("apps") ? (root.details["apps"] || "From the installer")
                        : (root.copyTotal > 0 ? root.human(Math.min(root.copyBytes, root.copyTotal)) + " of " + root.human(root.copyTotal) : (root.current ? root.current.t : "Starting") + "…")
                    color: root.muted; font.family: root.font; font.pixelSize: 12
                }
            }
            Text { text: root.copyState === "done" ? "✓" : Math.round(root.copyPct) + "%"; color: root.blue; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold }
        }
    }
}
