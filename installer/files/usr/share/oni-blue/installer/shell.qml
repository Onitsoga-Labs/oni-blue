// Oni Blue installer. Runs full screen in the live session (oni-installer.service)
// and drives /usr/libexec/oni-blue/oni-install (as root, through sudo -n).
//
// Screens: Welcome (keyboard) -> Internet (optional) -> Disk (+ encryption) ->
// Confirm erase -> Account (the copy already runs here) -> Wallpapers -> Internet ->
// Apps -> Privacy -> Installing -> Done.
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
// Every word on screen goes through i18n.tr() (translations/<lang>.json, ONI-165);
// right-to-left languages mirror the layout. docs/MAINTAINING.md → Translations.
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
    // The name ONI BLUE is set in the boot and disk-unlock screens' face, Outfit ExtraBold
    // ("Outfit Name", cut by branding/logo/build_name_font.py; the OS ships it). named()
    // marks it inside a shown sentence, and a Text showing one takes textFormat: fmt(text)
    FontLoader { id: nameFont; source: "file:///usr/share/fonts/oni-blue-brand/OutfitName.ttf" }
    readonly property string nameFamily: nameFont.status === FontLoader.Ready ? nameFont.name : font
    function named(s) { return String(s).replace(/ONI BLUE/g, '<span style="font-family:\'' + nameFamily + '\'">ONI&nbsp;BLUE</span>') }
    function fmt(s) { return s.indexOf("<span ") >= 0 ? Text.RichText : Text.AutoText }
    // Phosphor icons (MIT, by Helena Zhang and Tobias Fried; the fonts come with the OS
    // image, pinned in build_files/build.sh). Duotone: each icon is two glyphs, a soft
    // fill at 20% and the outline on top. Bold: the small ticks. Names as on
    // phosphoricons.com; add one with its two code points from Phosphor's duotone CSS.
    FontLoader { id: duoFont; source: "file:///usr/share/fonts/phosphor/Phosphor-Duotone.ttf" }
    FontLoader { id: boldFont; source: "file:///usr/share/fonts/phosphor/Phosphor-Bold.ttf" }
    readonly property bool hasDuo: duoFont.status === FontLoader.Ready
    readonly property bool hasBold: boldFont.status === FontLoader.Ready
    readonly property var duo: ({
        "app-window": ["\ue5da", "\ue5db"],
        "apple-logo": ["\ue516", "\ue517"],
        "arrow-clockwise": ["\ue036", "\ue037"],
        "arrow-counter-clockwise": ["\ue038", "\ue039"],
        "arrow-left": ["\ue058", "\ue059"],
        "arrow-right": ["\ue06c", "\ue06d"],
        "beer-stein": ["\ueb62", "\ueb63"],
        "buildings": ["\ue102", "\ue105"],
        "camera": ["\ue10e", "\ue10f"],
        "caret-down": ["\ue136", "\ue137"],
        "caret-up": ["\ue13c", "\ue13d"],
        "check-circle": ["\ue184", "\ue185"],
        "circle-half": ["\ue18c", "\ue18d"],
        "clock": ["\ue19a", "\ue19b"],
        "cloud-slash": ["\ue1b6", "\ue1b7"],
        "cloud-sun": ["\ue540", "\ue541"],
        "command": ["\ue1c4", "\ue1c5"],
        "compass": ["\ue1c8", "\ue1c9"],
        "desktop": ["\ue560", "\ue561"],
        "dice-five": ["\ue1ee", "\ue1ef"],
        "download-simple": ["\ue20c", "\ue20d"],
        "eye": ["\ue220", "\ue221"],
        "eye-slash": ["\ue224", "\ue225"],
        "footprints": ["\uea88", "\uea89"],
        "globe": ["\ue288", "\ue289"],
        "globe-hemisphere-west": ["\ue28c", "\ue28d"],
        "qr-code": ["\ue3e6", "\ue3e7"],
        "hand-pointing": ["\ue29a", "\ue29b"],
        "hand-waving": ["\ue580", "\ue581"],
        "hard-drive": ["\ue29e", "\ue29f"],
        "hard-drives": ["\ue2a0", "\ue2a1"],
        "identification-card": ["\ue2c8", "\ue2c9"],
        "images": ["\ue836", "\ue837"],
        "laptop": ["\ue586", "\ue587"],
        "memory": ["\ue9c4", "\ue9c5"],
        "keyboard": ["\ue2d8", "\ue2d9"],
        "link": ["\ue2e2", "\ue2e3"],
        "list-checks": ["\ueadc", "\ueadd"],
        "lock-key": ["\ue2fe", "\ue2ff"],
        "lock-simple": ["\ue308", "\ue309"],
        "map-pin": ["\ue316", "\ue317"],
        "moon": ["\ue330", "\ue331"],
        "mouse-scroll": ["\ue332", "\ue333"],
        "palette": ["\ue6c8", "\ue6c9"],
        "pencil-simple": ["\ue3b4", "\ue3b5"],
        "play-circle": ["\ue3d2", "\ue3d3"],
        "plugs-connected": ["\ueb5a", "\ueb5b"],
        "plus-circle": ["\ue3d6", "\ue3d7"],
        "power": ["\ue3da", "\ue3db"],
        "share-network": ["\ue408", "\ue40b"],
        "shield-check": ["\ue40c", "\ue40f"],
        "sign-in": ["\ue428", "\ue429"],
        "sliders-horizontal": ["\ue434", "\ue435"],
        "sparkle": ["\ue6a2", "\ue6a3"],
        "squares-four": ["\ue464", "\ue465"],
        "stack": ["\ue466", "\ue467"],
        "sun": ["\ue472", "\ue473"],
        "trash": ["\ue4a6", "\ue4a7"],
        "usb": ["\ue956", "\ue957"],
        "user": ["\ue4c2", "\ue4c3"],
        "user-circle": ["\ue4c4", "\ue4c5"],
        "users-three": ["\ue68e", "\ue68f"],
        "warning": ["\ue4e0", "\ue4e1"],
        "wifi-high": ["\ue4ea", "\ue4eb"],
        "wifi-low": ["\ue4ec", "\ue4ed"],
        "wifi-medium": ["\ue4ee", "\ue4ef"],
        "wifi-slash": ["\ue4f2", "\ue4f3"],
        "windows-logo": ["\ue692", "\ue693"]
    })
    readonly property string mono: "JetBrains Mono"

    // ---- language -----------------------------------------------------------
    // OniI18n.qml links to /usr/share/oni-blue/i18n (part of the OS image) and reads
    // ./translations. It starts on the live system's language (LC_ALL, LANG), else English;
    // the language button on the welcome screen switches the whole wizard. The language
    // picked there becomes the installed system's language (finish writes
    // /etc/locale.conf; DMS follows it). Names: each language in its own words.
    OniI18n { id: i18n }
    readonly property var langs: [
        { c: "en", n: "English" }, { c: "ar", n: "العربية" }, { c: "bg", n: "Български" },
        { c: "de", n: "Deutsch" }, { c: "eo", n: "Esperanto" }, { c: "es", n: "Español" },
        { c: "fa", n: "فارسی" }, { c: "fr", n: "Français" }, { c: "he", n: "עברית" },
        { c: "hu", n: "Magyar" }, { c: "id", n: "Bahasa Indonesia" }, { c: "it", n: "Italiano" },
        { c: "ja", n: "日本語" }, { c: "ko", n: "한국어" }, { c: "nl", n: "Nederlands" },
        { c: "pl", n: "Polski" }, { c: "pt", n: "Português" }, { c: "ru", n: "Русский" },
        { c: "sv", n: "Svenska" }, { c: "tr", n: "Türkçe" }, { c: "uk", n: "Українська" },
        { c: "vi", n: "Tiếng Việt" }, { c: "zh_CN", n: "简体中文" }, { c: "zh_TW", n: "繁體中文" }
    ]
    property string uiLang: ""          // "" until the person picks one with the button
    property string autoLang: "en"      // what the live system's locale gave at start
    readonly property string langNow: uiLang || autoLang
    property bool langOpen: false
    property bool langAsked: false    // the list opens by itself once, on the first screen
    // The same file OniI18n loads for a locale: "pt_BR" -> pt, "zh_TW" -> zh_TW, "fi" -> en
    function langOf(loc) {
        const has = c => langs.some(x => x.c === c)
        const u = String(loc).replace("-", "_"), l = u.split("_")[0]
        return has(u) ? u : has(l) ? l : "en"
    }
    function langName(c) {
        for (const x of langs) if (x.c === c) return x.n
        return "English"
    }
    // A language brings its keyboard until the person picks one in the Keyboard menu.
    // Languages not written in Latin letters keep US, so passwords stay typeable.
    readonly property var langKeymap: ({ de: "de", fr: "fr", es: "es", it: "it", pt: "br", pl: "pl", sv: "se", nl: "nl", hu: "hu", tr: "tr", ja: "jp" })
    property bool kbPicked: false
    property bool kbOpen: false
    function keymapName(k) {
        for (const m of keymaps) if (m.k === k) return m.t
        return k
    }
    function setLang(c) {
        uiLang = c; i18n.dmsLocale = c
        if (!kbPicked && langKeymap[c] && langKeymap[c] !== keymap) setKeymap(langKeymap[c])
    }
    // OniI18n re-reads DMS's session.json when it changes; the button's pick stays
    Connections {
        target: i18n
        function onDmsLocaleChanged() { if (root.uiLang !== "" && i18n.dmsLocale !== root.uiLang) i18n.dmsLocale = root.uiLang }
    }
    // What the backend prints (oni-install DETAIL and ERROR lines, disk kinds), in the
    // person's language. The backend stays English, because this file parses it. Names,
    // paths and commands inside a line stay as they came. Fixed lines go through
    // i18n.tr(line): their keys are added by hand (docs/MAINTAINING.md → Translations).
    function said(l) {
        const known = [
            [/^Erasing (.+) \((.+)\)$/, i18n.tr("Erasing %1 (%2)")],
            [/^(\d+) apps from the installer, no internet needed$/, i18n.tr("%1 apps from the installer, no internet needed")],
            [/^(.+), administrator of this computer$/, i18n.tr("%1, administrator of this computer")],
            [/^(.*) · (.*) · (.*) keyboard$/, i18n.tr("%1 · %2 · %3 keyboard")],
            [/^This step failed: (.*)$/, i18n.tr("This step failed: %1")],
            [/^(.+) isn't a disk\.$/, i18n.tr("%1 isn't a disk.")],
            [/^(.+) is out of range now\. Move closer, or look again\.$/, i18n.tr("%1 is out of range now. Move closer, or look again.")],
            [/^Couldn't join (.+?): (.*)$/, i18n.tr("Couldn't join %1: %2")]
        ]
        for (const k of known) {
            const m = String(l).match(k[0])
            if (!m) continue
            let s = k[1]
            for (let i = 1; i < m.length; i++) s = s.arg(m[i])
            return s
        }
        return i18n.tr(l)
    }

    // ---- state --------------------------------------------------------------
    readonly property real zoom: Math.max(1, Math.min(1.4, (pages.width - 80) / 1040, (pages.height - 30) / 700))
    property int page: 0            // 0 welcome, 1 disk, 2 confirm, 3 account, 13 style, 7 wallpapers, 9 internet, 8 privacy, 4 installing, 5 done, 6 error
    property var disks: []
    property var disk: null
    property bool encrypt: true
    // How the encrypted disk unlocks: "password" at start-up, or "pin" (the password at
    // start-up, then a PIN logs in for 72 hours; the default, owner 2026-12-02). The Disk
    // screen picks it and takes the password, which is the account's too; the Account
    // screen takes the PIN (owner, 2026-12-02). No TPM: the owner dropped "PIN at
    // start-up" (2026-12-02). docs/MAINTAINING.md -> PIN and TPM.
    property string unlock: "pin"
    property string pin: ""
    property string pin2: ""
    property bool showPin: false
    readonly property string unlockMode: encrypt ? unlock : "none"
    readonly property bool usesPin: encrypt && unlock === "pin"
    readonly property bool pinOk: !usesPin || (/^[0-9]{4,12}$/.test(pin) && pin === pin2)
    function pickUnlock(k) {
        encrypt = k !== "none"
        if (k !== "none") unlock = k
    }
    readonly property var unlockChoices: [
        { k: "none", icon: "hard-drive", t: i18n.tr("Don't encrypt"), d: i18n.tr("Anyone who has the disk can read your files.") },
        { k: "password", icon: "lock-key", t: i18n.tr("Password at start-up"), d: i18n.tr("Your password at start-up and at the login screen. A lost laptop keeps your files private.") },
        { k: "pin", icon: "sign-in", t: i18n.tr("Password at start-up, PIN at the login screen"), d: i18n.tr("Recommended. Like a phone: your password when the computer starts, then a short PIN logs you in.") }
    ]
    property string keymap: "us"
    property string fullName: ""
    property string userName: ""
    property bool userNameEdited: false
    property string password: ""
    property string password2: ""
    property bool showPassword: false
    // Account picture (owner, 2026-12-02): the list comes from the image at run time
    // (/usr/share/oni-blue/avatars/avatars.json, render-icons.sh), never a fixed list.
    // A random one starts picked each time; finish writes it for AccountsService.
    property var avatarList: []
    property string avatar: ""
    function avatarUrl(id) { return id ? "file:///usr/share/oni-blue/avatars/" + id + ".png" : "" }
    function avatarName(id) { const a = avatarList.find(x => x.id === id); return a ? i18n.tr(a.name) : "" }
    function shuffleAvatar() {
        const pool = avatarList.filter(a => a.id !== avatar)
        if (pool.length) avatar = pool[Math.floor(Math.random() * pool.length)].id
    }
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
    // "Find my city once": nothing is sent until the person presses "Find my city now"
    // (owner, 2026-12-02). Install waits for it, or for another choice (owner, 2026-12-02).
    // "" not yet, looking, found (weatherPlace {lat, lon, name}), failed
    property string placeState: ""
    property var weatherPlace: null
    function findPlace() {
        if (weather !== "location" || placeState === "looking" || placeState === "found") return
        if (!online) { placeFailed(); return }
        placeState = "looking"; findPlaceProc.running = true
    }
    function placeFailed() {
        placeState = "failed"; weatherPlace = null
        // Type it instead (the backend tries again in a test install); a pick made while
        // it looked (Type a city, No weather) stays
        if (auto === null && weather === "location") weather = "city"
    }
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
    // A Wi-Fi QR code (router sticker, a phone sharing its Wi-Fi), read by oni-qr-scan.
    // The camera is on only while the scan is open; frames stay in RAM, never sent. Not a
    // privacy item: nothing leaves the computer (owner, 2026-12-04), so no PrivacyNote.
    property bool camOk: false          // a camera is there (PipeWire): the scan button shows
    property bool qrOn: false
    property string qrFrame: ""         // the newest preview frame
    property bool qrNotWifi: false      // it read a code, but not a Wi-Fi one
    // Your style (page 13, ONI-179): light or dark, and the computer the person knows.
    // Not privacy-related. finish seeds DMS's own light mode (session isLightMode) and
    // the Presets marker (~/.local/state/oni-blue/presets-pending) once; the first login
    // applies the marker through DMS. The Presets app changes all of it later.
    property bool lightMode: false            // dark to start with (owner, ONI-179)
    property string comingFrom: "windows"     // windows (starts picked, owner 2026-12-03), mac or gnome; "default" only from an answers file without from (no "Something else" tile: owner, 2026-12-04)
    // The switches that come with the pick: each follows comingFrom until the person flips
    // it; then it keeps their choice, whatever they pick next (owner, 2026-12-02)
    property var naturalPick: null            // touchpad; null: follows comingFrom (on for Windows, Mac, GNOME)
    property var mousePick: null              // mouse wheel; null: follows comingFrom (on for Mac only)
    property var cmdCopyPick: null            // null: on with Mac. ⌘C, ⌘V and the rest go to the app (Mac keys only)
    readonly property bool cmdCopy: cmdCopyPick !== null ? cmdCopyPick : comingFrom === "mac"
    property bool screenNotch: false          // a camera notch (newer MacBooks): the bar keeps its middle free
    // RAM saver (not privacy-related): starts picked when this computer is small or draws in
    // software (ram-saver recommend); finish seeds the new account's DMS files once
    property var ramSaverPick: null
    property bool fastfetch: true   // the logo and system info in new terminals (owner: on)
    property bool ramSaverRecommended: false
    readonly property bool ramSaver: ramSaverPick !== null ? ramSaverPick : ramSaverRecommended
    readonly property bool naturalScroll: naturalPick !== null ? naturalPick : comingFrom !== "default"
    readonly property bool mouseNatural: mousePick !== null ? mousePick : comingFrom === "mac"
    // The marker's scroll style, the one whose touchpad and mouse match (presets.json:
    // windows and gnome natural on the touchpad, mac on the mouse too). Touchpad off and
    // mouse on matches none: "default", and finish seeds DMS's keys from mousenatural.
    readonly property string scrollStyle: !naturalScroll ? "default" : mouseNatural ? "mac"
        : comingFrom === "gnome" ? "gnome" : "windows"
    readonly property var fromChoices: [
        { id: "windows", t: "Windows", i: "windows-logo", d: i18n.tr("Win for Start, Alt+Tab, Win+D, Win+Shift+S") },
        { id: "mac", t: "Mac", i: "apple-logo", d: i18n.tr("⌘Space, ⌘Tab, ⌘⇧4 and natural scrolling") },
        { id: "gnome", t: "GNOME", i: "footprints", d: i18n.tr("Super for Activities, Super+A for apps") }
    ]
    function pickFrom(id) { comingFrom = id }
    // Natural scrolling works at once in this live session, so the installer scrolls the
    // way it will: Hyprland's runtime config only, never a file (the user's config comes
    // from the marker at first login). input:natural_scroll is the mouse wheel.
    readonly property string liveScroll: "{ natural_scroll = " + mouseNatural
        + ", touchpad = { natural_scroll = " + naturalScroll + " } }"
    onLiveScrollChanged: Quickshell.execDetached(["hyprctl", "eval", "hl.config({ input = " + liveScroll + " })"])
    // Privacy choices made on other screens, listed on the Privacy screen with a way back
    readonly property var privacyElsewhere: {
        const out = []
        out.push({
            page: 3, what: i18n.tr("Computer name"), picked: hostName,
            note: i18n.tr("Other devices on your network see this name. It doesn't include your own name unless you type it in.")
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
    // Two clocks for the Done screen (owner, 2026-12-02): Oni Blue's work and the person's
    // choices. Seconds on our own tick, not the wall clock, which jumps when the time syncs.
    // -1 not yet. Choices start when the person leaves the welcome screen.
    property int tick: 0
    property int tChoices0: -1
    property int tCopy0: -1
    property int tCopyEnd: -1
    property int tInstall: -1
    property int tEnd: -1
    Timer { interval: 1000; repeat: true; running: root.tChoices0 >= 0 && root.tEnd < 0; onTriggered: root.tick++ }
    readonly property bool timesKnown: tChoices0 >= 0 && tCopy0 >= 0 && tCopyEnd >= 0 && tInstall >= 0 && tEnd >= 0
    readonly property int tFinish0: Math.max(tInstall, tCopyEnd)          // finish waits for the copy
    readonly property int obCopy: tCopyEnd - tCopy0
    readonly property int obFinish: tEnd - tFinish0
    readonly property int obTime: obCopy + obFinish                       // Oni Blue working
    readonly property int choicesTime: tInstall - tCopy0                  // from the copy's start, like the rest
    readonly property int choicesDuringCopy: Math.max(0, Math.min(tInstall, tCopyEnd) - tCopy0)
    readonly property int waitedOnYou: Math.max(0, tInstall - tCopyEnd)  // what the choices added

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
        { k: "cz", t: "Čeština", tz: "Europe/Prague" }, { k: "hu", t: "Magyar", tz: "Europe/Budapest" },
        { k: "tr", t: "Türkçe", tz: "Europe/Istanbul" }, { k: "jp", t: "日本語", tz: "Asia/Tokyo" }
    ]
    // Time zones most people need, by a name they'd recognize
    readonly property var popular: [
        { z: "America/New_York", n: i18n.tr("US Eastern (New York)") }, { z: "America/Chicago", n: i18n.tr("US Central (Chicago)") },
        { z: "America/Denver", n: i18n.tr("US Mountain (Denver)") }, { z: "America/Phoenix", n: i18n.tr("Arizona (Phoenix)") },
        { z: "America/Los_Angeles", n: i18n.tr("US Pacific (Los Angeles)") }, { z: "America/Anchorage", n: i18n.tr("Alaska (Anchorage)") },
        { z: "Pacific/Honolulu", n: i18n.tr("Hawaii (Honolulu)") }, { z: "America/Toronto", n: i18n.tr("Canada Eastern (Toronto)") },
        { z: "America/Vancouver", n: i18n.tr("Canada Pacific (Vancouver)") }, { z: "America/Mexico_City", n: i18n.tr("Mexico (Mexico City)") },
        { z: "America/Sao_Paulo", n: i18n.tr("Brazil (São Paulo)") }, { z: "Europe/London", n: i18n.tr("UK and Ireland (London)") },
        { z: "Europe/Berlin", n: i18n.tr("Central Europe (Berlin)") }, { z: "Europe/Paris", n: i18n.tr("France (Paris)") },
        { z: "Europe/Athens", n: i18n.tr("Eastern Europe (Athens)") }, { z: "Africa/Lagos", n: i18n.tr("West Africa (Lagos)") },
        { z: "Africa/Johannesburg", n: i18n.tr("South Africa (Johannesburg)") }, { z: "Asia/Dubai", n: i18n.tr("Gulf (Dubai)") },
        { z: "Asia/Kolkata", n: i18n.tr("India (Kolkata)") }, { z: "Asia/Singapore", n: i18n.tr("Singapore") },
        { z: "Asia/Shanghai", n: i18n.tr("China (Shanghai)") }, { z: "Asia/Tokyo", n: i18n.tr("Japan (Tokyo)") },
        { z: "Asia/Seoul", n: i18n.tr("Korea (Seoul)") }, { z: "Australia/Sydney", n: i18n.tr("Australia Eastern (Sydney)") },
        { z: "Pacific/Auckland", n: i18n.tr("New Zealand (Auckland)") }, { z: "UTC", n: i18n.tr("UTC (no time zone)") }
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
    readonly property bool userFree: !takenNames.includes(userName)
    readonly property bool userOk: /^[a-z_][a-z0-9_-]{0,31}$/.test(userName) && userFree
    // Names the system already has (bin, man, games, mail...): useradd refuses them, and
    // that came only after the copy. The live system is the same image, so it has them all.
    property var takenNames: []
    Process {
        running: true
        command: ["sh", "-c", "getent passwd | cut -d: -f1; getent group | cut -d: -f1"]
        stdout: StdioCollector { onStreamFinished: root.takenNames = text.split("\n").filter(x => x !== "") }
    }
    readonly property bool hostOk: /^[A-Za-z0-9][A-Za-z0-9-]{0,62}$/.test(hostName)
    // The password locks the disk too when it's encrypted (owner, 2026-12-02): with a
    // working TPM chip at least 6 characters, not a common one (the chip stops guessing
    // after a few tries); without, at least 10 and hard to guess. Length, not symbols:
    // the start-up screen types with the installer's keyboard layout. Without encryption,
    // any password. oni-install finish checks the same lengths.
    readonly property int minPass: hasChip ? 6 : 10
    readonly property bool strongOk: (password.length >= minPass && pwLevel >= (hasChip ? 2 : 3)) || auto !== null   // test installs keep oni/oni
    // The TPM chip, tried for real once at start (oni-install tpm-check): enrol a test disk
    property bool hasChip: false
    property bool chipChecked: false
    Process {
        running: true
        command: ["sudo", "-n", root.backend, "tpm-check"]
        stdout: SplitParser { onRead: l => { if (l === "TPM yes") root.hasChip = true } }
        onExited: {
            root.chipChecked = true
            if (root.copyWaitsForChip) { root.copyWaitsForChip = false; startCopy.running = true }
        }
    }
    // The copy needs the chip's answer (--tpm), so an early Erase waits for the check
    property bool copyWaitsForChip: false
    // The recovery key (finish prints RECOVERY <key>): shown once on Done, never kept elsewhere
    property string recoveryKey: ""
    property bool keySaved: false
    onKeySavedChanged: watchStick()
    // NVIDIA images with Secure Boot on: finish queued Universal Blue's key (MOK queued), so
    // the next start shows the blue enroll screen. Its steps come before the stick card.
    property bool mokQueued: false
    property bool mokSeen: false
    onMokSeenChanged: watchStick()
    // The recovery key and the Secure Boot steps are read: the stick card and Restart show
    readonly property bool doneReady: (recoveryKey === "" || keySaved) && (!mokQueued || mokSeen)
    function watchStick() {
        if (page === 5 && stickDisk === "" && doneReady) unplugWatch.running = true
    }
    readonly property bool passOk: password.length >= 1 && password === password2 && (!encrypt || strongOk)
    property bool passEdit: false       // Account screen: show the Disk screen's password to change it
    readonly property bool weatherOk: (weather === "location" && (placeState === "found" || auto !== null)) || weather === "off" || (weather === "city" && weatherCity.trim() !== "")
    readonly property bool accountOk: fullName.trim() !== "" && userOk && passOk && hostOk && pinOk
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
        page = 13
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
    function flip(icon) { return !i18n.rtl ? icon : icon === "arrow-right" ? "arrow-left" : icon === "arrow-left" ? "arrow-right" : icon }
    // The disk list's facts in words (oni-install disks: media, systems, labels, parts)
    function mediaName(d) {
        return ({ nvme: i18n.tr("NVMe SSD"), ssd: i18n.tr("SSD"), hdd: i18n.tr("Hard drive"), usb: i18n.tr("USB drive"),
                  sd: i18n.tr("SD card"), virtual: i18n.tr("Virtual disk") })[d.media] || (d.removable ? i18n.tr("external") : "")
    }
    function diskTags(d) {
        const names = { windows: "Windows", macos: "macOS", linux: "Linux", encrypted: i18n.tr("Encrypted"), files: i18n.tr("Files") }
        const t = (d.systems || []).map(k => ({ t: k === "windows" || k === "macos" || k === "linux" ? i18n.tr("Has %1").arg(names[k]) : names[k], os: k !== "files" }))
        for (const l of d.labels || []) t.push({ t: "“" + l + "”", os: false })
        if (!d.parts) t.push({ t: i18n.tr("Empty"), os: false })
        else if (t.length === 0) t.push({ t: i18n.tr("Partitions: %1").arg(d.parts), os: false })
        return t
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
            out.push({ head: i18n.tr("Popular") })
            for (const p of pop) out.push({ z: p.z, n: p.n, sub: p.z.replace(/_/g, " ") })
        }
        let last = ""
        for (const z of zones) {
            if (q !== "" && !match(z)) continue
            const parts = z.split("/")
            const region = parts.length > 1 ? parts[0] : i18n.tr("Other")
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
        { key: "disk", proc: "start", ids: ["prepare", "format"], t: i18n.tr("Get the disk ready") },
        { key: "encrypt", proc: "start", ids: ["encrypt"], t: i18n.tr("Encrypt the disk"), only: "encrypt" },
        // The apps from the stick are part of the copy (owner, 2026-12-03): one step, not two
        { key: "copy", proc: "start", ids: ["copy", "apps", "copied"], t: i18n.tr("Copy ONI BLUE") },
        { key: "password", proc: "finish", ids: ["password"], t: i18n.tr("Lock the disk with your password"), only: "encrypt" },
        { key: "account", proc: "finish", ids: ["account"], t: i18n.tr("Create your account") },
        { key: "settings", proc: "finish", ids: ["settings"], t: i18n.tr("Save your settings") },
        { key: "wrap", proc: "finish", ids: ["unmount", "done"], t: i18n.tr("Wrap up") }
    ].filter(s => !s.only || encrypt)
    function stepState(s) {
        const order = s.proc === "start" ? startOrder : finishOrder
        const at = s.proc === "start" ? startIdx : finishIdx
        const first = order.indexOf(s.ids[0]), last = order.indexOf(s.ids[s.ids.length - 1])
        if (installed) return "done"
        if (s.proc === "start" && copyState === "done") return "done"
        if (at > last) return "done"
        if (at >= first) return "now"
        return "todo"
    }
    function stepDetail(s) {
        if (s.key === "copy" && stepState(s) === "now" && startIdx >= startOrder.indexOf("apps") && details["apps"])
            return said(details["apps"])
        if (s.key === "copy" && stepState(s) === "now") {
            if (copyTotal <= 0) return said(details["copy"] || "")
            // The disk holds a bit more than the image (file system overhead), and
            // bootc still writes the boot loader after the last byte lands
            if (copyBytes >= copyTotal * 0.98) return i18n.tr("%1 copied · getting it ready to start").arg(human(copyTotal))
            let d = i18n.tr("%1 of %2").arg(human(copyBytes)).arg(human(copyTotal))
            // The first seconds are slow (the copy is still starting up), so a guess then is
            // far off. Say nothing until 20 seconds and 3% are in, then use the last 20
            // seconds' speed.
            const t = elapsed - rateT0
            if (rateT0 < 0 || t < 20 || copyBytes - rateB0 < copyTotal * 0.03) return d + " · " + i18n.tr("working out the time left")
            const s0 = rateSamples.length ? rateSamples[0] : null
            const rate = s0 && elapsed - s0.t >= 5 && copyBytes > s0.b ? (copyBytes - s0.b) / (elapsed - s0.t)
                                                                      : (copyBytes - rateB0) / t
            const left = (copyTotal - copyBytes) / rate
            d += " · " + (left < 60 ? i18n.tr("less than a minute left") : i18n.tr("about %1 min left").arg(Math.ceil(left / 60)))
            return d
        }
        if (s.key === "copy" && stepState(s) === "done") return i18n.tr("Copied in %1").arg(mmss(copyTime))
        for (let i = s.ids.length - 1; i >= 0; i--) if (details[s.ids[i]]) return said(details[s.ids[i]])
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
    // Graphics: the image on this stick (payload) against this PC's cards, both read here
    // (ONI BLUE's graphics tool; nothing is sent anywhere). The Confirm screen says so when
    // another image fits better. The install goes on either way, and the installed system
    // offers the switch at login (ujust graphics).
    property string stickVariant: "standard"    // standard, nvidia or nvidia-legacy
    property string gfxFits: ""                 // the same for this PC; "" until read
    property string gfxCard: ""                 // the NVIDIA card's name (or the first card's)
    Process {
        running: true
        command: ["sh", "-c", "cat /usr/share/oni-blue/installer/payload; /usr/libexec/oni-blue/graphics --json"]
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n")
                const ref = text.slice(0, nl)
                root.stickVariant = /-nvidia-legacy:/.test(ref) ? "nvidia-legacy" : /-nvidia:/.test(ref) ? "nvidia" : "standard"
                try {
                    const g = JSON.parse(text.slice(nl + 1))
                    const cards = g.cards || []
                    const nv = cards.find(c => c.vendor === "nvidia") || cards[0]
                    root.gfxCard = nv && typeof nv.name === "string" ? nv.name : ""
                    if (["standard", "nvidia", "nvidia-legacy"].indexOf(g.recommend) >= 0) root.gfxFits = g.recommend
                } catch (e) {}
            }
        }
    }
    readonly property string gfxNote: {
        const card = gfxCard || i18n.tr("an NVIDIA card")
        if (gfxFits === "" || gfxFits === stickVariant) return ""
        if (stickVariant === "standard")
            return i18n.tr("This PC has %1. This stick installs ONI BLUE with the open-source graphics driver: fine for the desktop, slower in games. After the install, ONI BLUE offers NVIDIA's driver.").arg(card)
        if (gfxFits === "standard")
            return i18n.tr("This stick installs ONI BLUE with NVIDIA's driver, and this PC has no NVIDIA card that uses it. It works anyway, and after the install ONI BLUE offers the standard version.")
        if (gfxFits === "nvidia-legacy")
            return i18n.tr("%1 needs NVIDIA's 580 driver, from the installer for GTX 900 and GTX 10 cards. With this stick it starts on the basic display driver, and after the install ONI BLUE offers the right one.").arg(card)
        return i18n.tr("%1 can use NVIDIA's newer driver, from the installer for GTX 16, RTX 20 and newer. This one works too, and after the install ONI BLUE offers the newer driver.").arg(card)
    }
    Process {
        id: listDisks
        command: ["sudo", "-n", root.backend, "disks"]
        running: true
        // Read again each time the disk page opens: a disk plugged in later shows up, and
        // after a failed try the tags are current. The pick stays if its disk is still here.
        stdout: StdioCollector { onStreamFinished: {
            try { root.disks = JSON.parse(text) } catch (e) { root.disks = [] }
            if (root.disk) root.disk = root.disks.find(d => d.path === root.disk.path) || null
        } }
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
        id: listAvatars
        command: ["cat", "/usr/share/oni-blue/avatars/avatars.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let l = []
                try { l = JSON.parse(text).filter(a => a && /^[a-z0-9-]+$/.test(a.id) && typeof a.name === "string") } catch (e) {}
                root.avatarList = l
                // Test answers pick their own (or none)
                if (root.avatar === "" && root.auto === null) root.shuffleAvatar()
            }
        }
    }
    Process {
        id: listWalls
        command: ["cat", "/usr/share/oni-blue/wallpapers/index.json"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { root.wallList = JSON.parse(text) } catch (e) { root.wallList = [] } } }
    }
    Process {
        id: findPlaceProc
        command: ["sudo", "-n", root.backend, "place", root.langNow.replace("_", "-")]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = null
                try { p = JSON.parse(text) } catch (e) {}
                if (p && typeof p.lat === "number" && typeof p.lon === "number") { root.weatherPlace = p; root.placeState = "found" }
                else root.placeFailed()
            }
        }
    }
    Process {
        id: ramSaverCheck
        command: ["/usr/libexec/oni-blue/ram-saver", "recommend"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.ramSaverRecommended = text.trim() === "yes" }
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
                root.wifiList = Object.values(best).sort((a, b) => (b.on - a.on) || (b.signal - a.signal))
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
        stdout: SplitParser { onRead: l => { if (l.startsWith("ERROR ")) root.wifiErr = root.said(l.slice(6)) } }
        onExited: code => {
            root.wifiBusy = false
            if (code === 0) { root.wifiErr = ""; root.wifiPick = "" }
            else if (root.wifiErr === "") root.wifiErr = i18n.tr("Couldn't join that network. Try again.")
            netState.running = true
            wifiScan.running = true
        }
    }
    function joinWifi(ssid, pass, hidden) {
        if (wifiBusy) return
        wifiErr = ""; wifiBusy = true
        wifiFile.setText(JSON.stringify({ ssid: ssid, password: pass, hidden: hidden === true }))
        wifiJoin.running = true
    }
    readonly property string qrScanner: "/usr/libexec/oni-blue/oni-qr-scan"
    Process {
        id: camCheck
        command: [root.qrScanner, "check"]
        // From the start: it also loads the scan's parts off the USB stick (camera stays
        // off), so "Scan a QR code" opens fast later (owner, 2026-12-04). Again on page 9.
        running: true
        stdout: SplitParser { onRead: l => root.camOk = l === "CAMERA yes" }
    }
    Process {
        id: qrScan
        command: [root.qrScanner, "scan"]
        running: root.qrOn && root.page === 9
        stderr: SplitParser { onRead: l => console.warn(l) }   // timings and errors, in the journal
        stdout: SplitParser {
            onRead: l => {
                if (l.startsWith("FRAME ")) root.qrFrame = "file://" + l.slice(6)
                else if (l === "NOTWIFI") root.qrNotWifi = true
                else if (l.startsWith("WIFI ")) {
                    const w = JSON.parse(l.slice(5))
                    root.qrOn = false
                    root.wifiPick = w.ssid
                    wifiPassField.text = w.password     // there to fix by hand if it doesn't work
                    root.joinWifi(w.ssid, w.password, w.hidden)
                }
            }
        }
        onExited: code => {
            if (code !== 0 && root.qrOn) { root.qrOn = false; root.wifiErr = i18n.tr("Couldn't use the camera. Pick your network from the list instead.") }
            root.qrFrame = ""
        }
    }
    function startQr() {
        wifiErr = ""; qrNotWifi = false; qrFrame = ""; qrOn = true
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
        } else if (l.startsWith("RECOVERY ")) root.recoveryKey = l.slice(9).trim()
        else if (l.startsWith("MOK ")) root.mokQueued = l.slice(4).trim() === "queued"
        else if (l.startsWith("ERROR ")) root.errorText += root.said(l.slice(6)) + "\n"
    }
    property string lastStep: ""

    Process {
        id: startCopy
        command: ["sudo", "-n", root.backend, "start", root.disk ? root.disk.path : "/dev/null"].concat(root.encrypt ? ["--encrypt"].concat(root.hasChip ? ["--tpm"] : []) : [])
        stdout: SplitParser { onRead: l => root.handle(l, "start") }
        stderr: StdioCollector { id: startErr }
        onExited: code => {
            root.copyState = code === 0 ? "done" : "failed"
            if (code === 0) { root.copyPct = 100; root.tCopyEnd = root.tick; if (!root.copyTime) root.copyTime = root.elapsed }
            else {
                if (root.errorText === "") root.errorText = startErr.text || i18n.tr("Copying stopped unexpectedly (code %1).").arg(code)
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
            if (code === 0) { root.tEnd = root.tick; root.installed = true; return }   // the mark lands, then Done
            if (root.errorText === "") root.errorText = finishErr.text || i18n.tr("The last step stopped unexpectedly (code %1).").arg(code)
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
        tCopy0 = tick; tCopyEnd = -1; tInstall = -1; tEnd = -1
        elapsed = 0; copyPct = 0; copyBytes = 0; copyTotal = 0; rateT0 = -1; rateSamples = []; copyTime = 0
        startIdx = -1; finishIdx = -1; details = ({}); errorText = ""
        if (chipChecked) startCopy.running = true
        else copyWaitsForChip = true
        page = 3
    }
    function install() {
        if (!accountOk || !wallsOk || !weatherOk) return
        accountFile.setText(JSON.stringify({
            username: userName, fullname: fullName.trim(), password: password,
            unlock: encrypt ? unlock : "password", pin: usesPin ? pin : "",
            hostname: hostName, timezone: timezone, keymap: keymap,
            weather: weather,   // "location" without a place: only a test install; finish looks it up
            weathercity: weather === "city" ? weatherCity.trim() : "",
            weatherplace: weather === "location" && weatherPlace ? JSON.stringify(weatherPlace) : "",
            walls: wallsKept.map(w => w.id).join(" "),
            countme: shareCountme ? "1" : "", brewanalytics: shareBrew ? "1" : "", netcheck: netCheck ? "1" : "",
            light: lightMode ? "1" : "", from: comingFrom, scroll: scrollStyle, mousenatural: mouseNatural ? "1" : "",
            cmdcopy: comingFrom === "mac" && cmdCopy ? "1" : "",
            notch: screenNotch ? "1" : "",
            ramsaver: ramSaver ? "1" : "",
            fastfetch: fastfetch ? "1" : "",
            lang: uiLang !== "en" ? uiLang : "",
            avatar: avatar
        }))
        password = ""; password2 = ""   // the backend has it now; keep no copy in memory
        tInstall = tick
        page = 4
        finish.running = true
    }
    function tryAgain() {
        copyState = "idle"; installed = false; errorText = ""
        startIdx = -1; finishIdx = -1; details = ({})
        // the last try's key and Secure Boot step belong to a disk that's erased again
        recoveryKey = ""; keySaved = false; mokQueued = false; mokSeen = false
        page = 1
    }
    Timer { interval: 1000; repeat: true; running: root.copyState === "running" || (root.page === 4 && !root.installed); onTriggered: root.elapsed++ }
    Timer { id: tryQuit; interval: 1200; onTriggered: Qt.quit() }

    // ---- Unattended test install (tests only) ---------------------------------
    // A test VM started by scripts/run-vm.sh with VM_AUTOINSTALL passes answers through
    // QEMU's fw_cfg, which no USB stick, disk or network can set; `oni-install autoinstall`
    // reads and checks them. With answers, the wizard clicks through by itself: it sets
    // what the screens would, then the same confirmErase() and install(), so the backend
    // gets the same account.json as from a person. Without answers (every real install)
    // nothing here runs. No text on screen; English log lines only (console.warn, so the
    // journal shows them). docs/MAINTAINING.md -> Installer ISO.
    property var auto: null
    property int autoStage: 0           // 0 loading, 1 copy started, 2 installing, 3 stopped
    property int autoTicks: 0
    property int autoMark: 0
    Process {
        id: autoAnswers
        command: ["sudo", "-n", root.backend, "autoinstall"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const a = JSON.parse(text)
                    if (a && a.disk) { root.auto = a; root.langOpen = false; console.warn("autoinstall: test answers for " + a.disk) }
                } catch (e) {}
            }
        }
        stderr: StdioCollector { onStreamFinished: if (text.trim() !== "") console.warn(text.trim()) }
    }
    Timer {
        interval: 1000; repeat: true
        running: root.auto !== null && root.autoStage < 3
        onTriggered: root.autoStep()
    }
    Timer { id: autoReboot; interval: 5000; onTriggered: Quickshell.execDetached(["systemctl", "reboot"]) }
    function autoStop(why) { console.warn("autoinstall: stopped: " + why); autoStage = 3 }
    function autoStep() {
        const a = auto
        autoTicks++
        if (autoStage === 0) {
            // Wait for what the screens list (disks, wallpapers) and a few
            // network checks, about as long as a person takes; at most a minute
            const d = disks.filter(x => x.path === a.disk)
            const loaded = d.length === 1 && wallList.length > 0
            if (autoTicks < 8 || (!loaded && autoTicks < 60)) return
            if (d.length !== 1) return autoStop("disk " + a.disk + " isn't in the list")
            setKeymap(a.keymap); kbPicked = true
            if (a.timezone !== "") { timezone = a.timezone; tzPicked = true }
            fullName = a.fullname; userName = a.username; userNameEdited = true
            avatar = a.avatar
            if (a.hostname !== "") hostName = a.hostname
            root.password = a.password; password2 = a.password
            weather = a.weather; weatherCity = a.weathercity
            shareCountme = a.countme; shareBrew = a.brewanalytics; netCheck = a.netcheck
            if (a.walls !== "all") {
                const off = {}
                for (const w of wallChoices) if (a.walls.indexOf(w.id) < 0) off[w.id] = true
                wallsOff = off
            }
            lightMode = a.light; pickFrom(a.from); naturalPick = a.naturalscroll; mousePick = a.mousenatural; cmdCopyPick = a.cmdcopy; screenNotch = a.notch
            if (a.ramsaver !== null) ramSaverPick = a.ramsaver
            fastfetch = a.fastfetch
            if (a.lang !== "") setLang(a.lang)
            encrypt = a.encrypt
            unlock = a.unlock; pin = a.pin; pin2 = a.pin
            disk = d[0]
            if (!accountOk || !wallsOk || !weatherOk) return autoStop("the answers don't fill the account screen")
            console.warn("autoinstall: erasing " + a.disk + (encrypt ? ", encrypted" : "") + ", online " + online)
            confirmErase()
            autoStage = 1
        } else if (autoStage === 1) {
            if (copyState === "failed" || page === 6) return autoStop("the copy failed")
            // finish waits for the copy, once start has begun (its first step)
            if (startIdx < 0 && copyState !== "done") return
            install()
            autoStage = 2; autoMark = autoTicks
        } else if (autoStage === 2) {
            if (page === 6) return autoStop("the install failed")
            if (!installed) { autoMark = autoTicks; return }
            // The mark's landing turns the page to Done; without it, go on after 30 s
            if (page !== 5 && autoTicks - autoMark < 30) return
            autoStage = 3
            console.warn("autoinstall: installed" + (a.reboot ? ", restarting" : ""))
            if (a.reboot) autoReboot.start()
        }
    }

    // Each page puts the keyboard on its main action. The erase page starts on Back,
    // so Enter alone never erases a disk.
    onPageChanged: {
        focusTimer.start()
        langOpen = false
        if (page !== 0 && tChoices0 < 0) tChoices0 = tick
        watchStick()
        if (page === 1 && !listDisks.running) listDisks.running = true
        if (page === 9 && !camCheck.running) camCheck.running = true
        else if (page !== 9) qrOn = false
    }
    Timer {
        id: focusTimer; interval: 280
        onTriggered: {
            if (root.page === 0) {
                installBtn.forceActiveFocus()
                // Open the language list once, the detected language picked and focused: Enter keeps it
                if (!root.langAsked && root.auto === null) { root.langAsked = true; root.langOpen = true }
            }
            else if (root.page === 1) {
                if (!root.disk) { const own = root.disks.filter(d => !d.removable); if (own.length === 1) root.disk = own[0] }
                // Next waits for the password when encrypting: start there, not on a dead button
                if (!root.encrypt || root.passOk) nextBtn.forceActiveFocus(); else diskPass.focusIt()
            }
            else if (root.page === 2) backBtn.forceActiveFocus()
            else if (root.page === 3) nameField.focusIt()
            else if (root.page === 13) styleNext.forceActiveFocus()
            else if (root.page === 9) netNext.forceActiveFocus()
            else if (root.page === 7) { wallFlick.contentY = 0; wallAll.forceActiveFocus() }
            else if (root.page === 8) wLoc.forceActiveFocus()
            else if (root.page === 5) restartBtn.forceActiveFocus()
            else if (root.page === 6) againBtn.forceActiveFocus()
        }
    }
    Component.onCompleted: { autoLang = langOf(i18n.locale); newHostName(); focusTimer.start() }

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

        // Header: logo, name, steps. Each step is an icon in a circle; the step you're on
        // shows its name, the others on hover. Icons only, so every step fits on one line.
        RowLayout {
            id: header
            readonly property bool tight: width < 900   // small screens: no name, shorter lines
            LayoutMirroring.enabled: i18n.rtl; LayoutMirroring.childrenInherit: true
            // topMargin: room for a camera notch, always assumed (owner, 2026-12-01); the tallest
            // MacBook notch is about 74 px at 1x
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 36; topMargin: 80 }
            z: 2                                        // step names on hover go over the page
            spacing: 14
            Image {
                source: "file:///usr/share/oni-blue/logo/oni-blue-mark-on-dark.svg"
                sourceSize.width: 40; sourceSize.height: 40
                Layout.preferredWidth: 40; Layout.preferredHeight: 40
            }
            Text { visible: !header.tight; text: "ONI BLUE"; color: root.cream; font.family: root.nameFamily; font.pixelSize: 22; font.letterSpacing: 0.44 }
            Item { Layout.fillWidth: true }
            Repeater {
                id: stepsRep
                // Each step: its name, its icon and its pages
                readonly property var steps: [
                    { t: i18n.tr("Welcome"), i: "hand-waving", p: [0] }, { t: i18n.tr("Disk"), i: "hard-drives", p: [1, 2] },
                    { t: i18n.tr("Account"), i: "user-circle", p: [3] },
                    { t: i18n.tr("Style"), i: "palette", p: [13] }, { t: i18n.tr("Wallpapers"), i: "images", p: [7] },
                    { t: i18n.tr("Internet"), i: "wifi-high", p: [9] },
                    { t: i18n.tr("Privacy"), i: "shield-check", p: [8] }, { t: i18n.tr("Install"), i: "download-simple", p: [4, 6] }
                ]
                readonly property int stepOf: {
                    if (root.page === 5) return steps.length          // done: every step ticked
                    for (let i = 0; i < steps.length; i++) if (steps[i].p.indexOf(root.page) >= 0) return i
                    return 0
                }
                model: steps
                delegate: RowLayout {
                    id: st
                    required property int index
                    required property var modelData
                    readonly property bool done: index < stepsRep.stepOf
                    readonly property bool now: index === stepsRep.stepOf
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 36; Layout.preferredHeight: 36
                        radius: 18
                        color: st.now ? root.blue : st.done ? Qt.rgba(0.31, 0.55, 0.96, 0.18) : (stHover.hovered ? root.panel2 : root.panel)
                        border.color: st.now ? root.blue : st.done ? Qt.rgba(0.31, 0.55, 0.96, 0.6) : root.line
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: 220 } }
                        Accessible.role: Accessible.StaticText
                        Accessible.name: st.modelData.t
                        // A soft ring around the step you're on
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width + 10; height: width; radius: width / 2
                            color: "transparent"; border.color: Qt.rgba(0.31, 0.55, 0.96, 0.3); border.width: 2
                            opacity: st.now ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 220 } }
                        }
                        Icon {
                            anchors.centerIn: parent
                            name: st.modelData.i; size: 19
                            color: st.now ? root.night : st.done ? root.blue : root.muted
                            fill: st.now ? 0.3 : 0.2
                        }
                        // Without the icon font: the step's number
                        Text {
                            visible: !root.hasDuo
                            anchors.centerIn: parent
                            text: st.index + 1
                            color: st.now ? root.night : root.muted
                            font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold
                        }
                        HoverHandler { id: stHover }
                        // The step's name on hover (the step you're on shows it already)
                        Rectangle {
                            visible: stHover.hovered && !st.now
                            anchors { top: parent.bottom; topMargin: 10; horizontalCenter: parent.horizontalCenter }
                            width: tipT.implicitWidth + 20; height: 26; radius: 13
                            color: root.panel2; border.color: root.line
                            Text { id: tipT; anchors.centerIn: parent; text: root.named(st.modelData.t); textFormat: root.fmt(text); color: root.cream; font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                    }
                    Text {
                        visible: st.now
                        text: st.modelData.t
                        color: root.cream; font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold
                    }
                    Rectangle {
                        visible: st.index < stepsRep.count - 1
                        Layout.preferredWidth: header.tight ? 8 : 18; Layout.preferredHeight: 2
                        radius: 1
                        color: st.done ? root.blue : root.line
                        Behavior on color { ColorAnimation { duration: 220 } }
                    }
                }
            }
        }

        // Pages
        Item {
            id: pages
            anchors { top: header.bottom; bottom: footer.top; left: parent.left; right: parent.right }
            LayoutMirroring.enabled: i18n.rtl; LayoutMirroring.childrenInherit: true
            // Pages are laid out on a 1040-wide stage. Room to spare (a big screen at scale 1):
            // the stage, text and all, grows up to 1.4 times, so everything is easier to see
            // and hit (owner, 2026-12-03). The header and footer keep their size.
            Item {
                id: stage
                anchors.centerIn: parent
                width: Math.min((parent.width - 80) / scale, 1040)
                height: Math.min((parent.height - 30) / scale, 820)
                scale: root.zoom

                // 0 — Welcome
                Page {
                    pages: [0]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 18
                        Item { Layout.fillHeight: true }
                        OniMark {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 112; Layout.preferredHeight: 112
                            mode: "boot"
                        }
                        Title { text: root.named(i18n.tr("Welcome to ONI BLUE")); Layout.alignment: Qt.AlignHCenter }
                        Sub { text: i18n.tr("A calm, fast desktop that looks after itself. Installing takes a few minutes and needs no internet."); Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560 }
                        Item { height: 4 }
                        // Where in the world: language, keyboard and time zone together, each
                        // labeled with what it sets (owner, 2026-12-03). The language is the
                        // installer's and the installed system's; the keyboard is how the
                        // person's keys type. Each list opens under its button.
                        ColumnLayout {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 520
                            spacing: 14
                            Labeled {
                                Layout.fillWidth: true
                                label: i18n.tr("Language"); icon: "globe"
                                hint: root.named(i18n.tr("For this installer, and for ONI BLUE once it's installed."))
                                Btn {
                                    id: langBtn
                                    Layout.fillWidth: true
                                    text: root.langName(root.langNow)
                                    iconAfter: root.langOpen ? "caret-up" : "caret-down"
                                    ghost: true
                                    Accessible.name: i18n.tr("Language") + ": " + text
                                    onPicked: { root.kbOpen = false; root.tzOpen = false; root.langOpen = !root.langOpen }
                                }
                            }
                            // It follows the language until the person picks a layout
                            Labeled {
                                Layout.fillWidth: true
                                label: i18n.tr("Keyboard"); icon: "keyboard"
                                hint: root.named(i18n.tr("How your keys type, here and in ONI BLUE. Try it in the box."))
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10
                                    Btn {
                                        id: kbBtn
                                        text: root.keymapName(root.keymap)
                                        iconAfter: root.kbOpen ? "caret-up" : "caret-down"
                                        ghost: true
                                        Accessible.name: i18n.tr("Keyboard") + ": " + text
                                        onPicked: { root.langOpen = false; root.tzOpen = false; root.kbOpen = !root.kbOpen }
                                    }
                                    Field { Layout.fillWidth: true; placeholder: i18n.tr("Try your keyboard here") }
                                }
                            }
                            Labeled {
                                Layout.fillWidth: true
                                label: i18n.tr("Time zone"); icon: "clock"
                                hint: i18n.tr("Sets the clock. Pick the one whose time matches yours.")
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
                                        Icon { name: "globe-hemisphere-west"; size: 19; color: root.blue }
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.zoneName(root.timezone)
                                            elide: Text.ElideRight
                                            color: root.cream; font.family: root.font; font.pixelSize: 15
                                        }
                                        Text { text: root.zoneTime(root.timezone); color: root.blue; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                                        Icon { name: root.tzOpen ? "caret-up" : "caret-down"; size: 16; color: root.muted }
                                    }
                                    MouseArea { id: tzba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.tzOpen = !root.tzOpen }
                                }
                            }
                        }
                        Item { height: 2 }
                        Later { Layout.alignment: Qt.AlignHCenter; Layout.fillWidth: false; text: i18n.tr("You can change the language, keyboard and time zone later in Settings.") }
                        Item { Layout.fillHeight: true }
                    }
                }

                // 1 — Disk
                // The disk, and how it unlocks. The picked way is drawn on the right
                // (UnlockFlow): what you type at start-up, then at the login screen. The PIN
                // is typed here; the password, on the Account screen.
                Page {
                    pages: [1]
                    wide: true
                    RowLayout {
                        anchors.fill: parent
                        spacing: 32
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 16
                            Title { icon: "hard-drives"; text: root.named(i18n.tr("Where should ONI BLUE go?")) }
                            Sub { text: i18n.tr("Pick the disk inside this computer. The drive you started from isn't listed.") }
                            // Three disks show, then the list scrolls: a computer with many
                            // disks never pushes the encryption choice off the screen
                            Item {
                                visible: root.disks.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.min(root.disks.length, 3) * 112 - 8
                                clip: true
                                Flickable {
                                    id: diskFlick
                                    anchors { fill: parent; rightMargin: diskFlick.contentHeight > diskFlick.height ? 14 : 0 }
                                    contentHeight: diskCol.implicitHeight
                                    boundsBehavior: Flickable.StopAtBounds
                                    Column {
                                        id: diskCol
                                        width: diskFlick.width
                                        spacing: 8
                                        Repeater {
                                            model: root.disks
                                            delegate: Rectangle {
                                                id: dk
                                                required property var modelData
                                                readonly property bool picked: root.disk !== null && root.disk.path === modelData.path
                                                width: diskCol.width
                                                height: 104; radius: 16
                                                color: picked ? Qt.rgba(0.31, 0.55, 0.96, 0.16) : (dka.containsMouse ? root.panel2 : root.panel)
                                                border.color: activeFocus ? root.cream : (picked ? root.blue : root.line)
                                                border.width: 2
                                                activeFocusOnTab: true
                                                onActiveFocusChanged: if (activeFocus) {
                                                    if (y < diskFlick.contentY) diskFlick.contentY = y
                                                    else if (y + height > diskFlick.contentY + diskFlick.height) diskFlick.contentY = y + height - diskFlick.height
                                                }
                                                Keys.onReturnPressed: root.disk = dk.modelData
                                                Keys.onSpacePressed: root.disk = dk.modelData
                                                Behavior on color { ColorAnimation { duration: 140 } }
                                                RowLayout {
                                                    anchors { fill: parent; leftMargin: 22; rightMargin: 22 }
                                                    spacing: 18
                                                    Badge { icon: dk.modelData.removable ? "usb" : "hard-drive"; size: 48; tint: dk.picked ? root.blue : root.muted }
                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 3
                                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.said(dk.modelData.model); color: root.cream; font.family: root.font; font.pixelSize: 18; font.weight: Font.DemiBold }
                                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: [root.mediaName(dk.modelData), root.human(dk.modelData.size), dk.modelData.path].join("  ·  "); color: root.muted; font.family: root.font; font.pixelSize: 14 }
                                                        // What's on it, so two disks can be told apart (owner, 2026-12-02)
                                                        Row {
                                                            spacing: 6
                                                            Repeater {
                                                                model: root.diskTags(dk.modelData)
                                                                Rectangle {
                                                                    required property var modelData
                                                                    height: 22; radius: 11; width: tagT.implicitWidth + 18
                                                                    color: modelData.os ? Qt.rgba(0.96, 0.71, 0.31, 0.14) : "transparent"
                                                                    border.color: modelData.os ? Qt.rgba(0.96, 0.71, 0.31, 0.6) : root.line
                                                                    Text { id: tagT; anchors.centerIn: parent; text: parent.modelData.t; color: parent.modelData.os ? root.warn : root.muted; font.family: root.font; font.pixelSize: 12 }
                                                                }
                                                            }
                                                        }
                                                    }
                                                    Icon { visible: dk.picked; name: "check-circle"; size: 28; color: root.blue }
                                                }
                                                MouseArea { id: dka; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.disk = dk.modelData }
                                            }
                                        }
                                    }
                                }
                                ScrollTrack { flick: diskFlick }
                            }
                            Text {
                                visible: root.disks.length === 0
                                textFormat: root.fmt(text)
                                text: root.named(listDisks.running ? i18n.tr("Looking for disks…") : i18n.tr("No disk big enough was found. ONI BLUE needs one of at least 30 GB."))
                                color: root.muted; font.family: root.font; font.pixelSize: 16
                            }
                            Item { height: 4 }
                            Label { icon: "lock-key"; text: i18n.tr("Encrypt the disk"); font.pixelSize: 16 }
                            GridLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false          // cards of a row share its height, nothing more
                                columns: 2; columnSpacing: 10; rowSpacing: 10
                                Repeater {
                                    model: root.unlockChoices
                                    delegate: Rectangle {
                                        id: uc
                                        required property var modelData
                                        readonly property bool picked: root.unlockMode === modelData.k
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        Layout.fillHeight: true
                                        implicitHeight: Math.max(64, ucl.implicitHeight + 20); radius: 12
                                        color: picked ? Qt.rgba(0.31, 0.55, 0.96, 0.16) : (uca.containsMouse ? root.panel2 : root.panel)
                                        border.color: activeFocus ? root.cream : (picked ? root.blue : root.line)
                                        border.width: 2
                                        activeFocusOnTab: true
                                        Keys.onReturnPressed: root.pickUnlock(uc.modelData.k)
                                        Keys.onSpacePressed: root.pickUnlock(uc.modelData.k)
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        RowLayout {
                                            id: ucl
                                            anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 10; leftMargin: 14; rightMargin: 14 }
                                            spacing: 12
                                            Icon { name: uc.picked ? "check-circle" : uc.modelData.icon; size: 24; color: uc.picked ? root.blue : root.muted; Layout.alignment: Qt.AlignTop }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Text { text: uc.modelData.t; color: root.cream; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                                Text { text: uc.modelData.d; color: root.muted; font.family: root.font; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                            }
                                        }
                                        MouseArea { id: uca; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pickUnlock(uc.modelData.k) }
                                    }
                                }
                            }
                            // The password, right under the choice (owner, 2026-12-02): it
                            // unlocks the disk and is the account's too
                            PassFields { id: diskPass; visible: root.encrypt; Layout.fillWidth: true }
                            Item { Layout.fillHeight: true }
                            // At the bottom, where every screen says what can change later
                            // (owner, 2026-12-03; was next to the choices)
                            Later { final: true; text: i18n.tr("Encryption can't be turned on or off after the install. Your password and PIN can be changed any time.") }
                        }
                        UnlockFlow {
                            Layout.preferredWidth: 320
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 4
                        }
                    }
                }

                // 2 — Confirm
                Page {
                    pages: [2]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 18
                        Item { Layout.fillHeight: true }
                        Badge { icon: "warning"; tint: root.warn; size: 96; Layout.alignment: Qt.AlignHCenter }
                        Title { text: i18n.tr("Erase %1?").arg(root.disk ? root.said(root.disk.model) : ""); Layout.alignment: Qt.AlignHCenter }
                        Sub {
                            Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560
                            text: i18n.tr("Everything on this %1 disk will be erased, including Windows or any other system on it. This can't be undone, so copy anything you want to keep first.").arg(root.disk ? root.human(root.disk.size) : "")
                        }
                        Sub {
                            Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter
                            text: !root.encrypt ? i18n.tr("The disk won't be encrypted, so anyone who has it can read your files.")
                                : i18n.tr("Your files will be encrypted. Only your password can unlock them.")
                        }
                        // Graphics: when another ONI BLUE image fits this PC better
                        RowLayout {
                            visible: root.gfxNote !== ""
                            Layout.alignment: Qt.AlignHCenter; Layout.maximumWidth: 560; Layout.topMargin: 6
                            spacing: 12
                            Icon { Layout.alignment: Qt.AlignTop; name: "desktop"; size: 22 }
                            Sub {
                                Layout.fillWidth: true
                                textFormat: root.fmt(text)
                                text: root.named(root.gfxNote)
                            }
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
                            Title { icon: "user-circle"; text: i18n.tr("Make your account") }
                            Sub { text: i18n.tr("You're in charge of this computer: you can install apps and change any setting.") + (root.encrypt ? " " + i18n.tr("Your password also unlocks the disk each time it starts.") : "") }
                            Item { height: 2 }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 16
                                Labeled {
                                    Layout.fillWidth: true
                                    label: i18n.tr("Your name"); icon: "user"
                                    hint: i18n.tr("Shown on the login and lock screens.")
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
                                    label: i18n.tr("Username"); icon: "identification-card"
                                    hint: root.userName !== "" && !root.userFree ? i18n.tr("The system already uses this name. Pick another one.")
                                        : root.userName !== "" && !root.userOk ? i18n.tr("Use small letters, numbers, - or _, and start with a letter.") : i18n.tr("A short name for your home folder and the terminal.")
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
                            // Encrypted: the Disk screen took the password; here it shows as set,
                            // with Change (the same fields). Not encrypted: chosen here.
                            RowLayout {
                                visible: root.encrypt && !root.passEdit
                                Layout.fillWidth: true
                                spacing: 10
                                Icon { name: "lock-key"; size: 18; color: root.blue }
                                Text {
                                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                                    text: i18n.tr("Your password is the one you chose for start-up. It logs you in too.")
                                    color: root.muted; font.family: root.font; font.pixelSize: 14
                                }
                                Chip { icon: "pencil-simple"; text: i18n.tr("Change"); onPicked: { root.passEdit = true; acctPass.focusIt() } }
                            }
                            PassFields { id: acctPass; visible: !root.encrypt || root.passEdit; Layout.fillWidth: true }
                            // The login-screen PIN, here since 2026-12-02 (owner): the Disk
                            // screen took the password, this screen takes the PIN
                            RowLayout {
                                visible: root.usesPin
                                Layout.fillWidth: true
                                spacing: 16
                                Labeled {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    Layout.alignment: Qt.AlignTop
                                    label: i18n.tr("Your PIN for the login screen")
                                    icon: "lock-simple"
                                    hint: i18n.tr("4 to 12 digits. It logs you in and unlocks the screen once your password was typed at start-up.")
                                    Field {
                                        id: pinField
                                        Layout.fillWidth: true; secret: true; mono: true
                                        text: root.pin
                                        placeholder: i18n.tr("Digits only")
                                        revealed: root.showPin; sharedReveal: true
                                        onRevealClicked: root.showPin = !root.showPin
                                        bad: root.pin !== "" && root.pin.length < 4
                                        // A space, a letter or a 13th digit would show as a dot that
                                        // isn't in the PIN: the field shows only what counts
                                        onEdited: t => { root.pin = t.replace(/[^0-9]/g, "").slice(0, 12); if (text !== root.pin) text = root.pin }
                                        onAccepted: focusNext()
                                    }
                                }
                                Labeled {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    Layout.alignment: Qt.AlignTop
                                    label: i18n.tr("Type it again"); icon: "lock-simple"
                                    hint: root.pin2 === "" ? i18n.tr("Your password always works too. A fingerprint can be added after the install.")
                                        : (root.pin2 === root.pin ? "✓ " + i18n.tr("They match.") : i18n.tr("They don't match yet."))
                                    hintWarn: root.pin2 !== "" && root.pin2 !== root.pin
                                    Field {
                                        Layout.fillWidth: true; secret: true; mono: true
                                        text: root.pin2
                                        placeholder: i18n.tr("Same PIN")
                                        revealed: root.showPin; sharedReveal: true
                                        onRevealClicked: root.showPin = !root.showPin
                                        bad: root.pin2 !== "" && root.pin2 !== root.pin
                                        onEdited: t => { root.pin2 = t.replace(/[^0-9]/g, "").slice(0, 12); if (text !== root.pin2) text = root.pin2 }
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
                                    label: i18n.tr("Computer name"); icon: "desktop"
                                    hint: root.hostOk ? i18n.tr("How other devices on your network see it. Change it if you like.") : i18n.tr("Use only letters, numbers and -.")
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
                                        Chip { tabStop: false; icon: "dice-five"; text: i18n.tr("Shuffle"); onPicked: root.newHostName() }
                                    }
                                }
                            }
                            PrivacyNote { Layout.topMargin: 6; text: root.named(i18n.tr("Other devices on your network (Wi-Fi at home, work or a café) see your computer name. ONI BLUE picks a random one, so it doesn't include your name unless you type it in.")) }
                            Item { Layout.fillHeight: true }
                            Later { final: true; text: i18n.tr("Your username can't be changed after the install. The rest can, any time.") }
                        }

                        // Right: the login screen as it will look, and the picture under it
                        // (owner, 2026-12-03: two balanced columns, nothing shrinks)
                        ColumnLayout {
                            Layout.preferredWidth: 344; Layout.minimumWidth: 344   // four pictures across
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 4
                            spacing: 14
                            // Preview: how the login screen will look
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: pv.implicitHeight + 44
                                radius: 20
                                color: root.panel
                                border.color: root.line
                                ColumnLayout {
                                    id: pv
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 22 }
                                    spacing: 10
                                    Cap { text: i18n.tr("How it will look"); color: root.blue }
                                    Cap { text: i18n.tr("Login screen") }
                                    RowLayout {
                                        spacing: 14
                                        Face { size: 60; pic: root.avatar; who: root.fullName }
                                        ColumnLayout {
                                            spacing: 4
                                            Text {
                                                Layout.maximumWidth: 200; elide: Text.ElideRight
                                                text: root.fullName.trim() || i18n.tr("Your name")
                                                color: root.fullName.trim() ? root.cream : root.dim
                                                font.family: root.font; font.pixelSize: 17; font.weight: Font.DemiBold
                                            }
                                            // The field the login screen asks for, as the Disk step's
                                            // unlock picked it (UnlockFlow): the PIN for "pin"; for
                                            Rectangle {
                                                readonly property bool pinNow: root.unlockMode === "pin"
                                                readonly property string typed: pinNow ? root.pin : root.password
                                                width: 150; height: 26; radius: 13
                                                color: root.night; border.color: pinNow ? Qt.rgba(0.31, 0.55, 0.96, 0.7) : root.line
                                                Text { anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 12 } text: "•".repeat(Math.min(12, parent.typed.length)) || (parent.pinNow ? i18n.tr("PIN") : i18n.tr("Password")); color: parent.typed ? root.cream : root.dim; font.family: root.font; font.pixelSize: 12 }
                                            }
                                        }
                                    }
                                }
                            }
                            // Account picture: a grid four rows high that scrolls; arrows or a click pick
                            ColumnLayout {
                                Layout.fillWidth: true
                                visible: root.avatarList.length > 0
                                spacing: 6
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10
                                    Label { icon: "user-circle"; text: i18n.tr("Your picture") }
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                        text: root.avatarName(root.avatar)
                                        color: root.muted; font.family: root.font; font.pixelSize: 14
                                    }
                                    Chip { tabStop: false; icon: "dice-five"; text: i18n.tr("Shuffle"); onPicked: root.shuffleAvatar() }
                                }
                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 4 * 80
                                    GridView {
                                        id: avGrid
                                        anchors { fill: parent; rightMargin: avGrid.contentHeight > avGrid.height ? 14 : 0 }
                                        clip: true
                                        cellHeight: 80
                                        cellWidth: width / Math.max(1, Math.floor(width / 80))
                                        model: root.avatarList
                                        boundsBehavior: Flickable.StopAtBounds
                                        activeFocusOnTab: true
                                        currentIndex: -1
                                        highlightFollowsCurrentItem: false
                                        Accessible.role: Accessible.List
                                        Accessible.name: i18n.tr("Your picture")
                                        function sync() {
                                            const i = root.avatarList.findIndex(a => a.id === root.avatar)
                                            if (currentIndex !== i) currentIndex = i
                                            if (i >= 0) positionViewAtIndex(i, GridView.Contain)
                                        }
                                        // Arrow keys move the pick, like radio buttons
                                        onCurrentIndexChanged: if (activeFocus && currentIndex >= 0) root.avatar = root.avatarList[currentIndex].id
                                        onActiveFocusChanged: if (activeFocus) { sync(); if (currentIndex < 0) currentIndex = 0 }
                                        onCountChanged: sync()
                                        onCellWidthChanged: sync()     // the columns change once the page has its width
                                        Connections { target: root; function onAvatarChanged() { avGrid.sync() } }
                                        Keys.onReturnPressed: root.accountOk ? root.accountNext() : nextItemInFocusChain().forceActiveFocus()
                                        delegate: Item {
                                            id: av
                                            required property var modelData
                                            required property int index
                                            readonly property bool picked: root.avatar === modelData.id
                                            width: avGrid.cellWidth; height: avGrid.cellHeight
                                            Accessible.role: Accessible.RadioButton
                                            Accessible.name: i18n.tr(modelData.name)
                                            Accessible.checked: picked
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 76; height: 76; radius: 38
                                                color: "transparent"
                                                border.width: av.picked ? 3 : 2
                                                border.color: av.picked ? (avGrid.activeFocus ? root.cream : root.blue) : (ava.containsMouse ? root.line : "transparent")
                                                Behavior on border.color { ColorAnimation { duration: 140 } }
                                            }
                                            Face { anchors.centerIn: parent; size: 64; pic: av.modelData.id }
                                            Rectangle {
                                                visible: av.picked
                                                x: parent.width / 2 + 18; y: parent.height / 2 + 18
                                                width: 20; height: 20; radius: 10
                                                color: root.blue; border.color: root.night; border.width: 2
                                                Tick { anchors.centerIn: parent; font.pixelSize: 10 }
                                            }
                                            MouseArea {
                                                id: ava
                                                anchors.fill: parent
                                                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.avatar = av.modelData.id
                                            }
                                        }
                                    }
                                    ScrollTrack { flick: avGrid }
                                }
                            }
                        }
                    }
                }

                // 13 — Your style: the computer the person knows (and the switches that come
                // with it), light or dark, and this computer's own extras, kept apart.
                // Keys, gestures and scrolling come from the Presets engine (ONI-178); the
                // first login applies them through DMS. Nothing here is privacy-related.
                Page {
                    pages: [13]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Title { icon: "palette"; text: i18n.tr("Your style") }
                        Sub { text: i18n.tr("Pick a look, and the computer you know best. Shortcuts, touchpad gestures and scrolling will work the way your hands expect.") }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.topMargin: 4
                            spacing: 28
                            // Where you're coming from, and what comes with that pick
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 3
                                Layout.alignment: Qt.AlignTop
                                spacing: 10
                                Label { icon: "keyboard"; text: i18n.tr("Where are you coming from?") }
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 3; rowSpacing: 10; columnSpacing: 10
                                    Repeater {
                                        model: root.fromChoices
                                        delegate: Rectangle {
                                            id: fc
                                            required property var modelData
                                            readonly property bool picked: root.comingFrom === modelData.id
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            Layout.fillHeight: true
                                            implicitHeight: fcl.implicitHeight + 24; radius: 16
                                            color: picked ? Qt.rgba(0.31, 0.55, 0.96, 0.16) : (fca.containsMouse ? root.panel2 : root.panel)
                                            border.color: activeFocus ? root.cream : (picked ? root.blue : root.line)
                                            border.width: 2
                                            activeFocusOnTab: true
                                            Keys.onReturnPressed: root.pickFrom(fc.modelData.id)
                                            Keys.onSpacePressed: root.pickFrom(fc.modelData.id)
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            RowLayout {
                                                id: fcl
                                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; rightMargin: 34 }
                                                spacing: 12
                                                Badge { icon: fc.modelData.i; size: 38; tint: fc.picked ? root.blue : root.muted; Layout.alignment: Qt.AlignTop }
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2
                                                    Text { text: fc.modelData.t; color: root.cream; font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold }
                                                    Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: fc.modelData.d; color: root.muted; font.family: root.font; font.pixelSize: 12 }
                                                }
                                            }
                                            Icon { visible: fc.picked; name: "check-circle"; size: 20; color: root.blue; anchors { right: parent.right; top: parent.top; margins: 10 } }
                                            MouseArea { id: fca; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pickFrom(fc.modelData.id) }
                                        }
                                    }
                                }
                                // What comes with the pick: each switch starts the way the pick
                                // says (the tags), and keeps the person's flip
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: withPick.implicitHeight + 20
                                    radius: 16
                                    color: Qt.rgba(0.31, 0.55, 0.96, 0.06)
                                    border.color: Qt.rgba(0.31, 0.55, 0.96, 0.45)
                                    ColumnLayout {
                                        id: withPick
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10; leftMargin: 14; rightMargin: 14 }
                                        spacing: 2
                                        Cap { text: i18n.tr("Comes with your pick"); color: root.blue; Layout.topMargin: 2; Layout.bottomMargin: 2 }
                                        // Touchpad and mouse wheel apart, as Windows and macOS keep them
                                        // (owner, 2026-12-02); both work at once here (liveScroll)
                                        OptRow {
                                            title: i18n.tr("Touchpad: the page moves with your fingers"); icon: "hand-pointing"; tags: ["windows", "mac", "gnome"]
                                            text: i18n.tr("Like on a phone. Windows, Mac and GNOME laptops do it too.")
                                            on: root.naturalScroll; onPicked: root.naturalPick = !root.naturalScroll
                                        }
                                        OptRow {
                                            title: i18n.tr("Mouse wheel: reversed, like a Mac"); icon: "mouse-scroll"; tags: ["mac"]
                                            text: i18n.tr("The page moves the way the wheel turns. Windows and GNOME leave it off.")
                                            on: root.mouseNatural; onPicked: root.mousePick = !root.mouseNatural
                                        }
                                        OptRow {
                                            // Always shown (owner, 2026-12-02); it works with the Mac keys only
                                            title: i18n.tr("Use ⌘ in apps, like a Mac"); icon: "command"; tags: ["mac"]
                                            enabled: root.comingFrom === "mac"
                                            text: root.comingFrom === "mac" ? i18n.tr("⌘C, ⌘V, ⌘Z and the rest go to the app. On a PC keyboard, ⌘ is the key with the Windows logo.")
                                                : i18n.tr("Only with the Mac keys: pick Mac above.")
                                            on: root.cmdCopy && root.comingFrom === "mac"; onPicked: root.cmdCopyPick = !root.cmdCopy
                                        }
                                    }
                                }
                            }
                            // Light or dark, and this computer's own extras: not part of any pick
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 2
                                Layout.alignment: Qt.AlignTop
                                spacing: 10
                                Label { icon: "circle-half"; text: i18n.tr("Light or dark") }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { light: false, t: i18n.tr("Dark"), i: "moon" },
                                            { light: true, t: i18n.tr("Light"), i: "sun" }
                                        ]
                                        delegate: Rectangle {
                                            id: lk
                                            required property var modelData
                                            readonly property bool picked: root.lightMode === modelData.light
                                            readonly property bool lt: modelData.light
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            implicitHeight: 142; radius: 16
                                            color: picked ? Qt.rgba(0.31, 0.55, 0.96, 0.16) : (lka.containsMouse ? root.panel2 : root.panel)
                                            border.color: activeFocus ? root.cream : (picked ? root.blue : root.line)
                                            border.width: 2
                                            activeFocusOnTab: true
                                            Keys.onReturnPressed: root.lightMode = lk.lt
                                            Keys.onSpacePressed: root.lightMode = lk.lt
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            // A tiny desktop: wallpaper, bar, two windows and the dock
                                            Rectangle {
                                                id: mini
                                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                                                height: 92; radius: 9
                                                clip: true
                                                readonly property color bar: lk.lt ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(0.07, 0.10, 0.18, 0.9)
                                                readonly property color win: lk.lt ? "#FFFFFF" : "#141C30"
                                                readonly property color edge: lk.lt ? "#D5DCEA" : "#2A3654"
                                                readonly property color strip: lk.lt ? "#EEF2F8" : "#1B2440"
                                                readonly property color ink: lk.lt ? "#C9D2E3" : "#34405E"
                                                gradient: Gradient {
                                                    GradientStop { position: 0; color: lk.lt ? "#DCE7FA" : "#0B1222" }
                                                    GradientStop { position: 1; color: lk.lt ? "#F3ECE0" : "#1A2F5C" }
                                                }
                                                Rectangle {
                                                    width: parent.width * 0.7; height: width; radius: width / 2
                                                    x: parent.width * 0.45; y: -height * 0.35
                                                    color: Qt.rgba(0.31, 0.55, 0.96, lk.lt ? 0.16 : 0.22)
                                                }
                                                Rectangle {                                     // the bar
                                                    x: 6; y: 5; width: parent.width - 12; height: 11; radius: 5.5
                                                    color: mini.bar
                                                    Row {
                                                        x: 5; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                                                        Rectangle { width: 11; height: 4; radius: 2; color: root.blue }
                                                        Rectangle { width: 4; height: 4; radius: 2; color: mini.ink }
                                                        Rectangle { width: 4; height: 4; radius: 2; color: mini.ink }
                                                    }
                                                    Rectangle { anchors.centerIn: parent; width: 22; height: 3; radius: 1.5; color: mini.ink }
                                                    Row {
                                                        anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                                                        spacing: 3
                                                        Repeater { model: 3; Rectangle { width: 4; height: 4; radius: 2; color: mini.ink } }
                                                    }
                                                }
                                                Rectangle {                                     // a window behind
                                                    x: parent.width * 0.5; y: 26; width: parent.width * 0.4; height: 44; radius: 6
                                                    color: mini.win; border.color: mini.edge
                                                    Rectangle { x: 1; y: 1; width: parent.width - 2; height: 9; radius: 5; color: mini.strip }
                                                    Grid {
                                                        x: 6; y: 14; columns: 3; spacing: 3
                                                        Repeater {
                                                            model: ["#4F8DF5", "#F5B44F", "#5BC29A", "#B78CF5", "#F57A7A", "#4FC3D9"]
                                                            Rectangle { required property string modelData; width: (mini.width * 0.4 - 18) / 3; height: 11; radius: 2; color: modelData; opacity: lk.lt ? 0.75 : 0.6 }
                                                        }
                                                    }
                                                }
                                                Rectangle {                                     // the window in front
                                                    x: parent.width * 0.08; y: 21; width: parent.width * 0.52; height: 50; radius: 6
                                                    color: mini.win; border.color: mini.edge
                                                    Rectangle {
                                                        x: 1; y: 1; width: parent.width - 2; height: 10; radius: 5; color: mini.strip
                                                        Row {
                                                            LayoutMirroring.enabled: false      // the window's real side, as in Title bars
                                                            anchors { right: parent.right; margins: 5; verticalCenter: parent.verticalCenter }
                                                            spacing: 3
                                                            Rectangle { width: 4; height: 4; radius: 2; color: "#5BC29A" }
                                                            Rectangle { width: 4; height: 4; radius: 2; color: "#F5B44F" }
                                                            Rectangle { width: 4; height: 4; radius: 2; color: "#F57A7A" }
                                                        }
                                                    }
                                                    Column {
                                                        x: 7; y: 16; spacing: 4
                                                        Rectangle { width: mini.width * 0.3; height: 4; radius: 2; color: mini.ink }
                                                        Rectangle { width: mini.width * 0.38; height: 3; radius: 1.5; color: mini.ink; opacity: 0.7 }
                                                        Rectangle { width: 24; height: 8; radius: 4; color: root.blue }
                                                    }
                                                }
                                                Rectangle {                                     // the dock
                                                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
                                                    width: dockRow.width + 10; height: 14; radius: 7
                                                    color: mini.bar
                                                    Row {
                                                        id: dockRow
                                                        anchors.centerIn: parent
                                                        spacing: 3
                                                        Repeater {
                                                            model: ["#4F8DF5", "#F5B44F", "#5BC29A", "#B78CF5", "#F57A7A"]
                                                            Rectangle { required property string modelData; width: 8; height: 8; radius: 2.5; color: modelData }
                                                        }
                                                    }
                                                }
                                            }
                                            RowLayout {
                                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 14; rightMargin: 12; bottomMargin: 10 }
                                                spacing: 8
                                                Icon { name: lk.modelData.i; size: 20; color: lk.picked ? root.blue : root.muted }
                                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: lk.modelData.t; color: root.cream; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                                                Icon { visible: lk.picked; name: "check-circle"; size: 22; color: root.blue }
                                            }
                                            MouseArea { id: lka; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.lightMode = lk.lt }
                                        }
                                    }
                                }
                                Label { icon: "desktop"; text: i18n.tr("This computer"); Layout.topMargin: 4 }
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: thisPc.implicitHeight + 16
                                    radius: 16
                                    color: root.panel
                                    border.color: root.line
                                    ColumnLayout {
                                        id: thisPc
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8; leftMargin: 14; rightMargin: 14 }
                                        spacing: 0
                                        OptRow {
                                            title: i18n.tr("My screen has a notch"); icon: "laptop"
                                            text: i18n.tr("Keeps the middle of the top bar free for the camera notch, as on newer MacBooks. The clock and the rest move to the sides.")
                                            on: root.screenNotch; onPicked: root.screenNotch = !root.screenNotch
                                        }
                                        OptRow {
                                            title: i18n.tr("RAM saver"); icon: "memory"
                                            text: i18n.tr("Turns off blur and see-through windows, so the desktop uses less memory.") + (root.ramSaverRecommended ? " " + i18n.tr("Recommended for this computer.") : "")
                                            on: root.ramSaver; onPicked: root.ramSaverPick = !root.ramSaver
                                        }
                                        OptRow {
                                            title: i18n.tr("Show the logo in the terminal"); icon: "sparkle"
                                            text: root.named(i18n.tr("The ONI BLUE logo and system info when you open a terminal. Turn it off any time: ujust fastfetch off"))
                                            on: root.fastfetch; onPicked: root.fastfetch = !root.fastfetch
                                        }
                                    }
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        Later { text: i18n.tr("Nothing here is final. Change it later in the Your Style app or in Settings.") }
                    }
                }

                // 7 — Wallpapers: all picked; leave out a look, a style or single pictures
                Page {
                    pages: [7]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Title { icon: "images"; text: i18n.tr("Pick extra wallpapers") }
                        Sub {
                            text: root.named(i18n.tr("ONI BLUE's own wallpapers always come along, and all of these extras are picked too. Leave out any you don't want: the dark or light ones, a whole style, or one at a time."))
                                + " " + i18n.tr("Dark ones show in dark mode, light ones in light mode and the colorful ones (◐) in both, with a new one every 15 minutes.")
                                + " " + i18n.tr("They go in your Pictures → Wallpapers folder, yours to keep or delete. Updates never add more.")
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Chip {
                                id: wallAll
                                readonly property var c: root.wallCount(w => true)
                                icon: "stack"; text: i18n.tr("All") + "  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                onPicked: root.toggleWalls(w => true)
                            }
                            Chip {
                                readonly property var c: root.wallCount(w => w.tone === "dark")
                                icon: "moon"; text: i18n.tr("Dark") + "  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                onPicked: root.toggleWalls(w => w.tone === "dark")
                            }
                            Chip {
                                readonly property var c: root.wallCount(w => w.tone === "light")
                                icon: "sun"; text: i18n.tr("Light") + "  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                onPicked: root.toggleWalls(w => w.tone === "light")
                            }
                            Chip {
                                // Colorful ones that suit both modes: they show up in dark and in light.
                                readonly property var c: root.wallCount(w => w.tone === "any")
                                visible: c[1] > 0
                                icon: "circle-half"; text: i18n.tr("Any") + "  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                onPicked: root.toggleWalls(w => w.tone === "any")
                            }
                            Rectangle { width: 1; height: 36; color: root.line }
                            Repeater {
                                model: root.wallStyles
                                Chip {
                                    required property string modelData
                                    readonly property var c: root.wallCount(w => w.style === modelData)
                                    text: i18n.tr(modelData) + "  " + c[0] + "/" + c[1]; on: c[0] === c[1]
                                    onPicked: root.toggleWalls(w => w.style === modelData)
                                }
                            }
                        }
                        Text {
                            text: i18n.tr("%1 of %2 picked · %3 MB").arg(root.extrasKept.length).arg(root.wallChoices.length)
                                .arg(Math.round(root.extrasKept.reduce((a, w) => a + w.bytes, 0) / 1e6))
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
                                            Cap { text: i18n.tr(sec.modelData); topPadding: 8 }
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
                                                            Tick { anchors.centerIn: parent }
                                                        }
                                                        Rectangle {
                                                            anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
                                                            width: 24; height: 24; radius: 12
                                                            color: Qt.rgba(0.04, 0.06, 0.13, 0.75)
                                                            Icon { anchors.centerIn: parent; name: wt.modelData.tone === "dark" ? "moon" : wt.modelData.tone === "any" ? "circle-half" : "sun"; size: 15; color: root.cream; fill: 0.35 }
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
                        Later { text: i18n.tr("Add more wallpapers any time in the Wallpapers app.") }
                    }
                }

                // 8 — Privacy: weather and location (no default), and what this PC shares (all off)
                Page {
                    pages: [8]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 14
                        Title { icon: "shield-check"; text: i18n.tr("Your privacy") }
                        Sub { text: i18n.tr("Choose how the weather finds you. Anything that shares data stays off unless you switch it on. Everything in setup that touches your privacy is listed here.") }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 28
                            // Left: the weather. Right: sharing (owner, 2026-12-03: side by side,
                            // nothing shrinks). The choices from other screens go in a row below.
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                spacing: 14
                                Labeled {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 4
                                    label: i18n.tr("Weather on the bar"); icon: "cloud-sun"
                                    hint: root.weather === "location" ? i18n.tr("Once found, nothing follows you: the weather and night light stay on this city, and only its name and place go to Open-Meteo for the forecast. To follow you when you travel: ujust location on.")
                                    : root.weather === "city" ? i18n.tr("Only your city's name is sent, to Open-Meteo, for its forecast and where it is. Night light uses that, on this computer, to follow your sunset.")
                                    : root.weather === "off" ? i18n.tr("No weather. Night light warms the screen from 6 p.m. to 6 a.m. You can turn weather on later in Settings → Weather.")
                                    : i18n.tr("Your choice. You can change it later in Settings → Weather.")
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Chip { id: wLoc; icon: "map-pin"; text: i18n.tr("Find my city once"); on: root.weather === "location"; onPicked: { root.placeState = root.placeState === "failed" ? "" : root.placeState; root.weather = "location" } }
                                        Chip { icon: "buildings"; text: i18n.tr("Type a city"); on: root.weather === "city"; onPicked: { root.weather = "city"; cityField.focusIt() } }
                                        Chip { icon: "cloud-slash"; text: i18n.tr("No weather"); on: root.weather === "off"; onPicked: root.weather = "off" }
                                        Field {
                                            id: cityField
                                            visible: root.weather === "city"
                                            Layout.fillWidth: true
                                            text: root.weatherCity
                                            placeholder: i18n.tr("Your city")
                                            onEdited: t => root.weatherCity = t
                                            onAccepted: focusNext()
                                        }
                                        Item { visible: root.weather !== "city"; Layout.fillWidth: true; implicitHeight: 46 }
                                    }
                                    // Find my city once: nothing leaves this computer until the person
                                    // presses the button, with who gets what right next to it
                                    // (owner, 2026-12-02). Install waits until it is found or another option is picked.
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 14
                                        spacing: 10
                                        visible: root.weather === "location"
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 12
                                            Item {
                                                visible: root.placeState !== "found"
                                                implicitWidth: findNow.implicitWidth; implicitHeight: findNow.implicitHeight
                                                // A soft glow that breathes until it's pressed
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: parent.width + 14; height: parent.height + 14; radius: height / 2
                                                    color: "transparent"; border.color: root.blue; border.width: 3
                                                    visible: root.placeState === ""
                                                    SequentialAnimation on opacity {
                                                        running: root.page === 8 && root.placeState === ""; loops: Animation.Infinite
                                                        NumberAnimation { from: 0.15; to: 0.6; duration: 1100; easing.type: Easing.InOutSine }
                                                        NumberAnimation { from: 0.6; to: 0.15; duration: 1100; easing.type: Easing.InOutSine }
                                                    }
                                                }
                                                Btn {
                                                    id: findNow
                                                    anchors.fill: parent
                                                    icon: "map-pin"
                                                    text: root.placeState === "looking" ? i18n.tr("Looking up your city…") : i18n.tr("Find my city now")
                                                    enabled: root.placeState !== "looking"
                                                    onPicked: { root.placeState = ""; root.findPlace() }
                                                }
                                            }
                                            Icon { visible: root.placeState === "found"; name: "map-pin"; size: 18; color: root.blue }
                                            Text {
                                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                                visible: root.placeState !== "looking"
                                                text: root.placeState === "found" ? i18n.tr("Found: %1").arg(root.weatherPlace.name || (root.weatherPlace.lat + ", " + root.weatherPlace.lon))
                                                    : i18n.tr("Not looked up yet. Press Find my city now, or pick another option.")
                                                color: root.placeState === "found" ? root.cream : root.muted; font.family: root.font; font.pixelSize: 14
                                            }
                                            Item { visible: root.placeState === "looking"; Layout.fillWidth: true }
                                            Chip {
                                                visible: root.placeState === "found"
                                                icon: "pencil-simple"; text: i18n.tr("Change")
                                                onPicked: { root.weatherCity = root.weatherPlace.name.split(",")[0]; root.weather = "city"; cityField.focusIt() }
                                            }
                                        }
                                        PrivacyNote { text: i18n.tr("Find my city now sends nearby Wi-Fi networks and your internet address to BeaconDB, and the rough place to OpenStreetMap for the city's name. Once, and nothing is sent before you press it.") }
                                        Text {
                                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                                            text: i18n.tr("Don't want this? Choose Type a city or No weather.")
                                            color: root.dim; font.family: root.font; font.pixelSize: 13
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 8
                                        spacing: 10
                                        visible: root.weather === "city" && root.placeState === "failed"
                                        Icon { name: "warning"; size: 18; color: root.warn }
                                        Text {
                                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                                            text: i18n.tr("Your city couldn't be found (no internet, or the lookup failed). Type it instead.")
                                            color: root.cream; font.family: root.font; font.pixelSize: 14
                                        }
                                    }
                                }
                                Item { Layout.fillHeight: true }
                            }
                            // Sharing
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                spacing: 10
                                Label { icon: "share-network"; text: i18n.tr("Sharing"); Layout.topMargin: 4 }
                                ShareRow {
                                    title: i18n.tr("Help Fedora count its users"); icon: "users-three"
                                    text: i18n.tr("Once a week, this computer tells Fedora it's in use, with its Fedora version and roughly how long it's been installed. No name or ID is sent. Fedora sees your internet address, as any website does.")
                                    on: root.shareCountme; onPicked: root.shareCountme = !root.shareCountme
                                }
                                ShareRow {
                                    title: i18n.tr("Homebrew analytics"); icon: "beer-stein"
                                    text: i18n.tr("When you install a terminal app with Homebrew, it tells Homebrew which app, and your system's version. No name or ID. It helps Homebrew decide what to support.")
                                    on: root.shareBrew; onPicked: root.shareBrew = !root.shareBrew
                                }
                                ShareRow {
                                    title: i18n.tr("Check for Wi-Fi sign-in pages"); icon: "globe"
                                    text: i18n.tr("Every 5 minutes, this computer asks fedoraproject.org if the internet works, so it notices when hotel or café Wi‑Fi wants you to sign in. Without it, just open any website to sign in.")
                                    on: root.netCheck; onPicked: root.netCheck = !root.netCheck
                                }
                                Item { Layout.fillHeight: true }
                            }
                        }
                        // Privacy choices from the other screens, each with a way back to it:
                        // one row under both columns, the cards side by side (owner, 2026-12-03)
                        Label { icon: "list-checks"; text: i18n.tr("Also in setup"); Layout.topMargin: 4 }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2; columnSpacing: 28; rowSpacing: 10
                            Repeater {
                                model: root.privacyElsewhere
                                Rectangle {
                                    id: pe
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.fillHeight: true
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
                                            Label { text: pe.modelData.what; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                            Chip { visible: pe.modelData.page >= 0; icon: "pencil-simple"; text: i18n.tr("Change"); onPicked: root.page = pe.modelData.page }
                                        }
                                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: pe.modelData.picked; color: root.cream; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: pe.modelData.note; color: root.muted; font.family: root.font; font.pixelSize: 12 }
                                    }
                                }
                            }
                        }
                        Later { text: i18n.tr("Change any of this later: Settings → Weather, or type ujust privacy in a terminal.") }
                    }
                }

                // 9 — Internet: optional. A cable just works; join Wi-Fi here, or skip
                Page {
                    pages: [9]
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 14
                        Title { icon: "wifi-high"; text: i18n.tr("Connect to the internet") }
                        Sub { text: i18n.tr("Optional. No internet here? Skip this step: your apps come with the installer.") }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 64; radius: 14
                            color: root.panel
                            border.color: root.online ? root.blue : root.line
                            RowLayout {
                                anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
                                spacing: 14
                                Badge { icon: root.cable ? "plugs-connected" : root.online ? "wifi-high" : "wifi-slash"; size: 40; tint: root.online ? root.blue : root.muted }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Label { text: root.cable ? i18n.tr("Connected by cable") : root.wifiNow !== "" ? i18n.tr("Connected to %1").arg(root.wifiNow) : i18n.tr("Not connected") }
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        textFormat: root.fmt(text)
                                        text: root.named(root.online ? (root.cable ? i18n.tr("You're online. Nothing to set up here.") : i18n.tr("You're online. ONI BLUE remembers this Wi-Fi, so you'll be connected after you install too."))
                                            : root.hasWifi ? i18n.tr("Plug in a cable, or pick a Wi-Fi network below.")
                                            : i18n.tr("This computer has no Wi-Fi. Plug in a network cable, or skip this step."))
                                        color: root.muted; font.family: root.font; font.pixelSize: 13
                                    }
                                }
                            }
                        }
                        RowLayout {
                            visible: root.hasWifi
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            Label { icon: root.qrOn ? "qr-code" : "wifi-high"; text: root.qrOn ? i18n.tr("Scan a Wi-Fi QR code") : i18n.tr("Wi-Fi networks") }
                            Item { Layout.fillWidth: true }
                            Chip {
                                visible: root.camOk && !root.qrOn
                                icon: "qr-code"; text: i18n.tr("Scan a QR code")
                                onPicked: root.startQr()
                            }
                            Chip {
                                visible: !root.qrOn
                                icon: "arrow-clockwise"
                                text: wifiScan.running ? i18n.tr("Looking…") : i18n.tr("Look again")
                                onPicked: if (!wifiScan.running) { wifiScan.rescan = true; wifiScan.running = true }
                            }
                            Chip {
                                visible: root.qrOn
                                icon: root.flip("arrow-left"); text: i18n.tr("Back to the list")
                                onPicked: root.qrOn = false
                            }
                        }
                        // A fixed height that scrolls (owner, 2026-12-02): one network or a
                        // thousand, nothing on the screen moves when the list changes
                        Item {
                            visible: root.hasWifi
                            Layout.fillWidth: true
                            Layout.preferredHeight: 5 * 56 - 6        // five rows, then it scrolls
                            clip: true
                            // The scan, in the list's place: the camera's picture, mirrored like a mirror
                            RowLayout {
                                visible: root.qrOn
                                anchors.fill: parent
                                spacing: 16
                                Rectangle {
                                    Layout.preferredWidth: 360; Layout.fillHeight: true
                                    radius: 14; color: root.panel; border.color: root.line
                                    clip: true
                                    Image {
                                        anchors { fill: parent; margins: 1 }
                                        source: root.qrFrame
                                        fillMode: Image.PreserveAspectCrop
                                        mirror: true
                                        cache: false; asynchronous: true; retainWhileLoading: true
                                    }
                                    // Some cameras take seconds to give a first picture: say so (owner, 2026-12-03)
                                    Column {
                                        visible: root.qrFrame === ""
                                        anchors.centerIn: parent
                                        spacing: 10
                                        Icon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            name: "camera"; size: 48; color: root.dim
                                            SequentialAnimation on opacity {
                                                running: root.qrOn && root.qrFrame === ""
                                                loops: Animation.Infinite
                                                NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                                                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                                            }
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: i18n.tr("Starting the camera…")
                                            color: root.muted; font.family: root.font; font.pixelSize: 14
                                        }
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignTop
                                    spacing: 10
                                    Text {
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        text: i18n.tr("Hold the Wi-Fi QR code up to the camera: the one on your router, or one a phone shows when it shares its Wi-Fi.")
                                        color: root.cream; font.family: root.font; font.pixelSize: 15
                                    }
                                    Text {
                                        visible: root.qrNotWifi
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        text: i18n.tr("That code isn't a Wi-Fi code. Try another one.")
                                        color: root.warn; font.family: root.font; font.pixelSize: 14
                                    }
                                }
                            }
                            Flickable {
                                id: wifiFlick
                                visible: !root.qrOn
                                anchors { fill: parent; rightMargin: wifiFlick.contentHeight > wifiFlick.height ? 14 : 0 }
                                contentHeight: wifiCol.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds
                                Column {
                                    id: wifiCol
                                    width: wifiFlick.width
                                    spacing: 6
                                    Text {
                                        visible: root.wifiList.length === 0
                                        text: wifiScan.running ? i18n.tr("Looking for networks…") : i18n.tr("No networks found yet. Move closer to your router, or look again.")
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
                                            // Keep the focused network in view while tabbing
                                            onActiveFocusChanged: if (activeFocus) {
                                                if (y < wifiFlick.contentY) wifiFlick.contentY = y
                                                else if (y + height > wifiFlick.contentY + wifiFlick.height) wifiFlick.contentY = y + height - wifiFlick.height
                                            }
                                            color: picked || modelData.on ? Qt.rgba(0.31, 0.55, 0.96, 0.14) : (wra.containsMouse ? root.panel2 : root.panel)
                                            border.color: activeFocus ? root.cream : (picked || modelData.on ? root.blue : root.line)
                                            border.width: activeFocus ? 2 : 1
                                            activeFocusOnTab: true
                                            Keys.onReturnPressed: choose()
                                            Keys.onSpacePressed: choose()
                                            RowLayout {
                                                anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                                                spacing: 14
                                                // Signal strength
                                                Icon {
                                                    name: wr.modelData.signal > 66 ? "wifi-high" : wr.modelData.signal > 33 ? "wifi-medium" : "wifi-low"
                                                    size: 22; color: root.blue
                                                }
                                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: wr.modelData.ssid; color: root.cream; font.family: root.font; font.pixelSize: 15 }
                                                Text {
                                                    visible: text !== ""
                                                    text: wr.modelData.on ? i18n.tr("Connected") : (root.wifiBusy && wr.picked ? i18n.tr("Joining…") : "")
                                                    color: root.blue; font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold
                                                }
                                                // Same place on every row: a lock for a network with a password
                                                Item {
                                                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                                                    Icon { anchors.centerIn: parent; visible: wr.modelData.secure; name: "lock-simple"; size: 17; color: root.muted }
                                                }
                                            }
                                            MouseArea { id: wra; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wr.choose() }
                                        }
                                    }
                                }
                            }
                            ScrollTrack { flick: wifiFlick }
                        }
                        // The password for the picked network
                        RowLayout {
                            visible: root.hasWifi && !root.qrOn && root.wifiPick !== "" && root.wifiPick !== root.wifiNow
                                     && root.wifiList.some(w => w.ssid === root.wifiPick && w.secure)
                            Layout.fillWidth: true
                            spacing: 10
                            Field {
                                id: wifiPassField
                                Layout.fillWidth: true
                                secret: true
                                placeholder: i18n.tr("Password for %1").arg(root.wifiPick)
                                onAccepted: if (text !== "") root.joinWifi(root.wifiPick, text)
                            }
                            Btn {
                                icon: "sign-in"
                                text: root.wifiBusy ? i18n.tr("Joining…") : i18n.tr("Join")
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
                        Later { text: i18n.tr("Join or change networks later in Settings, or from the bar.") }
                    }
                }

                // 4 — Installing, 5 — Done (one screen, so the mark lands where it spun)
                Page {
                    pages: [4, 5]
                    wide: true
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 10
                        Item { Layout.fillHeight: true }
                        Item {
                            // Smaller once done, so the last step and the times fit side by side
                            property real size: root.page === 5 ? 132 : 190
                            Behavior on size { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: size; Layout.preferredHeight: size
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
                            text: root.named(root.page === 5 ? i18n.tr("All set, %1.").arg(root.fullName.trim().split(" ")[0] || i18n.tr("friend")) : root.installed ? i18n.tr("Done") : i18n.tr("Installing ONI BLUE"))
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
                            text: root.named(i18n.tr("ONI BLUE is installed. One last step:"))
                        }
                        Item { height: 8 }
                        // Done: what to do now (the recovery key, then the stick) on the left, the
                        // times on the right (owner, 2026-12-03: side by side, nothing shrinks)
                        RowLayout {
                            visible: root.page === 5
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 20
                            // The recovery key, shown once: the stick card (and its restart on
                            // unplug) waits until the person says they saved it
                            Rectangle {
                                visible: root.page === 5 && root.recoveryKey !== "" && !root.keySaved
                                Layout.alignment: Qt.AlignTop
                                Layout.preferredWidth: 500
                                implicitHeight: keyCol.implicitHeight + 40
                                radius: 18
                                color: root.panel; border.color: root.blue
                                ColumnLayout {
                                    id: keyCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                                    spacing: 10
                                    Icon { Layout.alignment: Qt.AlignHCenter; name: "lock-key"; size: 34 }
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                        text: i18n.tr("Your recovery key")
                                        color: root.cream; font.family: root.font; font.pixelSize: 20; font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                        text: i18n.tr("It opens the disk if you forget your password or the computer's security chip changes. Write it down or take a photo, and keep it away from this computer. It's shown only now.")
                                        color: root.muted; font.family: root.font; font.pixelSize: 15
                                    }
                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        implicitWidth: keyText.implicitWidth + 32; implicitHeight: keyText.implicitHeight + 20
                                        radius: 12; color: root.night; border.color: root.line
                                        Text {
                                            id: keyText
                                            anchors.centerIn: parent
                                            LayoutMirroring.enabled: false
                                            horizontalAlignment: Text.AlignHCenter
                                            // 8 groups of 8, four to a line
                                            text: { const g = root.recoveryKey.split("-"); return g.slice(0, 4).join("-") + "-\n" + g.slice(4).join("-") }
                                            color: root.cream; font.family: root.mono; font.pixelSize: 19; lineHeight: 1.3
                                        }
                                    }
                                    Btn {
                                        Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 4
                                        text: i18n.tr("I've saved it"); icon: "check-circle"
                                        onPicked: root.keySaved = true
                                    }
                                }
                            }
                            // Secure Boot (NVIDIA images): the blue screen at the next start, step by
                            // step, as Bazzite's guide has it. Before the stick card, since taking the
                            // stick out restarts the computer.
                            Rectangle {
                                visible: root.page === 5 && (root.recoveryKey === "" || root.keySaved) && root.mokQueued && !root.mokSeen
                                Layout.alignment: Qt.AlignTop
                                Layout.preferredWidth: 500
                                implicitHeight: mokCol.implicitHeight + 40
                                radius: 18
                                color: root.panel; border.color: root.blue
                                ColumnLayout {
                                    id: mokCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                                    spacing: 10
                                    Icon { Layout.alignment: Qt.AlignHCenter; name: "shield-check"; size: 34 }
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                        text: i18n.tr("A blue screen comes up once")
                                        color: root.cream; font.family: root.font; font.pixelSize: 20; font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                        text: i18n.tr("Secure Boot is on, so this computer has to trust the NVIDIA driver once. At the restart a blue screen waits for you:")
                                        color: root.muted; font.family: root.font; font.pixelSize: 15
                                    }
                                    // The three steps, each its own line (a wrapped step stays together)
                                    Repeater {
                                        model: [i18n.tr("Choose <b>Enroll MOK</b>, then <b>Continue</b>, then <b>Yes</b>."),
                                                i18n.tr("Type the password <b>universalblue</b> (nothing shows as you type) and press Enter."),
                                                i18n.tr("Choose <b>Reboot</b>.")]
                                        RowLayout {
                                            required property string modelData
                                            required property int index
                                            Layout.fillWidth: true
                                            spacing: 8
                                            Text {
                                                Layout.alignment: Qt.AlignTop
                                                text: (index + 1) + "."
                                                color: root.blue; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold
                                            }
                                            Text {
                                                Layout.fillWidth: true; wrapMode: Text.WordWrap
                                                textFormat: Text.StyledText
                                                text: modelData
                                                color: root.cream; font.family: root.font; font.pixelSize: 15
                                            }
                                        }
                                    }
                                    Text {
                                        visible: root.keymap === "fr"
                                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                                        text: i18n.tr("The blue screen uses an American keyboard: for the a, press the key marked Q.")
                                        color: root.cream; font.family: root.font; font.pixelSize: 15
                                    }
                                    Text {
                                        Layout.fillWidth: true; Layout.topMargin: 2
                                        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                        textFormat: root.fmt(text)
                                        text: root.named(i18n.tr("Missed it? ONI BLUE still starts, with the basic display driver, and offers to try again."))
                                        color: root.muted; font.family: root.font; font.pixelSize: 14
                                    }
                                    Btn {
                                        Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 4
                                        text: i18n.tr("Got it"); icon: "check-circle"
                                        onPicked: root.mokSeen = true
                                    }
                                }
                            }
                            // Done: one message for every way in (USB stick, disc, ISO), so it never
                            // depends on what we detect (owner, 2026-11-30). A stick taken out still
                            // restarts the computer by itself (oni-install unplug-watch).
                            Rectangle {
                                visible: root.page === 5 && root.doneReady
                                Layout.alignment: Qt.AlignTop
                                Layout.preferredWidth: 500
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
                                        text: root.unplugged ? i18n.tr("Restarting…") : i18n.tr("Take out the USB stick")
                                        color: root.cream; font.family: root.font; font.pixelSize: 20; font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                        textFormat: root.fmt(text)
                                        text: root.named(root.unplugged ? i18n.tr("ONI BLUE starts in a moment.") + (root.encrypt ? " " + i18n.tr("Type your password to unlock the disk.") : "") + ""
                                            : i18n.tr("Your computer then restarts into ONI BLUE by itself. Not using a USB stick? Eject the disc or unmount the ISO, then press Restart."))
                                              + (root.encrypt ? " " + i18n.tr("Then type your password to unlock the disk.") : "") + ""
                                        color: root.muted; font.family: root.font; font.pixelSize: 15
                                    }
                                }
                            }
                            Rectangle {
                                visible: root.timesKnown
                                Layout.alignment: Qt.AlignTop
                                implicitWidth: doneTimes.implicitWidth + 48; implicitHeight: doneTimes.implicitHeight + 40
                                radius: 18
                                color: root.panel; border.color: root.line
                                Times { id: doneTimes; anchors.centerIn: parent }
                            }
                        }
                        // The steps, with what each one is doing right now
                        Rectangle {
                            visible: root.page !== 5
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
                                                Tick { anchors.centerIn: parent; visible: srow.st === "done" }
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
                        // Install time, centred; on Done, the two clocks
                        Rectangle {
                            visible: root.page === 4 || !root.timesKnown
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: timeRow.implicitWidth + 32; implicitHeight: 34; radius: 17
                            color: "transparent"; border.color: root.line
                            Row {
                                id: timeRow
                                anchors.centerIn: parent
                                spacing: 8
                                Text { text: root.page === 5 || root.installed ? i18n.tr("Installed in") : i18n.tr("Install time"); color: root.muted; font.family: root.font; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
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
                        Title { text: i18n.tr("Something went wrong"); Layout.alignment: Qt.AlignHCenter }
                        Sub { text: i18n.tr("Nothing on your computer was changed except the disk you picked. You can try again, or restart."); Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter; Layout.maximumWidth: 560 }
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
                                    text: root.errorText || i18n.tr("No details.")
                                    color: root.cream; font.family: root.mono; font.pixelSize: 13; wrapMode: Text.WrapAnywhere
                                }
                            }
                        }
                        Sub { text: i18n.tr("If you ask someone for help, share the logs in /run/oni-install (install.log and bootc.log)."); Layout.alignment: Qt.AlignHCenter; horizontalAlignment: Text.AlignHCenter }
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
            LayoutMirroring.enabled: i18n.rtl; LayoutMirroring.childrenInherit: true
            Btn {
                visible: root.page === 0
                text: root.named(i18n.tr("Try ONI BLUE first"))
                icon: "play-circle"
                ghost: true
                // The live session starts without DMS (lighter). Start it and the
                // start-up screen, then step aside once that screen is up. The welcome
                // guide opens once DMS answers (its own unit never runs live); `launch`
                // gives it a unit of its own, so it outlives this installer.
                onPicked: {
                    Quickshell.execDetached(["systemctl", "--user", "start", "oni-startup-screen.service", "dms.service"])
                    Quickshell.execDetached(["/usr/libexec/oni-blue/launch", "sh", "-c",
                        "for i in $(seq 40); do dms ipc call settings get touchpadNaturalScroll >/dev/null 2>&1 && break; sleep 1; done; exec /usr/libexec/oni-blue/welcome"])
                    tryQuit.start()
                }
            }
            Btn {
                id: backBtn
                visible: [1, 2, 13, 7, 9, 8].indexOf(root.page) >= 0
                text: i18n.tr("Back")
                icon: "arrow-left"
                ghost: true
                onPicked: root.page = root.page === 1 ? 0 : root.page === 2 ? 1 : root.page === 13 ? 3
                    : root.page === 7 ? 13
                    : root.page === 9 ? (root.wallChoices.length > 0 ? 7 : 13)
                    : 9
            }
            CopyBar { visible: [3, 13, 7, 9, 8].indexOf(root.page) >= 0; Layout.fillWidth: true; Layout.maximumWidth: 520 }
            Item { Layout.fillWidth: true }
            Text {
                visible: (root.page === 3 && !root.accountOk) || (root.page === 1 && root.encrypt && !root.passOk)
                text: root.password2 !== "" && root.password2 !== root.password ? i18n.tr("The passwords don't match") : ""
                color: root.warn; font.family: root.font; font.pixelSize: 14
            }
            Btn {
                id: installBtn
                visible: root.page === 0
                text: root.named(i18n.tr("Install ONI BLUE"))
                iconAfter: "arrow-right"
                onPicked: root.page = 1
            }
            Btn {
                id: netNext
                visible: root.page === 9
                text: root.online ? i18n.tr("Next") : i18n.tr("Skip")
                iconAfter: "arrow-right"
                ghost: !root.online
                onPicked: root.page = 8
            }
            Btn {
                id: nextBtn
                visible: root.page === 1
                text: i18n.tr("Next")
                iconAfter: "arrow-right"
                enabled: root.disk !== null && (!root.encrypt || root.passOk)
                onPicked: root.page = 2
            }
            Btn {
                visible: root.page === 2
                text: i18n.tr("Erase and install")
                icon: "trash"
                danger: true
                onPicked: root.confirmErase()
            }
            Text {
                visible: root.page === 7 && !root.wallsOk
                text: i18n.tr("Pick at least one wallpaper")
                color: root.warn; font.family: root.font; font.pixelSize: 14
            }
            Text {
                visible: root.page === 8 && !root.weatherOk
                text: root.weather === "city" ? i18n.tr("Type your city for the weather") : root.weather === "location" ? i18n.tr("Press Find my city now, or pick another option for the weather") : i18n.tr("Pick an option for the weather")
                color: root.warn; font.family: root.font; font.pixelSize: 14
            }
            Btn {
                visible: root.page === 3
                text: i18n.tr("Next")
                iconAfter: "arrow-right"
                enabled: root.accountOk
                onPicked: root.accountNext()
            }
            Btn {
                id: styleNext
                visible: root.page === 13
                text: i18n.tr("Next")
                iconAfter: "arrow-right"
                onPicked: root.page = root.wallChoices.length > 0 ? 7 : 9
            }
            Btn {
                visible: root.page === 7
                text: i18n.tr("Next")
                iconAfter: "arrow-right"
                enabled: root.wallsOk
                onPicked: root.page = 9
            }
            Btn {
                visible: root.page === 8
                text: i18n.tr("Install")
                icon: "download-simple"
                enabled: root.accountOk && root.wallsOk && root.weatherOk
                onPicked: root.install()
            }
            Btn {
                id: againBtn
                visible: root.page === 6
                text: i18n.tr("Try again")
                icon: "arrow-counter-clockwise"
                ghost: true
                onPicked: root.tryAgain()
            }
            Btn {
                id: restartBtn
                visible: root.page === 6 || (root.page === 5 && root.doneReady)
                // For a disc or an ISO (a stick taken out restarts by itself)
                text: i18n.tr("Restart")
                icon: "arrow-clockwise"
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
            LayoutMirroring.enabled: i18n.rtl; LayoutMirroring.childrenInherit: true
            readonly property point at: root.tzOpen ? tzButton.mapToItem(null, 0, 0) : Qt.point(0, 0)
            // Grown with the pages (root.zoom), from its top left corner
            scale: root.zoom; transformOrigin: Item.TopLeft
            readonly property real below: win.height - (at.y + tzButton.height * scale) - 24
            width: Math.max(tzButton.width, 380)
            height: Math.min(420, (below >= 260 * scale ? below : at.y - 24) / scale)
            x: Math.min(at.x, win.width - width * scale - 24)
            y: below >= 260 * scale ? at.y + tzButton.height * scale + 6 : at.y - height * scale - 6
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
                    placeholder: i18n.tr("Search a city or region…")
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
                                Icon { visible: root.timezone === zrow.modelData.z; name: "check-circle"; size: 20; color: root.blue }
                            }
                            MouseArea { id: za; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tzList.pick(zrow.modelData) }
                        }
                    }
                }
            }
        }

        // Language list: opens above the language button. Each language in its own words,
        // English first; picking one switches the whole wizard at once.
        MouseArea {
            anchors.fill: parent
            visible: root.langOpen
            // A click outside closes the list and still reaches what's under it (Install works at once)
            onPressed: mouse => { root.langOpen = false; mouse.accepted = false }
        }
        Rectangle {
            id: langDrop
            visible: root.langOpen
            z: 20
            LayoutMirroring.enabled: i18n.rtl; LayoutMirroring.childrenInherit: true
            readonly property int cols: win.width < 700 ? 2 : 3
            property real atX: 0
            property real atY: 0
            function close() { root.langOpen = false; langBtn.forceActiveFocus() }
            // a small screen: as tall as fits, then it scrolls
            scale: root.zoom; transformOrigin: Item.TopLeft   // grown with the pages
            width: langGrid.width + 24 + (langFlick.contentHeight > langFlick.height ? 14 : 0); height: Math.min(langGrid.height + 24, (parent.height - 24) / scale)
            // Centered under the language button (above it when there's no room), like the keyboard list
            x: Math.max(12, Math.min(parent.width - width * scale - 12, atX - width * scale / 2)); y: Math.max(12, Math.min(parent.height - height * scale - 12, atY))
            radius: 14
            color: root.panel
            border.color: root.blue; border.width: 2
            onVisibleChanged: if (visible) {
                const b = langBtn.mapToItem(parent, langBtn.width / 2, 0)
                atX = b.x
                atY = b.y + (langBtn.height + height) * scale + 10 > parent.height - 12 ? Math.max(12, b.y - height * scale - 10) : b.y + langBtn.height * scale + 10
                Qt.callLater(() => { const i = root.langs.findIndex(x => x.c === root.langNow); if (langRep.itemAt(i)) langRep.itemAt(i).forceActiveFocus() })
            }
            MouseArea { anchors.fill: parent }   // clicks inside don't close it
            Flickable {
                id: langFlick
                x: 12; y: 12
                width: langGrid.width; height: parent.height - 24
                contentHeight: langGrid.height
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                Grid {
                    id: langGrid
                    columns: langDrop.cols
                    spacing: 8
                    Repeater {
                        id: langRep
                        model: root.langs
                        Chip {
                            required property var modelData
                            onActiveFocusChanged: if (activeFocus) {
                                if (y < langFlick.contentY) langFlick.contentY = y
                                else if (y + height > langFlick.contentY + langFlick.height) langFlick.contentY = y + height - langFlick.height
                            }
                            width: 172
                            text: modelData.n
                            icon: root.langNow === modelData.c ? "check-circle" : ""
                            on: root.langNow === modelData.c
                            onPicked: { root.setLang(modelData.c); root.langOpen = false; installBtn.forceActiveFocus() }
                            Keys.onEscapePressed: langDrop.close()
                        }
                    }
                }
            }
            ScrollTrack { flick: langFlick; anchors.margins: 8 }
        }
        // Keyboard list: opens under the Keyboard menu (above it when there's no room)
        MouseArea {
            anchors.fill: parent
            visible: root.kbOpen
            onPressed: mouse => { root.kbOpen = false; mouse.accepted = false }
        }
        Rectangle {
            id: kbDrop
            visible: root.kbOpen
            z: 20
            LayoutMirroring.enabled: i18n.rtl; LayoutMirroring.childrenInherit: true
            property real atX: 0
            property real atY: 0
            function close() { root.kbOpen = false; kbBtn.forceActiveFocus() }
            // a small screen: as tall as fits, then it scrolls
            scale: root.zoom; transformOrigin: Item.TopLeft   // grown with the pages
            width: kbGrid.width + 24 + (kbFlick.contentHeight > kbFlick.height ? 14 : 0); height: Math.min(kbGrid.height + 24, (parent.height - 24) / scale)
            x: Math.max(12, Math.min(parent.width - width * scale - 12, atX - width * scale / 2)); y: Math.max(12, Math.min(parent.height - height * scale - 12, atY))
            radius: 14
            color: root.panel
            border.color: root.blue; border.width: 2
            onVisibleChanged: if (visible) {
                const b = kbBtn.mapToItem(parent, kbBtn.width / 2, 0)
                atX = b.x
                atY = b.y + (kbBtn.height + height) * scale + 10 > parent.height - 12 ? b.y - height * scale - 10 : b.y + kbBtn.height * scale + 10
                Qt.callLater(() => { const i = root.keymaps.findIndex(m => m.k === root.keymap); if (kbRep.itemAt(i)) kbRep.itemAt(i).forceActiveFocus() })
            }
            MouseArea { anchors.fill: parent }   // clicks inside don't close it
            Flickable {
                id: kbFlick
                x: 12; y: 12
                width: kbGrid.width; height: parent.height - 24
                contentHeight: kbGrid.height
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                Grid {
                    id: kbGrid
                    columns: win.width < 700 ? 2 : 3
                    spacing: 8
                    Repeater {
                        id: kbRep
                        model: root.keymaps
                        Chip {
                            required property var modelData
                            onActiveFocusChanged: if (activeFocus) {
                                if (y < kbFlick.contentY) kbFlick.contentY = y
                                else if (y + height > kbFlick.contentY + kbFlick.height) kbFlick.contentY = y + height - kbFlick.height
                            }
                            width: 200
                            text: modelData.t
                            icon: root.keymap === modelData.k ? "check-circle" : ""
                            on: root.keymap === modelData.k
                            onPicked: { root.kbPicked = true; root.setKeymap(modelData.k); kbDrop.close() }
                            Keys.onEscapePressed: kbDrop.close()
                        }
                    }
                }
            }
            ScrollTrack { flick: kbFlick; anchors.margins: 8 }
        }
    }

    // ---- components ---------------------------------------------------------
    // A Phosphor duotone icon by name (root.duo): a soft fill, the outline on top
    component Icon: Item {
        id: ic
        property string name: ""
        property color color: root.blue
        property int size: 20
        property real fill: 0.2
        readonly property var glyphs: root.hasDuo ? (root.duo[name] || null) : null
        visible: glyphs !== null
        width: size; height: size
        implicitWidth: size; implicitHeight: size
        Text {
            anchors.centerIn: parent
            text: ic.glyphs ? ic.glyphs[0] : ""
            font.family: duoFont.name; font.pixelSize: ic.size
            color: ic.color; opacity: ic.fill
        }
        Text {
            anchors.centerIn: parent
            text: ic.glyphs ? ic.glyphs[1] : ""
            font.family: duoFont.name; font.pixelSize: ic.size
            color: ic.color
        }
    }
    // An icon in a soft round badge, tinted
    component Badge: Rectangle {
        id: bd
        property string icon: ""
        property color tint: root.blue
        property int size: 44
        width: size; height: size; radius: size / 2
        implicitWidth: size; implicitHeight: size
        color: Qt.rgba(tint.r, tint.g, tint.b, 0.14)
        border.color: Qt.rgba(tint.r, tint.g, tint.b, 0.4); border.width: 1
        Behavior on color { ColorAnimation { duration: 160 } }
        Icon { anchors.centerIn: parent; name: bd.icon; color: bd.tint; size: Math.round(bd.size * 0.52) }
    }
    // A small tick for picked things (Phosphor Bold's check)
    component Tick: Text {
        text: root.hasBold ? "\ue182" : "✓"
        font.family: root.hasBold ? boldFont.name : root.font
        font.pixelSize: 12; font.weight: root.hasBold ? Font.Normal : Font.Bold
        color: root.night
    }
    // A page that fades and rises in when its number comes up
    component Page: Item {
        id: pg
        property var pages: []
        property bool wide: false
        readonly property bool on: pages.indexOf(root.page) >= 0
        // More than the screen holds (a small screen, a long language): lay it out at the
        // height it needs and scale it down to fit, so nothing runs into the buttons
        readonly property real need: children.length > 0 ? children[0].implicitHeight : 0
        readonly property real fit: need > stage.height ? stage.height / need : 1
        width: wide ? stage.width : Math.min(stage.width, 760)
        height: stage.height / fit
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: on ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        transform: [
            Scale { origin.x: pg.width / 2; xScale: pg.fit; yScale: pg.fit },
            Translate { y: pg.on ? 0 : 14; Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }
        ]
    }
    // A page title; with an icon, the icon sits in a soft circle before it
    // One part of a Times bar
    component TimeSeg: Rectangle {
        id: sg
        required property Item view
        property int from: 0
        property int to: 0
        property string label: ""
        property bool outlined: false
        visible: to > from
        x: sg.view.segX(from, to); width: Math.max(4, sg.view.xAt(to) - sg.view.xAt(from)); height: 14; radius: 7
        border.width: outlined ? 1 : 0; border.color: root.dim
        opacity: hov.containsMouse || sg.view.tip === "" ? 1 : 0.55
        Behavior on opacity { NumberAnimation { duration: 120 } }
        MouseArea {
            id: hov
            anchors.fill: parent; hoverEnabled: true
            onContainsMouseChanged: if (containsMouse) {
                const p = sg.mapToItem(sg.view, sg.width / 2, 0)
                sg.view.tip = sg.label; sg.view.tipX = p.x; sg.view.tipY = p.y
            } else if (sg.view.tip === sg.label) sg.view.tip = ""
        }
    }
    // Done: start to finish, big and on its own, then Oni Blue's work and the person's
    // choices on one time line. Hover a part for its time; the line under it says what the
    // choices added (nothing while the copy ran). Time counts from the copy's start: before
    // it nothing runs, so it isn't counted (owner, 2026-12-03).
    component Times: Item {
        id: tm
        implicitWidth: tcol.implicitWidth; implicitHeight: tcol.implicitHeight
        readonly property real span: Math.max(1, root.tEnd - root.tCopy0)
        readonly property real barW: 250
        function xAt(t) { return (t - root.tCopy0) / span * barW }
        function segX(from, to) { return i18n.rtl ? barW - xAt(to) : xAt(from) }   // time runs right to left too
        property string tip: ""
        property real tipX: 0
        property real tipY: 0
        ColumnLayout {
        id: tcol
        anchors.fill: parent
        spacing: 8
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: i18n.tr("Start to finish")
            color: root.muted; font.family: root.font; font.pixelSize: 14
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.mmss(root.tEnd - root.tCopy0)
            color: root.cream; font.family: root.mono; font.pixelSize: 36; font.weight: Font.DemiBold
        }
        Item { implicitHeight: 14 }
        GridLayout {
            columns: 3; columnSpacing: 14; rowSpacing: 10
            Text { text: "ONI BLUE"; color: root.cream; font.family: root.nameFamily; font.pixelSize: 14; font.letterSpacing: 0.28 }
            Item {
                implicitWidth: tm.barW; implicitHeight: 14
                Rectangle { anchors.fill: parent; radius: 7; color: root.line; opacity: 0.5 }
                TimeSeg { view: tm; from: root.tCopy0; to: root.tCopyEnd; color: root.blue
                      label: i18n.tr("Copy: %1").arg(root.mmss(root.obCopy)) }
                TimeSeg { view: tm; from: root.tCopyEnd; to: root.tInstall; color: "transparent"; outlined: true
                      label: i18n.tr("Waiting for you: %1").arg(root.mmss(root.waitedOnYou)) }
                TimeSeg { view: tm; from: root.tFinish0; to: root.tEnd; color: Qt.lighter(root.blue, 1.35)
                      label: i18n.tr("Finish: %1").arg(root.mmss(root.obFinish)) }
            }
            Text { text: root.mmss(root.obTime); color: root.cream; font.family: root.mono; font.pixelSize: 14 }
            Text { text: i18n.tr("Your choices"); color: root.cream; font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold }
            Item {
                implicitWidth: tm.barW; implicitHeight: 14
                Rectangle { anchors.fill: parent; radius: 7; color: root.line; opacity: 0.5 }
                TimeSeg { view: tm; from: root.tCopy0; to: Math.min(root.tInstall, root.tCopyEnd); color: root.cream
                      label: root.named(i18n.tr("While ONI BLUE copied: %1").arg(root.mmss(root.choicesDuringCopy))) }
                TimeSeg { view: tm; from: root.tCopyEnd; to: root.tInstall; color: root.warn
                      label: i18n.tr("After the copy: %1").arg(root.mmss(root.waitedOnYou)) }
            }
            Text { text: root.mmss(root.choicesTime); color: root.cream; font.family: root.mono; font.pixelSize: 14 }
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: 520; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            text: (root.waitedOnYou === 0 ? i18n.tr("Your choices added no time: you finished while ONI BLUE was copying.")
                   : i18n.tr("Your choices added %1: ONI BLUE waited for you after the copy.").arg(root.mmss(root.waitedOnYou)))
            color: root.muted; font.family: root.font; font.pixelSize: 13
        }
        }
        // The hover tip, over the bars
        Rectangle {
            visible: tm.tip !== ""
            z: 5
            x: Math.max(0, Math.min(tm.width - width, tm.tipX - width / 2)); y: tm.tipY - height - 6
            width: tipText.implicitWidth + 16; height: tipText.implicitHeight + 8; radius: 6
            color: root.night; border.color: root.line
            Text { id: tipText; anchors.centerIn: parent; text: tm.tip; textFormat: root.fmt(text); color: root.cream; font.family: root.font; font.pixelSize: 13 }
        }
    }
    component Title: Text {
        id: tt
        textFormat: root.fmt(text)
        property string icon: ""
        color: root.cream; font.family: root.font; font.pixelSize: 34; font.weight: Font.Bold
        wrapMode: Text.WordWrap
        leftPadding: icon !== "" && root.hasDuo && !i18n.rtl ? 60 : 0
        rightPadding: icon !== "" && root.hasDuo && i18n.rtl ? 60 : 0
        Badge {
            visible: tt.icon !== "" && root.hasDuo
            x: i18n.rtl ? tt.width - width : 0
            icon: tt.icon; size: 46
            y: Math.round((tt.font.pixelSize * 1.21 - size) / 2)
        }
    }
    component Sub: Text {
        textFormat: root.fmt(text)
        color: root.muted; font.family: root.font; font.pixelSize: 16; wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
    // A small heading; with an icon, the icon goes before it in Onibi blue
    component Label: Text {
        id: lbl
        property string icon: ""
        color: root.cream; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold
        leftPadding: icon !== "" && root.hasDuo && !i18n.rtl ? font.pixelSize + 12 : 0
        rightPadding: icon !== "" && root.hasDuo && i18n.rtl ? font.pixelSize + 12 : 0
        Icon {
            x: i18n.rtl ? lbl.width - width : 0
            name: lbl.icon; size: lbl.font.pixelSize + 5; color: root.blue
            y: Math.round((lbl.font.pixelSize * 1.21 - size) / 2)
        }
    }
    component Cap: Text {
        color: root.dim; font.family: root.font; font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.2
        font.capitalization: Font.AllUppercase
    }
    // A label, the control(s) given as children, and a short hint below
    component Labeled: ColumnLayout {
        id: lb
        property string label: ""
        property string icon: ""
        property string hint: ""
        property bool hintWarn: false
        default property alias content: slot.data
        spacing: 6
        Label { text: lb.label; icon: lb.icon }
        ColumnLayout { id: slot; Layout.fillWidth: true; spacing: 0 }
        Text {
            Layout.fillWidth: true
            visible: lb.hint !== ""
            text: lb.hint
            textFormat: root.fmt(text)
            wrapMode: Text.WordWrap
            color: lb.hintWarn ? root.warn : root.dim
            font.family: root.font; font.pixelSize: 13
        }
    }
    component Btn: Rectangle {
        id: b
        property string text: ""
        property string icon: ""            // a Phosphor duotone icon before the text
        property string iconAfter: ""       // ... or after it (Next →)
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
        Row {
            id: bl
            anchors.centerIn: parent
            spacing: 8
            Icon { name: root.flip(b.icon); size: 20; color: b.ghost ? root.blue : root.night; anchors.verticalCenter: parent.verticalCenter }
            Text { text: b.text; textFormat: root.fmt(text); color: b.ghost ? root.cream : root.night; font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
            Icon { name: root.flip(b.iconAfter); size: 20; color: b.ghost ? root.blue : root.night; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; enabled: b.enabled; cursorShape: Qt.PointingHandCursor; onClicked: b.picked() }
    }
    component Chip: Rectangle {
        id: c
        property string text: ""
        property string icon: ""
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
        Row {
            id: cl
            anchors.centerIn: parent
            spacing: 7
            Icon { name: c.icon; size: 17; color: c.on ? root.night : root.blue; anchors.verticalCenter: parent.verticalCenter }
            Text { text: c.text; color: c.on ? root.night : root.cream; font.family: root.font; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
        }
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
            x: t.on !== i18n.rtl ? t.width - width - 3 : 3
            color: root.cream
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.picked() }
    }
    // Privacy in setup: a choice that sends something off this computer, uses your location
    // or signs in to an account gets this tag and a note saying who gets what. The same
    // look everywhere, so it's easy to spot (owner, 2026-11-29; docs/MAINTAINING.md).
    component PrivacyTag: Rectangle {
        implicitWidth: ptR.implicitWidth + 14; implicitHeight: 20; radius: 10
        color: root.blue
        Row {
            id: ptR
            anchors.centerIn: parent
            spacing: 4
            Icon { name: "shield-check"; size: 13; color: root.night; fill: 0.3; anchors.verticalCenter: parent.verticalCenter }
            Text { text: i18n.tr("PRIVACY"); color: root.night; font.family: root.font; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1; anchors.verticalCenter: parent.verticalCenter }
        }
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
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: pn.text; textFormat: root.fmt(text); color: root.cream; font.family: root.font; font.pixelSize: 12 }
        }
    }
    // A round account picture (an avatar id), or the initials when there's none
    component Face: Item {
        id: face
        property int size: 48
        property string pic: ""
        property string who: ""
        implicitWidth: size; implicitHeight: size
        width: size; height: size
        Rectangle {
            anchors.fill: parent; radius: width / 2
            visible: face.pic === ""
            gradient: Gradient {
                GradientStop { position: 0; color: root.blue }
                GradientStop { position: 1; color: "#2B5FD0" }
            }
            Text { anchors.centerIn: parent; text: root.initials(face.who); color: root.cream; font.family: root.font; font.pixelSize: Math.round(parent.width * 0.37); font.weight: Font.Bold }
        }
        // A Canvas, not a ClippingRectangle: that needs shaders, and a computer on software
        // drawing (safe graphics) shows nothing then. A new Canvas for each picture: one
        // Canvas told to load another picture kept showing the first (Shuffle, a click).
        Repeater {
            model: face.pic !== "" ? [face.pic] : []
            Canvas {
                id: cv
                required property string modelData
                readonly property string src: root.avatarUrl(modelData)
                width: face.size; height: face.size
                Component.onCompleted: { loadImage(src); if (isImageLoaded(src)) requestPaint() }
                onImageLoaded: requestPaint()
                onPaint: {
                    const c = getContext("2d")
                    c.reset()
                    if (!isImageLoaded(src)) return
                    c.beginPath(); c.arc(width / 2, height / 2, width / 2, 0, 2 * Math.PI); c.closePath(); c.clip()
                    c.drawImage(src, 0, 0, width, height)
                }
            }
        }
    }
    // A scroll bar beside a Flickable (or a list or grid): a track, and a thumb to drag
    component ScrollTrack: Rectangle {
        id: st
        required property Flickable flick
        visible: flick.visible && flick.contentHeight > flick.height
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: 6; radius: 3
        color: root.panel
        Rectangle {
            width: parent.width; radius: 3
            color: thumb.pressed || thumb.containsMouse ? root.blue : root.line
            y: st.flick.visibleArea.yPosition * parent.height
            height: Math.max(24, st.flick.visibleArea.heightRatio * parent.height)
            MouseArea {
                id: thumb
                anchors { fill: parent; margins: -4 }
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                property real startY: 0
                property real startC: 0
                onPressed: m => { startY = mapToItem(null, 0, m.y).y; startC = st.flick.contentY }
                onPositionChanged: m => {
                    if (!pressed) return
                    const d = mapToItem(null, 0, m.y).y - startY
                    const max = st.flick.contentHeight - st.flick.height
                    st.flick.contentY = Math.max(0, Math.min(max, startC + d * st.flick.contentHeight / st.flick.height))
                }
            }
        }
    }
    // One short line under a page's choices, the same look on every page (owner,
    // 2026-12-02): where they can be changed later, or (final) what stays after the install
    component Later: RowLayout {
        id: lt
        property string text: ""
        property bool final: false
        Layout.fillWidth: true
        spacing: 10
        Icon { name: lt.final ? "lock-simple" : "sliders-horizontal"; size: 18; color: lt.final ? root.warn : root.blue; Layout.alignment: Qt.AlignTop }
        Text {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            text: lt.text
            color: lt.final ? root.cream : root.muted; font.family: root.font; font.pixelSize: 14
        }
    }
    // A compact switch row inside a group: icon, title (with the picks that turn it on, as
    // tags), one line and a switch. The whole row is clickable.
    component OptRow: Item {
        id: orow
        property string title: ""
        property string icon: ""
        property string text: ""
        property var tags: []             // fromChoices ids that start it on
        property bool on: false
        signal picked()
        Layout.fillWidth: true
        implicitHeight: orl.implicitHeight + 16
        opacity: enabled ? 1 : 0.55
        Behavior on opacity { NumberAnimation { duration: 160 } }
        MouseArea { anchors.fill: parent; enabled: orow.enabled; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: orow.picked() }
        RowLayout {
            id: orl
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 12
            Icon { name: orow.icon; size: 22; color: orow.on ? root.blue : root.muted; Layout.alignment: Qt.AlignTop; Layout.topMargin: 1 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Label { text: orow.title; font.pixelSize: 14 }
                    Repeater {
                        model: orow.tags
                        Rectangle {
                            required property string modelData
                            readonly property bool now: root.comingFrom === modelData
                            width: tagT.implicitWidth + 12; height: 18; radius: 9
                            y: 1
                            color: now ? root.blue : "transparent"
                            border.color: now ? root.blue : root.line
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Text {
                                id: tagT; anchors.centerIn: parent
                                text: root.fromChoices.find(c => c.id === parent.modelData).t
                                color: parent.now ? root.night : root.muted; font.family: root.font; font.pixelSize: 10; font.weight: Font.DemiBold
                            }
                        }
                    }
                }
                Text { Layout.fillWidth: true; text: orow.text; textFormat: root.fmt(text); wrapMode: Text.WordWrap; color: root.muted; font.family: root.font; font.pixelSize: 12 }
            }
            Toggle { on: orow.on; enabled: orow.enabled; activeFocusOnTab: orow.enabled; onPicked: if (orow.enabled) orow.picked() }
        }
    }
    // What happens when the computer is turned on, for the picked unlock (root.unlockMode):
    // the start-up screen, then the login screen, then the desktop. It must say what
    // really happens (oni-pin, oni-install; docs/MAINTAINING.md -> PIN and TPM): the
    // password at start-up opens the PIN for the login screen at once; with the TPM no
    // password is typed at start-up, so the login screen asks for it once first.
    component UnlockFlow: Rectangle {
        id: uf
        readonly property string m: root.unlockMode
        implicitHeight: ufc.implicitHeight + 40
        radius: 20
        color: root.panel
        border.color: root.line
        ColumnLayout {
            id: ufc
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
            spacing: 0
            Cap { text: i18n.tr("When you turn it on"); color: root.blue; Layout.bottomMargin: 14 }
            FlowStep { icon: "power"; title: i18n.tr("The computer starts") }
            FlowStep {
                title: i18n.tr("Start-up screen")
                skipped: uf.m === "none"
                screen: uf.m === "none" ? "" : "password"
                text: uf.m === "none" ? i18n.tr("Nothing to type: the disk isn't locked.")
                    : (root.hasChip ? i18n.tr("Your password unlocks the disk, checked by this computer's security chip.")
                        : i18n.tr("Your password unlocks the disk. You choose it here."))
                        + " " + i18n.tr("You get a recovery key at the end, in case you forget it.")
            }
            FlowStep {
                title: i18n.tr("Login screen")
                account: true
                screen: uf.m === "pin" ? "pin" : "password"
                text: uf.m === "pin" ? i18n.tr("Your PIN logs you in and unlocks the screen. The password at start-up already counts.")
                    : i18n.tr("Your password logs you in.")
            }
            FlowStep { icon: "desktop"; title: i18n.tr("Your desktop"); last: true }
            Text {
                Layout.fillWidth: true; Layout.topMargin: 12
                visible: root.usesPin
                wrapMode: Text.WordWrap
                text: i18n.tr("The PIN works for 72 hours after your password, then asks for the password once more. Your password always works too.")
                color: root.dim; font.family: root.font; font.pixelSize: 11
            }
        }
    }
    // One step of UnlockFlow: a dot on the rail, its name, a tiny screen with the field
    // you type into (password: long, PIN: short), and a line on what it does
    component FlowStep: RowLayout {
        id: fs
        property string icon: ""
        property string title: ""
        property string text: ""
        property string screen: ""       // "", "password" or "pin"
        property bool account: false     // the login screen: your picture above the field
        property bool skipped: false
        property bool last: false
        Layout.fillWidth: true
        spacing: 12
        Item {
            Layout.preferredWidth: 26
            Layout.fillHeight: true
            Rectangle {                  // the rail down to the next step
                visible: !fs.last
                x: 12; y: 28; width: 2; height: parent.height - 30; radius: 1
                color: root.line
            }
            Rectangle {
                width: 26; height: 26; radius: 13
                color: fs.skipped ? "transparent" : Qt.rgba(0.31, 0.55, 0.96, 0.16)
                border.color: fs.skipped ? root.line : Qt.rgba(0.31, 0.55, 0.96, 0.6)
                Behavior on color { ColorAnimation { duration: 220 } }
                Icon {
                    anchors.centerIn: parent; size: 15
                    name: fs.icon !== "" ? fs.icon : fs.account ? "user" : "lock-key"
                    color: fs.skipped ? root.dim : root.blue
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: fs.last ? 0 : 12
            spacing: 6
            Text {
                text: fs.title; Layout.topMargin: 4
                color: fs.skipped ? root.dim : root.cream; font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold
                Behavior on color { ColorAnimation { duration: 220 } }
            }
            // The tiny screen: it folds away when there's nothing to type
            Rectangle {
                id: shot
                readonly property bool pin: fs.screen === "pin"
                Layout.fillWidth: true
                Layout.preferredHeight: fs.screen !== "" ? 58 : 0
                opacity: fs.screen !== "" ? 1 : 0
                Behavior on Layout.preferredHeight { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 220 } }
                visible: Layout.preferredHeight > 0.5
                clip: true
                radius: 10
                color: "#070B16"; border.color: root.line
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: fs.account ? root.blue : "transparent"
                        border.color: fs.account ? root.blue : root.line
                        Text { visible: fs.account && root.fullName.trim() !== ""; anchors.centerIn: parent; text: root.initials(root.fullName); color: root.cream; font.family: root.font; font.pixelSize: 10; font.weight: Font.Bold }
                        Icon { visible: !fs.account || root.fullName.trim() === ""; anchors.centerIn: parent; name: fs.account ? "user" : "lock-key"; size: 15; color: fs.account ? root.cream : root.muted }
                    }
                    ColumnLayout {
                        spacing: 3
                        Text {
                            text: shot.pin ? i18n.tr("PIN") : i18n.tr("Password")
                            color: shot.pin ? root.blue : root.muted
                            font.family: root.font; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1; font.capitalization: Font.AllUppercase
                        }
                        // The field: ten dots for a password, four for a PIN; they fade as it changes
                        Rectangle {
                            width: 132; height: 20; radius: 10
                            color: root.night; border.color: shot.pin ? Qt.rgba(0.31, 0.55, 0.96, 0.7) : root.line
                            Behavior on border.color { ColorAnimation { duration: 220 } }
                            Row {
                                anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                                spacing: 4
                                Repeater {
                                    model: 10
                                    Rectangle {
                                        required property int index
                                        width: 5; height: 5; radius: 2.5
                                        color: root.cream
                                        opacity: index < (shot.pin ? 4 : 10) ? 0.9 : 0
                                        Behavior on opacity { NumberAnimation { duration: 200 + 30 * index } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                visible: fs.text !== ""
                text: fs.text
                color: root.muted; font.family: root.font; font.pixelSize: 12
            }
        }
    }
    // One thing this PC could share: what it is, what it sends, and a switch (off at first).
    // The whole row is clickable; Tab stops on the switch.
    component ShareRow: Rectangle {
        id: sr
        property string title: ""
        property string icon: ""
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
            Badge { visible: sr.icon !== "" && root.hasDuo; icon: sr.icon; size: 42; tint: sr.on ? root.blue : root.muted }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Label { text: sr.title; Layout.fillWidth: true; wrapMode: Text.WordWrap }   // narrow cards wrap, never push the switch out
                Text { Layout.fillWidth: true; text: sr.text; wrapMode: Text.WordWrap; color: root.muted; font.family: root.font; font.pixelSize: 13 }
            }
            Toggle { on: sr.on; onPicked: sr.picked() }
        }
    }
    // A text field. Tab and Shift+Tab move between fields; Enter says accepted().
    // The password and "Type it again", with its strength line: on the Disk screen when
    // encrypting (then it's a rule: strongOk), else on the Account screen (a tip)
    component PassFields: RowLayout {
        id: pf
        spacing: 16
        function focusIt() { pfMain.focusIt() }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            spacing: 6
            Label { icon: "lock-key"; text: i18n.tr("Password") }
            Field {
                id: pfMain
                text: root.password
                Layout.fillWidth: true; secret: true; placeholder: i18n.tr("Choose a password")
                revealed: root.showPassword; sharedReveal: true
                onRevealClicked: root.showPassword = !root.showPassword
                onEdited: t => root.password = t
                onAccepted: root.page === 3 && root.accountOk ? root.accountNext() : root.page === 1 && root.passOk && root.disk !== null ? (root.page = 2) : focusNext()
            }
            // Strength: a tip, or the rule when it locks the disk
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
                color: root.encrypt && root.password !== "" && !root.strongOk ? root.warn : root.pwLevel === 0 ? root.dim : root.muted
                text: root.encrypt ? (root.strongOk ? (root.pwLevel >= 4 ? i18n.tr("Strong password.") : i18n.tr("Good password."))
                        : root.hasChip ? i18n.tr("At least 6 characters, not a common one: it locks the disk. This computer's security chip stops anyone guessing it.")
                        : i18n.tr("At least 10 characters, hard to guess: it locks the disk. A few words with spaces are easy to remember."))
                    : ([i18n.tr("Any password works. A few words with spaces are easy to remember and hard to guess."),
                        i18n.tr("Easy to guess. A longer one, or a few words, is safer."),
                        i18n.tr("Fair. A few more letters or another word make it stronger."),
                        i18n.tr("Good password."),
                        i18n.tr("Strong password.")][root.pwLevel]) + (root.pwLevel > 0 ? " " + i18n.tr("Just a tip: any password works.") : "")
            }
        }
        Labeled {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            label: i18n.tr("Type it again"); icon: "lock-key"
            hint: root.password2 === "" ? i18n.tr("To make sure there's no typo.") : (root.password2 === root.password ? "✓ " + i18n.tr("They match.") : i18n.tr("They don't match yet."))
            hintWarn: root.password2 !== "" && root.password2 !== root.password
            Field {
                Layout.fillWidth: true; secret: true; placeholder: i18n.tr("Same password")
                revealed: root.showPassword; sharedReveal: true
                onRevealClicked: root.showPassword = !root.showPassword
                bad: root.password2 !== "" && root.password2 !== root.password
                text: root.password2
                onEdited: t => root.password2 = t
                onAccepted: root.page === 3 && root.accountOk ? root.accountNext() : root.page === 1 && root.passOk && root.disk !== null ? (root.page = 2) : focusNext()
            }
        }
    }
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
            Accessible.name: f.revealed ? i18n.tr("Hide password") : i18n.tr("Show password")
            Icon {
                anchors.centerIn: parent
                name: f.revealed ? "eye-slash" : "eye"; size: 21; color: root.cream
                opacity: eyeMa.containsMouse ? 1 : 0.6
                scale: eyeMa.pressed ? 0.9 : 1
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Behavior on scale { NumberAnimation { duration: 90 } }
            }
            Text {
                visible: !root.hasDuo
                anchors.centerIn: parent
                text: f.revealed ? i18n.tr("Hide") : i18n.tr("Show")
                color: root.muted; font.family: root.font; font.pixelSize: 12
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
                    text: root.copyState === "done" ? i18n.tr("ONI BLUE is on the disk")
                        : root.startIdx >= root.startOrder.indexOf("apps") ? i18n.tr("Adding your apps in the background") : i18n.tr("Copying ONI BLUE in the background")
                    color: root.cream; font.family: root.font; font.pixelSize: 14; font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: root.copyState === "done" ? i18n.tr("Ready when you are")
                        : root.startIdx >= root.startOrder.indexOf("apps") ? (root.said(root.details["apps"] || "") || i18n.tr("From the installer"))
                        : (root.copyTotal > 0 ? i18n.tr("%1 of %2").arg(root.human(Math.min(root.copyBytes, root.copyTotal))).arg(root.human(root.copyTotal)) : (root.current ? root.current.t : i18n.tr("Starting")) + "…")
                    color: root.muted; font.family: root.font; font.pixelSize: 12
                }
            }
            Text { visible: root.copyState !== "done" || !root.hasDuo; text: root.copyState === "done" ? "✓" : Math.round(root.copyPct) + "%"; color: root.blue; font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold }
            Icon { visible: root.copyState === "done"; name: "check-circle"; size: 24; color: root.blue }
        }
    }
}
