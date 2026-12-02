// Oni Blue: Android apps. Sets up Android (Waydroid) and its app stores, shows every
// step, and fixes what's broken: Aurora Store, Google Play or both, F-Droid with each.
// /usr/bin/oni-android does the work. Tasks run as a background job
// (oni-android job ...), so closing this window never stops a download; the window
// reads the job's log to show progress. Opened by /usr/libexec/oni-blue/android-app.
// Colors and fonts come from DMS (~/.cache/dms), so it follows the wallpaper. Its glass
// is DMS's Window opacity, like any app window. Nothing here writes DMS's files.
//
// Testing: ONI_ANDROID_CMD=<fake helper> swaps the helper, and ONI_ANDROID_SHOT=<png>
// saves a picture of the window and quits (docs/MAINTAINING.md → Android apps).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    readonly property string helper: Quickshell.env("ONI_ANDROID_CMD") || "/usr/bin/oni-android"
    readonly property string registerUrl: "https://www.google.com/android/uncertified"
    OniI18n { id: i18n }

    // ---- what the helper says (oni-android status --json) ---------------------
    property var st: ({})
    property bool loaded: false
    Process {
        id: statusProc
        command: [root.helper, "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.st = JSON.parse(text); root.loaded = true } catch (e) {}
            }
        }
    }
    function refresh() { if (!statusProc.running) statusProc.running = true }
    Timer {
        interval: root.busy ? 2000 : 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Timer { id: refreshSoon; interval: 800; onTriggered: root.refresh() }

    // ---- tasks ------------------------------------------------------------------
    property bool starting: false          // a task was started; the helper hasn't seen it yet
    Timer { id: startingOff; interval: 8000; onTriggered: root.starting = false }
    readonly property string busyKind: st.busy || ""
    onBusyKindChanged: if (busyKind !== "") starting = false
    readonly property bool busy: busyKind !== "" || starting
    property bool ranRegister: false       // Register was pressed in this window
    property string handledId: ""
    property string dismissed: ""
    property bool confirmRemove: false
    function run(args) {
        if (busy) return
        dismissed = ""
        confirmRemove = false
        ranRegister = args[0] === "register"
        handledId = ""
        logText = ""
        starting = true
        startingOff.restart()
        Quickshell.execDetached([helper, "job"].concat(args))
        refreshSoon.restart()
    }
    function openRegister() {
        Quickshell.execDetached(["/usr/libexec/oni-blue/launch", "xdg-open", registerUrl])
    }

    // ---- the last task's log ------------------------------------------------------
    property string logText: ""
    FileView {
        id: logFile
        path: root.st.log || ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.logText = text()
        onLoadFailed: root.logText = ""
    }
    readonly property int lastStepAt: logText.lastIndexOf("\n# ") >= 0 ? logText.lastIndexOf("\n# ") : (logText.startsWith("# ") ? 0 : -1)
    readonly property string stepText: {
        const lines = logText.split(/[\r\n]+/)
        for (let i = lines.length - 1; i >= 0; i--) if (lines[i].startsWith("# ")) return lines[i].slice(2)
        return ""
    }
    // Waydroid's download progress: "[Downloading] 123.45 MB/987.65 MB ..." (after the last step)
    readonly property var download: {
        const at = logText.lastIndexOf("[Downloading]")
        if (at < 0 || at < lastStepAt) return null
        const m = logText.slice(at).match(/\[Downloading\]\s*([\d.]+)\s*MB\/([\d.]+)\s*MB/)
        return m ? { done: Number(m[1]), total: Number(m[2]) } : null
    }
    readonly property string result: {
        const m = logText.match(/^(OK|ERROR): .*$/mg)
        return m ? m[m.length - 1] : ""
    }
    readonly property bool resultIsError: result.startsWith("ERROR: ")
    readonly property string deviceId: {
        const m = logText.match(/^ID: (\d+)/m)
        return m ? m[1] : ""
    }
    // Register: the job can't hold the clipboard, so this window copies the ID and
    // opens Google's page, once, for a Register pressed here
    onDeviceIdChanged: {
        if (deviceId && ranRegister && deviceId !== handledId) {
            handledId = deviceId
            Quickshell.clipboardText = deviceId
            openRegister()
        }
    }

    // ---- what's picked, what's there --------------------------------------------
    readonly property string current: st.wanted && st.wanted !== "none" ? st.wanted : ""
    property string pick: ""
    property bool pickTouched: false
    onCurrentChanged: if (!pickTouched) pick = current
    readonly property bool wantsGoogle: current === "google" || current === "both"
    readonly property bool wantsAurora: current === "nogoogle" || current === "both"
    function imageFor(m) { return m === "nogoogle" ? "nogoogle" : "google" }
    readonly property bool imageOk: current !== "" && st.image === imageFor(current)
    readonly property var apps: st.apps || ({})
    readonly property bool appsOk: !!apps.fdroid && (!wantsAurora || !!apps.aurora) && (!wantsGoogle || !!apps.play)
    readonly property bool needsFix: loaded && current !== "" && !busy && (!imageOk || !appsOk || st.binder === false)
    readonly property bool installerWaits: ["waiting", "retrying"].indexOf(st.firstboot || "") >= 0 && !imageOk

    function choiceName(id) { const c = choices.find(x => x.id === id); return c ? c.name : id }
    function jobTitle(j) {
        const w = (j || "").split(" ")
        switch (w[0]) {
            case "setup": return i18n.tr("Setting up %1").arg(w[1] === "both" ? i18n.tr("Google Play and Aurora Store") : choiceName(w[1] || ""))
            case "repair": return i18n.tr("Checking and fixing")
            case "start": return i18n.tr("Starting Android")
            case "stop": return i18n.tr("Stopping Android")
            case "register": return i18n.tr("Getting this computer's ID")
            case "reset-play": return i18n.tr("Resetting Play Store")
            case "remove": return i18n.tr("Removing Android")
        }
        return i18n.tr("Working")
    }
    readonly property string headline: {
        if (!loaded) return i18n.tr("Checking...")
        if (busyKind === "firstboot") return i18n.tr("Downloading Android, as picked in the installer")
        if (busyKind === "finish") return i18n.tr("Starting Android for the first time")
        if (busy) return jobTitle(starting ? "" : st.job) + "..."
        if (current === "") return i18n.tr("Android isn't set up")
        if (installerWaits) return i18n.tr("Android downloads soon")
        if (needsFix) return i18n.tr("Something's missing")
        return i18n.tr("Ready")
    }
    readonly property string subline: {
        if (!loaded) return ""
        if (busyKind === "firstboot") return i18n.tr("About 1 GB. It goes on in the background, and a notice says when it's done.")
        if (busy) return i18n.tr("You can close this window. It keeps going, and a notice says when it's done.")
        if (current === "") return i18n.tr("Pick an app store below to start. Android apps then open in their own windows, like other apps.")
        if (installerWaits) return st.firstboot === "retrying" ? i18n.tr("The download from the installer failed. It tries again in a few minutes, or press Repair now.")
                                                               : i18n.tr("It waits for the internet. Or press Repair to start now.")
        if (needsFix) return i18n.tr("Press Repair. It checks every step below and fixes what's missing.")
        return st.running ? i18n.tr("Android is running. Stop it any time to free its memory.")
                          : i18n.tr("Open an Android app from the launcher, and Android starts by itself.")
    }

    readonly property var choices: [
        { id: "nogoogle", name: "Aurora Store", tag: i18n.tr("Oni Blue's pick"),
          text: i18n.tr("Apps from the Play Store, with no Google account. F-Droid comes too, for free, open-source apps."),
          privacy: i18n.tr("Aurora Store borrows a shared, anonymous Google account from Aurora's own server, then downloads from Google Play. Aurora and Google see your internet address and device type, not who you are. F-Droid needs no account.") },
        { id: "google", name: "Google Play", tag: "",
          text: i18n.tr("The real Play Store, signed in with your Google account, and F-Droid. One step after setup: register this computer with Google."),
          privacy: i18n.tr("You sign in to Google, and Google Play Services run inside Android. Google sees your account, your apps and this computer, as on an Android phone.") },
        { id: "both", name: i18n.tr("Both"), tag: "",
          text: i18n.tr("Google Play and Aurora Store side by side, and F-Droid. Get the apps you'd rather not tie to your account from Aurora."),
          privacy: i18n.tr("Google Play signs in to your Google account and sees your apps and this computer, as on a phone. Aurora Store uses a shared, anonymous account. F-Droid needs no account.") }
    ]
    readonly property bool pickChanges: pick !== "" && pick !== current
    readonly property bool pickDownloads: pick !== "" && st.image !== imageFor(pick)

    // Every step, in order: k id, t title, s ok|bad|wait|off|todo, d detail, a action
    readonly property var checks: {
        const c = []
        if (current === "" || !loaded) return c
        let dl
        if (imageOk) dl = { s: "ok", d: st.image === "google" ? i18n.tr("With Google Play Services") : i18n.tr("Without Google") }
        else if (busyKind === "firstboot") dl = { s: "wait", d: i18n.tr("Downloading now, as picked in the installer") }
        else if (st.firstboot === "retrying") dl = { s: "wait", d: i18n.tr("The download failed. It tries again by itself, or press Repair.") }
        else if (st.firstboot === "waiting") dl = { s: "wait", d: i18n.tr("Waits for the internet, then downloads") }
        else if (st.image && st.image !== "none") dl = { s: "bad", d: st.image === "google" ? i18n.tr("Android with Google is here, but these stores need Android without Google") : i18n.tr("Android without Google is here, but Google Play needs Android with Google") }
        else dl = { s: "bad", d: i18n.tr("Not downloaded yet") }
        c.push({ k: "download", t: i18n.tr("Android downloaded"), s: dl.s, d: dl.d, a: "" })
        if (st.binder === false)
            c.push({ k: "binder", t: i18n.tr("Kernel support"), s: "bad", d: i18n.tr("This kernel has no binder, which Android needs. Copy the report and send it to us."), a: "" })
        if (imageOk) {
            c.push({ k: "service", t: i18n.tr("Android's service"), s: st.container ? "ok" : "bad",
                     d: st.container ? i18n.tr("On") : i18n.tr("Off. Repair turns it on."), a: "" })
            c.push({ k: "run", t: i18n.tr("Android"), s: st.running ? (st.booted ? "ok" : "wait") : "off",
                     d: st.running ? (st.booted ? i18n.tr("Running") : i18n.tr("Starting...")) : i18n.tr("Stopped. It starts when you open an Android app."),
                     a: st.running ? "stop" : "start" })
        }
        if (wantsGoogle) c.push({ k: "play", t: i18n.tr("Play Store in the launcher"), s: apps.play ? "ok" : "bad", d: apps.play ? i18n.tr("Added") : i18n.tr("Missing"), a: "" })
        if (wantsAurora) c.push({ k: "aurora", t: i18n.tr("Aurora Store in the launcher"), s: apps.aurora ? "ok" : "bad", d: apps.aurora ? i18n.tr("Added") : i18n.tr("Missing"), a: "" })
        c.push({ k: "fdroid", t: i18n.tr("F-Droid in the launcher"), s: apps.fdroid ? "ok" : "bad", d: apps.fdroid ? i18n.tr("Added") : i18n.tr("Missing"), a: "" })
        if (wantsGoogle && imageOk)
            c.push({ k: "register", t: i18n.tr("Registered with Google"), s: st.registered ? "ok" : "todo",
                     d: st.registered ? i18n.tr("Done on %1. Do it again if Play Store says this device isn't certified.").arg(st.registered)
                                      : i18n.tr("Needed once, so Play Store lets you sign in"),
                     a: "register" })
        // While a task runs, what isn't done yet is on its way, not broken
        if (busy) for (const x of c) if (x.s === "bad") { x.s = "todo"; x.d = i18n.tr("Not yet") }
        return c
    }

    // ---- colors and fonts (DMS, with Oni Blue night as the fallback) ---------------
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/dms"
    FileView { id: colorFile; path: root.cacheDir + "/dms-colors.json"; blockLoading: true; watchChanges: true; onFileChanged: reload() }
    FileView { id: typeFile; path: root.cacheDir + "/dms-typography.json"; blockLoading: true }
    readonly property var dms: {
        try {
            const c = JSON.parse(colorFile.text())
            const m = c.mode === "light" ? "light" : "dark"
            return (c.colors && c.colors[m]) || {}
        } catch (e) { return {} }
    }
    function col(name, fallback) { return (dms && dms[name]) ? dms[name] : fallback }
    readonly property color surface: col("surface_container", "#161A24")
    readonly property color card: col("surface_container_high", "#1E2330")
    readonly property color cardHi: col("surface_container_highest", "#272D3B")
    readonly property color ink: col("on_surface", "#E2E2E9")
    readonly property color dim: col("on_surface_variant", "#A9AEBC")
    readonly property color primary: col("primary", "#ADC6FF")
    readonly property color inkOnPrimary: col("on_primary", "#002E69")
    readonly property color primaryContainer: col("primary_container", "#2D4678")
    readonly property color inkOnPrimaryContainer: col("on_primary_container", "#D9E2FF")
    readonly property color err: col("error", "#FFB4AB")
    readonly property color errContainer: col("error_container", "#93000A")
    readonly property color inkOnErrContainer: col("on_error_container", "#FFDAD6")
    readonly property color outline: col("outline_variant", "#44474F")
    readonly property color blue: "#4F8DF5"     // the PRIVACY tag: Oni Blue's own, the same everywhere
    readonly property color night: "#0A1020"
    readonly property string font: {
        try { return JSON.parse(typeFile.text()).fontFamily || "Inter" } catch (e) { return "Inter" }
    }
    FontLoader {
        id: iconFont
        source: "file:///usr/share/quickshell/dms/DCommon/assets/fonts/material-design-icons/variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
    }
    readonly property bool hasIcons: iconFont.status === FontLoader.Ready
    readonly property string icons: iconFont.name || "Material Symbols Rounded"
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ---- the window -------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: i18n.tr("Android apps")
        implicitWidth: 700
        implicitHeight: Math.min(900, Math.max(560, (screen ? screen.height : 1000) - 140))
        color: root.surface
        visible: true
        onVisibleChanged: if (!visible) Qt.quit()

        Rectangle {
          id: bg
          anchors.fill: parent
          color: root.surface
          LayoutMirroring.enabled: i18n.rtl
          LayoutMirroring.childrenInherit: true

          Flickable {
            id: flick
            anchors.fill: parent
            contentWidth: width
            contentHeight: page.implicitHeight + 56
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            focus: true
            Keys.onEscapePressed: Qt.quit()

            ColumnLayout {
                id: page
                x: 32; y: 28
                width: flick.width - 64
                spacing: 18

                // ---- header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Image {
                        source: "file:///usr/share/icons/hicolor/512x512/apps/waydroid.png"
                        Layout.preferredWidth: 56; Layout.preferredHeight: 56
                        sourceSize: Qt.size(112, 112)
                        smooth: true
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: i18n.tr("Android apps")
                            font.family: root.font; font.pixelSize: 26; font.weight: Font.DemiBold
                            color: root.ink
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.headline
                            font.family: root.font; font.pixelSize: 15; font.weight: Font.Medium
                            color: root.needsFix ? root.err : root.primary
                            wrapMode: Text.WordWrap
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.subline
                    font.family: root.font; font.pixelSize: 14
                    color: root.dim
                    wrapMode: Text.WordWrap
                }

                // ---- progress, while a task runs
                Rectangle {
                    Layout.fillWidth: true
                    visible: root.busy
                    radius: 18
                    color: root.card
                    implicitHeight: prog.implicitHeight + 32
                    ColumnLayout {
                        id: prog
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        spacing: 10
                        RowLayout {
                            spacing: 12
                            Spinner {}
                            Text {
                                Layout.fillWidth: true
                                text: root.busyKind === "firstboot" ? i18n.tr("Downloading Android...")
                                      : root.stepText || i18n.tr("Starting...")
                                font.family: root.font; font.pixelSize: 15
                                color: root.ink
                                wrapMode: Text.WordWrap
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            visible: root.download !== null
                            implicitHeight: 8
                            radius: 4
                            color: root.cardHi
                            Rectangle {
                                width: root.download && root.download.total > 0
                                       ? parent.width * Math.min(1, root.download.done / root.download.total) : 0
                                anchors.left: parent.left   // mirrored for right-to-left
                                height: parent.height
                                radius: 4
                                color: root.primary
                                Behavior on width { NumberAnimation { duration: 400 } }
                            }
                        }
                        Text {
                            visible: root.download !== null
                            text: root.download ? i18n.tr("%1 of %2 MB").arg(Math.round(root.download.done)).arg(Math.round(root.download.total)) : ""
                            font.family: root.font; font.pixelSize: 12
                            color: root.dim
                        }
                    }
                }

                // ---- how the last task ended
                Rectangle {
                    Layout.fillWidth: true
                    visible: !root.busy && root.result !== "" && root.result !== root.dismissed
                    radius: 18
                    color: root.resultIsError ? root.errContainer : root.primaryContainer
                    implicitHeight: res.implicitHeight + 28
                    RowLayout {
                        id: res
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 10 }
                        spacing: 12
                        Text {
                            visible: root.hasIcons
                            text: root.resultIsError ? "error" : "check_circle"
                            font.family: root.icons; font.pixelSize: 22
                            color: root.resultIsError ? root.inkOnErrContainer : root.inkOnPrimaryContainer
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.result.replace(/^(OK|ERROR): /, "")
                            font.family: root.font; font.pixelSize: 14
                            color: root.resultIsError ? root.inkOnErrContainer : root.inkOnPrimaryContainer
                            wrapMode: Text.WordWrap
                        }
                        IconBtn {
                            icon: "close"
                            tint: root.resultIsError ? root.inkOnErrContainer : root.inkOnPrimaryContainer
                            onClicked: root.dismissed = root.result
                        }
                    }
                }

                // ---- Google's registration step, once the ID is here
                Rectangle {
                    Layout.fillWidth: true
                    visible: root.deviceId !== "" && (root.st.job || "").startsWith("register") && root.wantsGoogle
                    radius: 18
                    color: root.card
                    border.color: root.alpha(root.primary, 0.5)
                    implicitHeight: reg.implicitHeight + 32
                    ColumnLayout {
                        id: reg
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        spacing: 10
                        Text {
                            text: i18n.tr("Register this computer with Google")
                            font.family: root.font; font.pixelSize: 16; font.weight: Font.DemiBold
                            color: root.ink
                        }
                        RowLayout {
                            spacing: 12
                            Text {
                                text: root.deviceId
                                font.family: "monospace"; font.pixelSize: 18; font.weight: Font.DemiBold
                                color: root.primary
                            }
                            Btn { text: i18n.tr("Copy"); icon: "content_copy"; onClicked: Quickshell.clipboardText = root.deviceId }
                            Btn { text: i18n.tr("Open Google's page"); icon: "open_in_new"; kind: "primary"; onClicked: root.openRegister() }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: i18n.tr("1. The ID is copied. Paste it on Google's page and press Register.\n2. Wait a few minutes. Google needs time to approve it.\n3. Open Play Store and sign in. If it still says the device isn't certified, stop Android and start it again.")
                            font.family: root.font; font.pixelSize: 13; lineHeight: 1.25
                            color: root.dim
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // ---- app stores
                SectionTitle { text: i18n.tr("App stores") }
                Repeater {
                    model: root.choices
                    delegate: Rectangle {
                        id: cc
                        required property var modelData
                        readonly property bool on: root.pick === modelData.id
                        readonly property bool inUse: root.current === modelData.id
                        Layout.fillWidth: true
                        radius: 18
                        color: ccm.containsMouse && !root.busy ? root.cardHi : root.card
                        border.color: on ? root.primary : root.alpha(root.outline, 0.7)
                        border.width: on ? 2 : 1
                        implicitHeight: ccl.implicitHeight + 28
                        Behavior on border.color { ColorAnimation { duration: 140 } }
                        MouseArea {
                            id: ccm
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { root.pick = cc.modelData.id; root.pickTouched = true }
                        }
                        ColumnLayout {
                            id: ccl
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14; leftMargin: 16 }
                            spacing: 8
                            RowLayout {
                                spacing: 10
                                Text {
                                    visible: root.hasIcons
                                    text: cc.on ? "radio_button_checked" : "radio_button_unchecked"
                                    font.family: root.icons; font.pixelSize: 22
                                    color: cc.on ? root.primary : root.dim
                                }
                                Text {
                                    text: cc.modelData.name
                                    font.family: root.font; font.pixelSize: 17; font.weight: Font.DemiBold
                                    color: root.ink
                                }
                                Pill { visible: cc.modelData.tag !== ""; text: cc.modelData.tag }
                                Pill { visible: cc.inUse; text: i18n.tr("In use"); strong: true }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: cc.modelData.text
                                font.family: root.font; font.pixelSize: 14
                                color: root.dim
                                wrapMode: Text.WordWrap
                            }
                            PrivacyNote { text: cc.modelData.privacy }
                            Text {
                                Layout.fillWidth: true
                                visible: cc.modelData.id !== "nogoogle"
                                text: i18n.tr("Google Play comes from Waydroid's servers. Google doesn't license it for PCs, so Oni Blue can't include it.")
                                font.family: root.font; font.pixelSize: 12
                                color: root.dim
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.pickChanges
                    spacing: 14
                    Btn {
                        kind: "primary"
                        icon: root.current === "" ? "download" : "swap_horiz"
                        text: root.current === "" ? i18n.tr("Set up %1").arg(root.choiceName(root.pick)) : i18n.tr("Switch to %1").arg(root.choiceName(root.pick))
                        enabled: !root.busy
                        onClicked: { root.pickTouched = false; root.run(["setup", root.pick]) }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: (root.pickDownloads ? i18n.tr("Downloads Android (about 1 GB, a few minutes).")
                                                  : i18n.tr("No download: only the app stores change."))
                              + (root.current === "both" && root.pick === "google" ? " " + i18n.tr("Aurora Store is removed. Apps you got from it stay.") : "")
                        font.family: root.font; font.pixelSize: 13
                        color: root.dim
                        wrapMode: Text.WordWrap
                    }
                }

                // ---- every step
                SectionTitle { text: i18n.tr("Checks"); visible: root.checks.length > 0 }
                Rectangle {
                    Layout.fillWidth: true
                    visible: root.checks.length > 0
                    radius: 18
                    color: root.card
                    implicitHeight: checkCol.implicitHeight + 12
                    ColumnLayout {
                        id: checkCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 6 }
                        spacing: 0
                        Repeater {
                            model: root.checks
                            delegate: Item {
                                id: row
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: rl.implicitHeight + 20
                                Rectangle {
                                    visible: row.index > 0
                                    anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 52 }
                                    height: 1
                                    color: root.alpha(root.outline, 0.5)
                                }
                                RowLayout {
                                    id: rl
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 12 }
                                    spacing: 14
                                    Item {
                                        Layout.preferredWidth: 24; Layout.preferredHeight: 24
                                        Spinner { anchors.centerIn: parent; visible: row.modelData.s === "wait" }
                                        Text {
                                            anchors.centerIn: parent
                                            visible: row.modelData.s !== "wait"
                                            text: root.hasIcons
                                                  ? ({ ok: "check_circle", bad: "error", off: "pause_circle", todo: "radio_button_unchecked" })[row.modelData.s] || "help"
                                                  : ({ ok: "✓", bad: "!", off: "–", todo: "○" })[row.modelData.s] || "?"
                                            font.family: root.hasIcons ? root.icons : root.font
                                            font.pixelSize: 22
                                            color: row.modelData.s === "ok" ? root.primary : row.modelData.s === "bad" ? root.err : root.dim
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            text: row.modelData.t
                                            font.family: root.font; font.pixelSize: 15; font.weight: Font.Medium
                                            color: root.ink
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: row.modelData.d
                                            font.family: root.font; font.pixelSize: 13
                                            color: row.modelData.s === "bad" ? root.err : root.dim
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                    Btn {
                                        visible: row.modelData.a !== ""
                                        enabled: !root.busy
                                        small: true
                                        text: ({ start: i18n.tr("Start"), stop: i18n.tr("Stop"), register: row.modelData.s === "ok" ? i18n.tr("Again") : i18n.tr("Register") })[row.modelData.a] || ""
                                        kind: row.modelData.a === "register" && row.modelData.s !== "ok" ? "primary" : "plain"
                                        onClicked: root.run([row.modelData.a])
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- fixes and tools
                Flow {
                    Layout.fillWidth: true
                    visible: root.loaded
                    spacing: 10
                    Btn {
                        visible: root.current !== ""
                        enabled: !root.busy
                        kind: root.needsFix || root.installerWaits ? "primary" : "plain"
                        icon: "build"
                        text: i18n.tr("Repair")
                        onClicked: root.run(["repair"])
                    }
                    Btn {
                        visible: root.wantsGoogle && root.imageOk
                        enabled: !root.busy
                        icon: "restart_alt"
                        text: i18n.tr("Reset Play Store")
                        onClicked: root.run(["reset-play"])
                    }
                    Btn {
                        id: reportBtn
                        property bool copied: false
                        icon: copied ? "check" : "description"
                        text: copied ? i18n.tr("Report copied") : i18n.tr("Copy report")
                        onClicked: if (!reportProc.running) reportProc.running = true
                        Timer { id: copiedOff; interval: 2500; onTriggered: reportBtn.copied = false }
                    }
                    Btn {
                        visible: (root.st.image || "none") !== "none" && !root.confirmRemove
                        enabled: !root.busy
                        kind: "danger"
                        icon: "delete"
                        text: i18n.tr("Remove Android")
                        onClicked: root.confirmRemove = true
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    visible: root.confirmRemove
                    radius: 18
                    color: root.alpha(root.err, 0.12)
                    border.color: root.alpha(root.err, 0.6)
                    implicitHeight: rmRow.implicitHeight + 28
                    RowLayout {
                        id: rmRow
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 12 }
                        spacing: 12
                        Text {
                            Layout.fillWidth: true
                            text: i18n.tr("Remove Android and all its apps and data? This can't be undone.")
                            font.family: root.font; font.pixelSize: 14
                            color: root.ink
                            wrapMode: Text.WordWrap
                        }
                        Btn { text: i18n.tr("Cancel"); onClicked: root.confirmRemove = false }
                        Btn { kind: "danger"; text: i18n.tr("Remove"); onClicked: root.run(["remove"]) }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    text: i18n.tr("To add an app from an .apk file, double-click it in Files. The same tools in a terminal: %1").arg("oni-android")
                    font.family: root.font; font.pixelSize: 12
                    color: root.dim
                    wrapMode: Text.WordWrap
                }
            }
          }
        }
    }

    Process {
        id: reportProc
        command: [root.helper, "report"]
        stdout: StdioCollector {
            onStreamFinished: {
                Quickshell.clipboardText = text
                reportBtn.copied = true
                copiedOff.restart()
            }
        }
    }

    // ---- testing: ONI_ANDROID_SHOT=/path.png saves a picture of the window, then quits
    Timer {
        running: (Quickshell.env("ONI_ANDROID_SHOT") || "") !== ""
        interval: 2500
        onTriggered: bg.grabToImage(r => { r.saveToFile(Quickshell.env("ONI_ANDROID_SHOT")); Qt.quit() })
    }

    // ---- parts ------------------------------------------------------------------------
    component SectionTitle: Text {
        Layout.topMargin: 6
        font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold; font.letterSpacing: 0.6
        color: root.dim
    }
    component Pill: Rectangle {
        id: pl
        property string text: ""
        property bool strong: false
        implicitWidth: plt.implicitWidth + 16; implicitHeight: 22; radius: 11
        color: strong ? root.primary : root.alpha(root.primary, 0.16)
        Text {
            id: plt
            anchors.centerIn: parent
            text: pl.text
            font.family: root.font; font.pixelSize: 11; font.weight: Font.DemiBold
            color: pl.strong ? root.inkOnPrimary : root.primary
        }
    }
    component Spinner: Text {
        text: root.hasIcons ? "progress_activity" : "…"
        font.family: root.hasIcons ? root.icons : root.font
        font.pixelSize: 22
        color: root.primary
        RotationAnimation on rotation { from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: root.hasIcons }
    }
    component Btn: Rectangle {
        id: b
        property string text: ""
        property string icon: ""
        property string kind: "plain"   // plain, primary or danger
        property bool small: false
        signal clicked()
        implicitHeight: small ? 34 : 42
        implicitWidth: bl.implicitWidth + (small ? 24 : 32)
        radius: implicitHeight / 2
        opacity: enabled ? 1 : 0.45
        color: {
            const base = kind === "primary" ? root.primary : kind === "danger" ? root.alpha(root.err, 0.18) : root.cardHi
            return bm.pressed ? Qt.darker(base, 1.15) : bm.containsMouse ? Qt.lighter(base, 1.08) : base
        }
        scale: bm.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Row {
            id: bl
            anchors.centerIn: parent
            spacing: 8
            Text {
                visible: root.hasIcons && b.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: b.icon
                font.family: root.icons; font.pixelSize: b.small ? 18 : 20
                color: lbl.color
            }
            Text {
                id: lbl
                anchors.verticalCenter: parent.verticalCenter
                text: b.text
                font.family: root.font; font.pixelSize: b.small ? 13 : 14; font.weight: Font.DemiBold
                color: b.kind === "primary" ? root.inkOnPrimary : b.kind === "danger" ? root.err : root.ink
            }
        }
        MouseArea {
            id: bm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: b.clicked()
        }
    }
    component IconBtn: Rectangle {
        id: ib
        property string icon: ""
        property color tint: root.ink
        signal clicked()
        implicitWidth: 34; implicitHeight: 34; radius: 17
        color: ibm.containsMouse ? root.alpha(tint, 0.12) : "transparent"
        Text {
            anchors.centerIn: parent
            text: root.hasIcons ? ib.icon : "×"
            font.family: root.hasIcons ? root.icons : root.font
            font.pixelSize: 20
            color: ib.tint
        }
        MouseArea { id: ibm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
    }
    // The installer's PRIVACY tag and note, the same look everywhere
    component PrivacyTag: Rectangle {
        implicitWidth: ptT.implicitWidth + 14; implicitHeight: 20; radius: 10
        color: root.blue
        Text { id: ptT; anchors.centerIn: parent; text: i18n.tr("PRIVACY"); color: root.night; font.family: root.font; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1 }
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
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: pn.text; color: root.ink; font.family: root.font; font.pixelSize: 12 }
        }
    }
}
