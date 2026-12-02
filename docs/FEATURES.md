# Oni Blue: pre-configured features

What ships ready on first boot. Drawn from the current Onitsoga Labs NixOS setup:
what worked, what was painful, and what Bluefin-DX + DMS already solve.

Legend: ✅ carry over · 🔧 carry over, but fixed · 🎁 already in Fedora / DMS · ❌ leave out

## Look and feel

| Feature | Plan | Notes |
|---|---|---|
| Oni Blue logo everywhere Fedora's was | 🔧 | About page, menus, boot splash and the app launcher at the left end of the DMS dock (the full mark as a white knockout, which DMS tints in your theme's main color; change the color or logo in DMS Settings → Dock). Rendered from `branding/logo` at build time, using the file `branding/BRAND.md` picks for each place |
| Bibata-Modern-Classic cursor, size 24 | ✅ | Set once, in every place that needs it (GTK's default `cursor-theme`, which DMS's "System Default" reads, Hyprland, XCursor) |
| Window glass (see-through windows, blur) | ✅ | DMS controls it: Settings → Hyprland → Window opacity (windows start see-through at 87%), and Theme → Surfaces → Background blur. The Window transparency button in the bar switches between solid and your opacity. The bar and DMS's panels are frosted glass. GTK 4 apps (GNOME apps, Celluloid, Bazaar, Files) get the blur too: the session keeps GTK from asking Hyprland for an empty blur area (`/etc/xdg/uwsm/env-hyprland`). Ghostty asks for blur itself (`background-blur = true`) |
| Smooth slide animations | ✅ | |
| Material You colors from wallpaper | 🎁 | DMS built-in |
| Fonts: Atkinson Hyperlegible, IBM Plex Sans Light | 🔧 | Atkinson Hyperlegible Next for text, Atkinson Hyperlegible Mono for code and the terminal, IBM Plex Sans Light for big display text (the clock). Picked for easy reading (owner, 2026-12-01). Set in DMS's own Font, Monospace and Display settings, and as the GTK and system default. Ghostty has the Nerd Font icons built in, so the prompt's icons stay. Letters these fonts lack (Cyrillic, Greek, Arabic, Hebrew, CJK, Vietnamese) come from Noto |
| Wallpaper picker and 15-min rotation | ✅ | Seven Oni Blue wallpapers, each in a light and a dark version (built by `branding/wallpapers/build_wallpapers.py`). `/usr/share/backgrounds/oni-blue/` has `dark/`, `light/` and `all/` (both modes). Every install gets them. The installer's Wallpapers screen offers 53 extras in seven styles (anime, cinematic, cosmic, painterly, photo, pixel Oni, pixel vivid). All start picked; leave out the dark or light ones, a style, single pictures, or all of them. Oni Blue's own and the kept extras go in your Pictures → Wallpapers (Dark and Light, by how bright they are, and Any for colorful ones that suit both, linked into Dark and Light). That folder is yours: delete or add pictures, and updates never add or bring back any. WebP works (qt6-qtimageformats). DMS uses a separate wallpaper per mode and rotates within that mode's folder every 15 minutes. Default: procession. GNOME, and accounts made later, use the same set from the system |
| Wallpapers app | ✅ | **Wallpapers** in the launcher: every wallpaper as a thumbnail, by mode (In dark mode, In light mode, Both modes, Paused) and by your own groups. Add pictures or a whole folder (button or drag from Files): they're copied, with a suggested look you can change, and duplicates and name clashes handled. Change a look in one click or with D, L, A, many at once. Make, rename, pause and remove groups; a picture can be in several (G shows a check per group). Use one now, or for the other mode; a Light picture while dark asks: switch to light mode and use it, or add it to dark mode too. The Dark mode and Light mode cards on top switch the desktop's mode (through DMS). Pause pictures or groups (kept, out of rotation; a picture you paused yourself stays paused when its group resumes). Remove goes to the Trash with Undo. Shows which one is on now in each mode, and warns when a mode has none |
| Title bars on windows (hyprbars) | ✅ | Auto per window, with Show/Hide per app (see below) |
| Lock screen | 🔧 | Use the DMS lock only; the old setup fought hyprlock vs DMS |
| Dark mode | 🎁 | |
| Brightness in quick settings | ✅ | A Brightness slider right after the volume slider (`Super+A`). Laptop screens use the backlight. Desktop monitors that speak DDC/CI change their own brightness: DMS talks to them over the graphics card's I2C bus, which Oni Blue opens to the person at the computer (`60-oni-blue-ddc.rules`, ddcutil's rule). Other screens and virtual machines get DMS's software dimming. With no screen it can reach, the slider shows greyed out |
| Night light (blue light filter) | ✅ | On for new accounts, with DMS's own settings (4500 K at night). When setup knows your place, it follows your sunset there; otherwise it runs from 6 p.m. to 6 a.m. See "Your settings are yours" |
| No "recent files" tracking | ✅ | Privacy default |
| Wi-Fi in the installer | ✅ | Optional Internet screen: shows a cable connection, lists Wi-Fi networks to join (or Skip). The installed system keeps the network you joined, so your browser and apps download at first boot. Hidden and work (802.1X) networks: set them up after installing |
| Pick your browser in the installer | ✅ | Only when the installer is online: Helium, Firefox, Chrome, Brave, Zen, LibreWolf, Vivaldi, Edge (Intel and AMD only), Thorium, Tor Browser, or "I'll install my own later". Each Flathub card shows how Bazaar rates it (Safe to High Risk, verified or not, and why). Chrome, Edge and Vivaldi come from their makers: their cards say so, name the server they contact, and link the maker's terms. See Browsers below |
| Android apps in the installer | ✅ | Only when the installer is online, after the browsers: Not now (starts picked), Android without Google (Aurora Store and F-Droid), or Google Play. First boot downloads it. See Android apps below |
| Your style in the installer | ✅ | Right after the account: light or dark (Dark starts picked, each shown as a tiny desktop), and where you're coming from: Windows, Mac, GNOME or Something else. Keys, touchpad gestures and scrolling then work like that system from the first login (the Presets app's styles); natural scrolling follows the pick and can be flipped, and Mac adds "Use ⌘ in apps, like a Mac" (off to start with). "Buttons on the left" puts the title bars' close and maximize on the left, as on a Mac (on when you pick Mac, off otherwise; flip it either way). "My screen has a notch" (off to start with) keeps the middle of the top bar free for a camera notch. Something else keeps Oni Blue's defaults. Change any of it later in the Presets app (buttons: DMS → Title bars; the bar: DMS → Bar → Widgets). The installer itself always leaves room at the top for a notch |
| Privacy always marked in setup | ✅ | Every setup choice that touches privacy (computer name, browsers, Android, weather, sharing) carries a blue PRIVACY note saying who gets what, and the Privacy screen lists them all with a Change button |
| Nothing shared unless you say so | ✅ | Privacy default. The installer has a Privacy screen: the weather (your location, which starts picked; a city; or none) and three switches, all off: Fedora's weekly install count (countme), Homebrew's analytics, and NetworkManager's Wi-Fi sign-in check (asks fedoraproject.org every 5 minutes). `ujust privacy` shows what's on and how to change it |

### Title bars: Auto, Show or Hide

- **Auto (the default for every app):** our hyprbars build checks how each window asks
  to be decorated. A window that asks the desktop for a title bar gets one. One that draws
  its own, or never asks (GTK, libadwaita, Chromium, Electron), gets none, so there's
  never a double bar. It decides per window, not per app: Helium's main window draws its
  own bar, but its profile picker doesn't, so the picker gets ours. X11 apps keep a bar.
- **Oni Blue's own Auto picks** for a few apps (`/usr/share/oni-blue/hypr/hyprbars-defaults.txt`,
  updates with the OS): a bar for Ghostty and our Android apps and Wallpapers windows
  (they draw none) and for each Android app, none for DMS's own windows (they draw their own header).
- **The Title bars tab** (search "Title bars" in the launcher, or the clock's dash) starts
  with **This window**, the one you used last, by its app name and icon. Pick **Auto**,
  **Show** or **Hide**; it works at once on open windows and after a restart, and an
  **Undo** bar takes it back. **Click a window** picks any other window on screen (Esc
  cancels). Every other open window is listed below it, a **Changed** tag marks the ones
  you set, and **Not open now** keeps choices for apps that are closed or gone, each with
  Reset. Your choice always wins over Auto. Apps that share one name (our Quickshell
  windows) are set per window title.
- **All windows:** Auto (recommended), **On for all** (a bar on every window; apps you set
  to Hide keep none), or **Off** (no bars anywhere; your app choices come back when you
  turn them on). **Reset all to Auto** clears your app choices, with Undo.
- **Buttons:** close, maximize and float (float or tile again; a window that floats is
  centered). A live preview of the bar, buttons on the right (like Windows) or the left,
  move them, remove them, or add Full screen. Close stays in the corner on either side.
- **Style:** 30 px bar, Inter 14, title on the left, opaque (no blur seam flicker). The
  bar, its title and the buttons all take DMS's theme colors, the way GTK apps' own
  header bars do, so they follow the wallpaper and dark or light mode. The bar is DMS's
  surface color and the title its text color. Buttons are bare thin Phosphor glyphs
  (x, square, two windows, corners-out), with nothing drawn behind them, in the title's
  color. Under the cursor each takes its theme color: close the error color, maximize
  primary, float tertiary, full screen secondary. On windows you're not using they dim. Text and glyphs always contrast with what's
  behind them (4.5:1, buttons 3:1 against the bar); if a theme pair ever falls short,
  night or cream is used instead. Until DMS has made its colors (a new account's first
  seconds), coral and Onibi blue on dark gray.
- **DMS's own windows** (Settings and the like) draw their own header, so they get no
  bar. Turn off DMS Settings → Theme → Title bars and they get ours instead.
- **Buttons feel like buttons:** a glyph takes its color under the cursor, a darker
  shade while you hold it, and acts when you let go, but only if you're still on
  it, so you can drag off to cancel. Touch acts at once.
- **Source:** built from `hyprland-plugins` for the exact Hyprland in the image, with four
  small Oni Blue patches (`build_files/build-hyprbars.sh`): Auto bars, act on release,
  big centered thin glyphs, and bare glyphs that change color. Glyphs and which theme color each button takes are in
  `/usr/share/oni-blue/hypr/general.lua`; it only reads DMS's colors.
  No `hyprpm` builds on the user's machine.

## Keybindings

**Goal: a Windows user sits down and the keys just work.** `Super` is the Windows key.
Where Windows has a standard shortcut, we use it. Where Windows has none, we use the
Onitsoga Labs defaults. A cheatsheet is one key away (`Super+/`, DMS built-in). It reads the
live config, so it shows the shipped shortcuts and any you changed. The launcher's
**Help** opens it.

**Editable in DMS Settings → Keybinds.** The defaults below ship as DMS's own binds file,
so the built-in keybind editor owns them and users can change any of them without
touching config files. This requires Hyprland's Lua config (the editor is read-only
with the old `.conf` format), so Oni Blue ships a Lua config.

**Same as Windows**

| Keys | Action |
|---|---|
| `Super` (tap) | Launcher (like the Start menu): apps, files, settings, a calculator |
| `Super+E` | Files |
| `Super+L` | Lock |
| `Super+D` / `Super+M` | Show desktop; press again to go back (accounts made from 2026-11-30) |
| `Super+V` | Clipboard history |
| `Super+.` | Emoji: search by name or everyday word ("lol", "+1", "jp"), recent and most-used first, your skin tone. Enter types it and copies it (like Windows `Win+.`) |
| `Super+I` | Settings |
| `Super+A` | Quick settings (DMS control center) |
| `Super+N` | Notifications |
| `Super+R` | Run a command (the launcher's Run, `>`; `Ctrl+Enter` runs it in a terminal) |
| `Super+X` | Power menu |
| `Super+P` | Display mode (next DMS display profile) |
| `Super+Tab` | Overview of all windows and desktops |
| `Alt+Tab` | Switch windows |
| `Alt+F4` | Close window (with quit protection, like `Super+Q`) |
| `Super+Left/Right` | Snap window left/right |
| `Super+Up` / `Super+Down` | Maximize / restore |
| `Super+Shift+Left/Right` | Move window to other monitor |
| `Super+Ctrl+Left/Right` | Switch desktop (workspace) |
| `Super+Ctrl+D` | New desktop |
| `Super+Shift+S`, `Print` | Screenshot (area) to file and clipboard |
| `Super+Shift+C` | Color picker (like PowerToys) |
| `Ctrl+Shift+Esc` | Task manager (DMS system monitor) |
| `Ctrl+Alt+Del` | Lock / log out / power menu |

**Onitsoga Labs extras** (no Windows equivalent)

| Keys | Action |
|---|---|
| `Super+Space` | Launcher |
| `Super+T`, `Ctrl+Alt+T` | Terminal (Ghostty) |
| `Super+B` | Browser profile picker |
| `Super+Q` | Close window. Terminals ask "Quit?" first; press `Super+Q` again to confirm |
| `Super+F` / `Super+Shift+F` | Fullscreen / float |
| `Super+J` | Toggle split direction |
| `Super+1–0` / `Super+Shift+1–0` | Go to / move window to desktop 1–10 |
| `Super+W` (or `Super+Y`) | Wallpaper picker |
| `Super+Shift+W` | Next wallpaper, picked at random from this mode's folder (accounts made from 2026-11-29; older ones can add it in DMS Settings → Keybinds: `dms ipc call wallpaper next`) |
| `Super+Shift+T` | Title bars: Auto, Show or Hide for each open app (accounts made from 2026-11-30; older ones open **Title bars** from the launcher, or add the key in DMS Settings → Keybinds: `dms ipc call dash toggle plugin_titleBars`) |
| `Super+,` | Settings (same as `Super+I`) |
| Special keys | Copilot key: launcher. Search, Calculator (the launcher's calculator), My Computer, Display, Tools (Settings), Launch A (overview) and B (launcher), Stop, keyboard light up and down (accounts made from 2026-11-30) |
| 3-finger swipe sideways | Next or previous desktop (as Spaces on a Mac) |
| 3-finger swipe up / down | Open / close the overview of desktops and windows (as Mission Control, or `Super+Tab`) |
| Pinch in with thumb and 3 fingers | All apps (as Launchpad) |
| Spread thumb and 3 fingers | Show the desktop (as `Super+D`) |
| Touchpad | Two fingers scroll the usual way (move down, the page goes down), and a two-finger click is a right-click (as on a Mac). DMS Settings → Mouse & touchpad changes both |
| Change the gestures | DMS Settings → Plugins → **Gestures**: what each swipe and pinch does, four-finger swipes, Mac-style three-finger drag, swipe distance |
| Like Windows, a Mac or GNOME | The **Presets** app (in the launcher) sets shortcuts, gestures and scrolling to one of these styles: pick, then Save. See Oni Blue tools |

**Changes from the NixOS setup, to match Windows:** clipboard moves to `Super+V`
(split toggle moves to `Super+J`), lock moves to `Super+L`, `Super+arrows` now snap
windows (desktops move to `Super+Ctrl+arrows`), and `Super+M` shows the desktop
(processes stay on `Ctrl+Shift+Esc`). All of it can be changed back in DMS Settings.

**Quit protection** (carried over from NixOS): a frosted-glass "Quit?" dialog in your
wallpaper colors guards the apps in `/etc/oni-blue/quit-protect.list` (Ghostty).
Everything else closes at once. The window is picked when you press the key,
so changing focus never closes the wrong one. To protect other apps, copy the list to
`~/.config/oni-blue/quit-protect.list` and add their window class.

## Apps

| Area | Ships with | Source |
|---|---|---|
| AI | None preinstalled. `brew install` or Bazaar today, `ujust install-claude-desktop` for Claude Desktop. An AI tools menu is planned (see below) | Homebrew / Flathub |
| Editors | Text Editor. VS Code, Zed and others are in Bazaar. VS Code built in: planned | Flathub |
| Terminals | **Ghostty (default)** with fish, colors from DMS (follow the wallpaper), a solid background (see-through and frosted when DMS's Window opacity is under 100%), JetBrainsMono Nerd Font 13, a comet cursor trail, and the starship prompt from the NixOS setup (time, folder and git pills with icons; old prompts shrink to the arrow). The only terminal: kitty was dropped, nothing needed it | Default config in `system_files/etc/skel/.config/ghostty/config` |
| Shell | **fish** inside the terminal (Ghostty); bash stays the login shell so AI tools and scripts keep working. Starship prompt, zoxide (`cd`), fzf, eza (`ls`, `ll`, `lt`), bat (`cat`), micro as the editor. `grep` and `find` stay the real ones so copied commands work | `/usr/share/fish/vendor_conf.d/oni-blue.fish` (updates with the OS); your own in `~/.config/fish/config.fish` |
| Browsers | **You pick in the installer** (its Browser screen, shown when it's online): Helium (Oni Blue's pick, starts picked: privacy-first Chromium, built-in ad blocker, near-daily releases, Chrome Web Store extensions), Firefox, Google Chrome, Brave, Zen, LibreWolf, Vivaldi, Microsoft Edge (Intel and AMD only), Thorium or Tor Browser, any number, or none. Each card says who makes it, who packages it and what it sends home; Thorium's warns that its security fixes come late. Installed without internet: Helium. They download at first boot (no internet then: they wait for it, with a notice) | None is baked into the image, so all update live with no computer restart. Helium: Homebrew (`helium-browser`), "Reopen to finish" notification after an update. Flathub ones: system-wide, updated daily by `oni-flatpak-update.timer`. Chrome, Edge and Vivaldi: from their makers' own signed RPMs (never Flathub's community copies), for the whole computer in `/opt`, each download checked against the maker's key that ships with Oni Blue; updated daily by `oni-vendor-browsers.timer` (a check, nothing stays running), never to an older version; `ujust install-chrome` / `remove-chrome` (and `-edge`, `-vivaldi`), `ujust browsers` shows versions and the last check. Thorium: an AppImage from its GitHub releases (checked against GitHub's checksum), updated daily by `oni-thorium-update.timer`; `ujust install-thorium`. Bazaar adds and removes the Flathub ones; Helium, Thorium, Chrome, Edge and Vivaldi aren't in Bazaar, so their installer cards show `ujust remove-helium`, `ujust remove-thorium`, `ujust remove-chrome` and so on in a highlighted box. Removing keeps your profiles |
| Dev | Podman, toolbox, QEMU/KVM with virt-manager (VMs through libvirt, with a NAT network and a TPM for Windows 11) and virt-viewer (the SPICE window), Homebrew. Docker, devcontainers, gh, lazygit and direnv: planned (today: `brew install gh lazygit direnv`) | RPM / Homebrew |
| Task manager | DMS process list | Built into DMS |
| Disk usage | Disk Usage Analyzer, **QDirStat** | Flathub / RPM |
| Gaming | **Steam**, one click in Bazaar (not preinstalled) | Flathub |
| Disks | GNOME Disks | RPM |
| Files | **Dux Files** (DMS's file manager: tabs, split panes, opens zip/7z/rar itself). No Dolphin | RPM from the Dux COPR |
| Video | **Celluloid** (default player) | Flathub |
| Images, text, calculator | Image Viewer (Loupe), Text Editor, Calculator | Flathub |
| Camera | **Camera** (GNOME Snapshot): photos and videos from the webcam | Flathub |
| PDFs | **PDF Viewer**, Oni Blue's own (pages, search, zoom, print, filled-in forms): WebKitGTK with the PDF.js reader Firefox uses | Image |
| Office, photo, video, design, 3D | Optional: the **ArtCraft launcher**, from the installer's Apps screen or `ujust artcraft on`. Pick apps in it: WordCraft, GridCraft, DeckCraft, PdfCraft, PhotoCraft, FilmCraft, VectorCraft, CADCraft and more | Downloads from ArtCraft (getartcraft.com) |
| Archives | File Roller, and **Akizip** (a modern 7-Zip front end: makes 7z, zip and tar; opens rar, gz, bz2 and xz too). In the terminal: `7z` (7-Zip), `zip`, `unzip`, `unar` (opens RAR), `xz`, `zstd` | Flathub / RPM |
| Passwords | **KeePassXC**. Helium is already linked for the KeePassXC-Browser extension: add the extension, then turn on Browser Integration in KeePassXC | RPM (a Flatpak can't talk to the browser extension) |
| USB writer | Impression (Linux ISOs). Ventoy for Windows ISOs: planned | Flathub |
| Stores | Bazaar, Gear Lever, Flatseal, Warehouse | Flathub |
| Display settings | DMS built in (monitor layout, scaling, profiles) | No separate app |
| Network | Tailscale is an add-on, not in the image (below) | `ujust` |

**Flathub** apps are listed in `system_files/usr/share/oni-blue/flatpaks.list`. They come with the
installer and are copied while you type your account, so they're there at first start,
even offline; they update by themselves once online. Anything still missing (an app an OS update
added, a Flathub browser picked in the installer) downloads at first boot, and a notice says when it
waits, downloads and is ready (`oni-apps-status`). A removed one stays removed. **RPM** ones are in the image. The welcome guide (Apps
chapter) and `docs/GUIDE.md` explain each one: keep them in step with these lists.

### Optional apps

Steam, the creative suite, Obsidian and VM tools are one click away in **Bazaar** (the
app store). No app picker pops up at first login; only the welcome guide opens, once.

### One-command extras (`ujust`)

| Command | Installs |
|---|---|
| `ujust install-ai-tools` | **Planned.** AI tools menu (below) |
| `ujust install-creative` | **Planned.** Creative suite: GIMP, Krita, Inkscape, Blender, Darktable, Kdenlive, Audacity, OBS |
| `ujust install-ventoy` | **Planned.** Ventoy, the most reliable way to make Windows install USBs |
| `ujust install-mx-tools` | **Planned.** Choose OpenLogi or Solaar for Logitech MX devices |
| `ujust setup-android` | Android apps menu (below) |
| `ujust install-claude-desktop` | Claude Desktop (Chat, Cowork, Claude Code) from Anthropic's signed repository, x86 and ARM. Checks Anthropic's signature and hashes like apt does, installs into your home folder and updates daily with no restart. Anthropic officially supports Debian and Ubuntu; on Oni Blue it's community-supported. `--remove` undoes it |
| `ujust install-tailscale` | Tailscale plus Trayscale (the Tailscale app, from Flathub, also in Bazaar). Tailscale runs from Tailscale's own official image and updates daily on its own, never with the OS and never needing a restart. Nothing is layered onto the system. `--remove` undoes it. (DMS Tailscale widget: planned) |

Everything else (Obsidian, Signal...) is one click away in Bazaar instead of baked in.
Keeps the image lean.

### Android apps

Android apps run in **Waydroid**: a real Android in a sealed-off container, with each
app in its own window next to your Linux apps. Waydroid is in the image but off; it only
uses resources while an Android app is open. The installer asks on its
Android screen (only with internet; "Not now" starts picked), and first boot downloads
it once. Later, the **Android apps** app (in the launcher, or `ujust setup-android`)
shows what's set up and fixes what isn't. It shows each part (Android downloaded, its
service, Android running, each app store, Google registration) with a fix for anything
missing. It can switch between Aurora Store, Google Play or both, Repair, Reset the Play
Store, Remove Android, and Copy report for a bug report. Its changes keep running if you
close the window. From a terminal: `ujust setup-android nogoogle|google|both|repair|remove`
or `oni-android setup nogoogle|google|both`:

| Choice | What you get |
|---|---|
| **None** (default) | Nothing installed |
| **No Google** (recommended) | **Aurora Store** (Play Store apps, no Google account needed), F-Droid, and double-click any `.apk` to install it |
| **Both** | Google Play and Aurora Store, plus F-Droid. Only from the Android apps app or a terminal |
| **Google Play** | The real Play Store. The menu downloads it from Waydroid's own servers, then opens Google's official device-registration page with your device ID already copied |

If Android's screen keeps crashing on a graphics chip it can't draw with (a virtual
machine without 3D, for example), Android switches to software drawing by itself, once,
after asking for your password. It works on any computer, a bit slower.
`oni-android graphics gpu` switches back.

ARM translation (for ARM-only apps on Intel/AMD PCs) is planned. Its usual parts have
license problems, so it needs research first.

**Why Google Play isn't built in:** Google's apps are closed source and need a license
from Google to be redistributed. So Oni Blue never ships or hosts them. The menu only
fetches Waydroid's image on your own computer, at your request, the same way Waydroid's
own docs and Bazzite do it.

**Good to know:** apps with strict integrity checks (many banking apps, Netflix in HD,
some games) refuse to run in Waydroid. Waydroid doesn't work on Apple Silicon Macs
(see the README's Mac note).

### AI tools menu

**Planned, not built yet.** A checklist: pick any number, or none, anytime with
`ujust install-ai-tools`. Everything installs per user and **stays on the latest version
automatically** (Homebrew's daily upgrade and our daily Flatpak update).

| Tool | Kind | Source |
|---|---|---|
| Claude Code | CLI | Homebrew |
| OpenAI Codex | CLI | Homebrew |
| Gemini CLI | CLI | Homebrew |
| GitHub Copilot CLI | CLI | Homebrew |
| OpenCode | CLI | Homebrew |
| Aider | CLI | Homebrew |
| Cursor | Editor | Homebrew |
| Google Antigravity | Editor | Homebrew |
| Kiro (AWS) | Editor | Homebrew |
| Zed | Editor | Flathub |
| Claude Desktop | App | Official Linux build (beta), packaged by Anthropic **only for Debian/Ubuntu**. Proposed: the menu downloads Anthropic's signed package straight from Anthropic, checks the signature, and installs the app natively (no container). A daily check pulls new versions automatically. Labeled "not officially supported on Fedora" |
| Claude (web app) | App | claude.ai as a Helium web app: always current, works everywhere, no desktop-only features |

All from official sources, verified on 2026-11-27. Claude Desktop on Linux is beta: no
Computer Use or dictation yet, and it needs an unlocked keyring to stay signed in.

## Oni Blue tools

| Tool | Form | Notes |
|---|---|---|
| Window transparency toggle | DMS plugin | Solid, or see-through at DMS's Window opacity. It only changes that DMS setting |
| Light or dark button | DMS plugin (`oniLightDark`) | In the bar next to the weather: one click switches DMS between light and dark mode (DMS has a tile for it, but no bar button) |
| Window title bars | DMS plugin, dash tab and launcher entry | Auto by default (see Title bars above), Show/Hide per app, Undo |
| Presets: Windows, Mac or GNOME | DMS plugin (system, `oniPresets`), dash tab and launcher entry | **Presets** in the launcher. Three parts, each with Windows, Mac, GNOME or Oni Blue's defaults: **keys** (Mac: `Super+Tab` switches apps, `Ctrl+Up` shows every window, `Super+Shift+3/4/5` take screenshots, `Super+Ctrl+Q` locks; GNOME: tap `Super` for the overview, `Super+A` apps, `Super+V` notifications, `Super+Page Up/Down` desktops; Windows: Oni Blue's keys, which already follow Windows), **gestures** (Windows: three fingers sideways switch apps, four fingers switch desktops) and **scrolling** (natural or traditional, for the touchpad and the mouse). Each style adds what its people reach for first. Windows: `Win+S` search, `Win+;` emoji, `Win+Print`, `Win+Space` next keyboard layout, the magnifier (`Win+=`, `Win+-`, `Win+Esc`). Mac: also `⌥⌘Space` Files, `⌘⇧/` shortcuts, `⌘H` show desktop, `⌃⌥←/→` snap (as Rectangle), `⌃⌥⌘←/→` other monitor, `⌥⌘8` zoom. GNOME: also `Super+Space` layout, `Super+Alt+←/→` desktops, `Super+Shift+Page Up/Down` move the window, `Super+Alt+8` zoom. Mac keys add two switches, off unless you pick them. **Use ⌘ in apps, like a Mac**: `⌘` with a letter, number or sign reaches the app as `Ctrl` (`Ctrl+Shift` in a terminal, so `⌘C` copies there too), `⌘⇧` as `Ctrl+Shift`, the Mac text keys work (`⌘←`, `⌥←`, `⌥⌫`…), browsers get `⌘[` `⌘]` and `⌘Y`, and Oni Blue's own keys move to `⌃⌘` (`⌃⌘V` clipboard) with desktops on `⌃←/→` and `⌃1–9`. **Put ⌘ next to the space bar** swaps the Windows-logo key and Alt on a PC keyboard (DMS's XKB options). These are ordinary keys in DMS Settings → Keybinds, so you can change or remove each one there. Picking only previews: nothing changes until you press **Save** (Cancel, or leaving the tab, drops it). A shortcut you set yourself is never changed: the app leaves it alone and says so. **Back to Oni Blue's defaults** undoes only what the app set. **Check for newer presets** downloads the newest list from GitHub, only when you press it. Keys go through DMS's own keybind tool, so DMS Settings → Keybinds shows them. Every style is a starting point: **Open Keybinds** opens that page to change any shortcut or add your own. The installer can ask for a style; it is applied once at the first login. Command line: `/usr/libexec/oni-blue/presets status`, `apply`, `reset` |
| Wisp: shortcut feedback | DMS plugin (system, in `/etc/xdg/quickshell/dms-plugins/wisp`) | Press a shortcut that opens an app (`Super+B`, `Super+T`, `Super+E`) and a small glowing pill shows "Opening …" with the keys you pressed, above every window. Its words never change while it's on screen: it fades away when the window appears, and never takes clicks or keys. The name: *onibi* is the Japanese will-o'-the-wisp. **Settings** (DMS Settings → Plugins → Wisp): apps only or every shortcut, top / center / bottom, size, show keys, and how long to wait. How it works: `/usr/share/oni-blue/hypr/general.lua` has each exec shortcut write one line to `$XDG_RUNTIME_DIR/oni-wisp` before it runs; DMS itself is not changed. On for new accounts; on an older account, switch it on in the plugin list |
| Browser profile picker (`Super+B`, and every link you click) | **Standalone Quickshell app**, separate from DMS | **Works with any browser.** Finds every installed browser (native or Flatpak) and its profiles: Chromium family (Helium, Thorium, Chrome, Brave, Chromium, Edge, Vivaldi) and Firefox family (Firefox, LibreWolf, Zen). A card per profile with its own name, color and photo, New window or Open link, Private (the incognito hat and glasses; Phosphor duotone icons on these buttons), and that profile's web apps with their real icons. A link shows its site's icon, and **Copy** (or `C`) puts the link on the clipboard instead of opening it. Site icons come only from what your browsers already saved on this computer, never the internet. Each browser shows in its brand color. Asks only when there's a choice; `R` remembers a site's profile. Stays the default browser: a browser that makes itself the default goes first in the picker instead. Colors follow DMS. **Settings** (the gear, or `S`): when links ask, a default profile, hide or reorder browsers and profiles, show or hide web apps, the private button, hints and the link's source, roomy or compact cards, and remembered sites you can forget. Its glass follows DMS (popup transparency and Background blur). Arrow keys move between profiles, their buttons and web apps; Enter opens. Saved in `~/.config/oni-blue/browser-picker.json`. `ujust browser-picker off` makes links open straight in Helium. Still to come: making web apps from the picker |
| DMS settings | Shipped defaults | Copied from the NixOS setup: wallpaper-based colors, animation speed, dock. The dock has a 2 px border in the theme's primary color and no magnification (DMS Settings → Dock changes both). `Super`, `Super+Space` and the launcher button at the left end of the dock open Oni Blue's launcher (see Oni Blue tools; `ujust launcher dms` brings DMS's own back). The owner's look (2026-11-30): the connected screen frame is on (bar 40 px, frosted, primary-container color, slightly bigger icons), windows are see-through at 87% with proportional blur, a 1 px border, no forced split, windows aren't centered when dragged, and a middle click on a dock icon closes the app. DMS's background blur is on (frosted bar and panels) |
| Oni Color Picker (`Super+Shift+C`) | DMS plugin (system) | Pick any color on screen. A card shows it with its nearest name and copies it (HEX by default; RGB, HSL, OKLCH, HSV, CMYK and Hyprland's own format too). Recent colors, shades, readability on white and black, and a typed-in color box in the bar popout. Settings: DMS → Plugins → Oni Color Picker. Inspired by bernardopg's Color Picker |
| Oni Emoji (`Super+.`) | DMS plugin (system, launcher) | Search by name or everyday word, recent and most-used first, your skin tone, categories. Enter types it and copies it, or copy only |
| Launcher (`Super`, `Super+Space`, the dock button) | DMS plugin (system, `oniLauncher`) | Oni Blue's own launcher. One search for apps, files, folders, clipboard, settings, emoji and DMS plugins, with a details pane and every action on the keyboard. Adds an offline calculator and unit conversion (`=`, or just type `12*4` or `5 km in mi`), Run (`>`), Web apps grouped by browser and profile, Android apps (a chip and section when you have some: the Android apps app, Android's Settings, Waydroid and the app stores on top, then your Android apps A–Z; an Android badge tells them apart everywhere), and web search (`!`, off until you turn it on; you pick DuckDuckGo, Startpage, Brave Search, Google or your own address). Category chips with duotone icons: the ones that fit, then **More ▾** with the rest; the mouse wheel, `Ctrl+Tab` and `Ctrl+1–9` step through them; pick which chips show and their order in its settings. The gear at the end of the search box (or typing "launcher settings") opens its settings. As see-through as your windows (DMS's Window opacity), with DMS's blur. In every language DMS offers. Log out, restart and shut down ask once. `ujust launcher dms` goes back to DMS's launcher |
| Web apps | DMS plugin (system, background) | Tells web apps apart in the launcher. Each one says which browser and profile it opens: "Helium · Work" on the second line, and "Gmail · Work" in the name when the same app is in more than one profile. Or hide them and open them from the browser picker. Settings: the mode, when the profile goes in the name, what the second line says, and which profiles show. "Put everything back" undoes it all |
| Oni UPS | DMS plugin (system, bar widget) | Battery-backup status, hidden until a UPS answers. Calm notes when power goes out and comes back, a popout with charge, time left, load and a 24-hour graph. Grew from acmagn's DMS UPS Monitor |
| Welcome guide | Its own window (`/usr/libexec/oni-blue/welcome`, WebKitGTK) | **Welcome to Oni Blue** in the launcher: what Hyprland and DMS are, what works differently, the launcher, Presets, title bars, shortcuts, apps and what opens your files. Speaks the desktop's language (DMS's language setting, then the system's; a language button on the first slide switches it, and its list opens by itself the first time; right to left for Arabic, Persian and Hebrew). Opens by itself once, at a new account's first desktop login (after the installer, or for an account added later), when the bar is up. Never again after that, and never for accounts that existed before an update |
| App download notice | Notification (`oni-apps-status`) | The included apps come with the installer. Apps that still need a download (Flathub browsers, apps an update adds) get a notice: waiting for the internet, downloading, ready, or tried again in 5 minutes. The welcome guide shows the same line |
| Plugins from the DMS plugin browser | Off at first | Only Oni Blue's own plugins load, from `/etc/xdg/quickshell/dms-plugins`, and they update with the system. `ujust dms-plugins on` lets you add any plugin |

### Browser web apps show up as real apps

When you "Install as app" in a Chromium-family browser (Helium, Chrome, Brave, Edge,
Chromium), the web app appears in the launcher, the dock and the app list right away,
with its own icon and window. The browser writes a standard app shortcut to
`~/.local/share/applications`, and DMS picks it up live.

What makes it reliable:
- **Fixed browser paths.** A web-app shortcut remembers how to start its browser. On
  NixOS that path changed with every update, which broke web apps and needed a fix-up
  service. On Oni Blue, system and Flatpak browsers never move, so web apps keep working.
- **Helium's updater follows the same rule.** It installs to one fixed folder and sets
  `CHROME_WRAPPER` to a stable launcher, so Helium web apps survive its updates.
- **Web apps tile like normal windows** and get no extra title bar.
- **You can tell profiles apart.** Install Gmail in your Work and your Personal profile and
  the browser makes two "Gmail" entries with the same icon. Our Web apps plugin labels
  them in the launcher: "Gmail · Work" and "Gmail · Personal", with "Helium · Work" on the
  second line. It works in list view, grid view and search. New web apps are labeled
  within seconds, and removed ones go away by themselves. It uses DMS's own rename and
  hide, so nothing about DMS changes.
- **Your changes win.** Rename a web app yourself (right-click → Edit) or show one it hid
  (DMS Settings → Launcher → Hidden apps), and the plugin leaves that app alone from then on.
- **Choose how they look** in DMS Settings → Plugins → Web apps: labeled by profile, as the
  browser made them, or hidden (then they're under each profile in the browser picker,
  `Super+B`). You also choose when the profile goes in the name, what the second line
  says, and which profiles show at all. "Put everything back" removes every change the
  plugin made.

Firefox-family browsers can't make installable web apps on Linux. The browser picker
can make one for any site using an installed Chromium-family browser.

## System

| Feature | Plan | Notes |
|---|---|---|
| Shell tools: starship, zoxide, fzf, eza, bat, ripgrep, fd | 🔧 | Same tools and aliases (`ls`→eza, `cat`→bat...), now in fish. fish has autosuggestions and highlighting built in, so no zsh plugins |
| Terminal logo (fastfetch) | ✅ | Ghostty shows the Oni Blue logo and system info (OS, Hyprland, DMS, hardware) when a window opens. Other terminals and the console get a text-art logo when you type `fastfetch`. `ujust fastfetch off` or the installer turns the greeting off. See "Your settings are yours" |
| Firewall | ✅ | Oni Blue's own rules, no program running: the same protection as Fedora Workstation's firewall, but port 22 (ssh) is closed. `ujust firewall` shows it, opens or closes a port, or goes back to firewalld. See "Your settings are yours" |
| "Allow on my LAN only" dev-ports tool | 🔧 | A window for `ujust firewall open`/`close` |
| Login screen | 🔧 | DMS's own greeter on greetd (GDM and the GNOME desktop are gone), in Oni Blue's wallpaper and colors, with the keyboard layout from the installer. Sessions: **Oni Blue** and **Oni Blue (safe mode)** (a clean desktop with Oni Blue's settings, yours untouched; `ujust reset-desktop` starts over). No screen reader there yet. To switch user, log out |
| Disk encryption, picked in the installer | ✅ | The Disk screen asks how the disk unlocks: Don't encrypt, Password at start-up (picked to start with), Password at start-up, then a PIN, or PIN at start-up (the computer's TPM 2.0 chip plus a PIN; only shown when there is one). The password always works too: a wrong PIN at start-up asks for it. `ujust tpm status\|on\|off` changes the TPM unlock later |
| PIN login, like a phone | ✅ | On an encrypted disk: after your password (at start-up, a login or an unlock), a short PIN logs you in and unlocks the screen for 72 hours (or 8 h, 24 h, a week). A restart or 5 wrong PINs ask for the password again. Opens the keyring too. DMS Settings → Plugins → Login and PIN, or `ujust pin`. An administrator can turn off another account's PIN |
| `ujust timezone`, `locale`, `firmware` | ✅ | The time zone, the system language and firmware updates from a terminal (they were in GNOME Settings) |
| Disk health alerts (SMART) | ✅ | Generic, not tied to one drive |
| UPS (battery backup) support | ✅ | NUT installed by default. Plug in a USB UPS and a notice asks once: "Set up" finds it, turns on safe shutdown at low battery, and shows it in the bar. Run `oni-setup-ups` any time (`--off` to undo). The plugin starts off: no UPS means no widget, no error and no checking |
| "Something is crashing" watcher | ✅ | Failed units, restart storms, coredumps, as a desktop notification |
| RAM saver | ✅ | Turns off blur, see-through windows and the screen frame to use less memory. The installer asks (on the Your style screen), already picked on computers under 5.5 GB or without GPU drawing. `ujust ram-saver on`, `off` or `status` later; `off` keeps any change you made in DMS Settings meanwhile |
| Coredump size limits | ✅ | Stops a crashing app from thrashing the disk |
| zram, fstrim, journal size cap | 🎁 | Fedora / Bluefin defaults |
| Samba, network discovery (Avahi) | 🎁 | |
| Keyring that just works for browsers | 🔧 | Was a recurring pain; test on day one |
| Weekly antivirus scan (ClamAV) | ✅ | Daily signature updates, weekly low-priority scan of `/home`, desktop alert on a find |
| Logitech MX mouse/keyboard | ➕ | Optional extra: the user chooses OpenLogi or Solaar from a `ujust` menu. The command makes sure only one runs, since they conflict |

## Your settings are yours

Oni Blue sets things up nicely once, then never takes them back. Updates change the
system, not your choices.

| What | First setup | After that |
|---|---|---|
| App settings: Ghostty, DMS, Hyprland, title bars | Copied into your home folder when your account is made | Yours. Updates never touch them |
| Screen lock | Locks before the computer sleeps (lid closed too), after 10 minutes idle on power and 5 on battery: DMS keys `lockBeforeSuspend`, `acLockTimeout`, `batteryLockTimeout`, copied into your home once | DMS Settings → Power & Sleep. Your choice stays |
| Terminal logo (fastfetch) | On, unless you turned it off in the installer. The layout is `/etc/xdg/fastfetch/config.jsonc`, updated with the OS | `ujust fastfetch off` saves your choice in `~/.config/oni-blue/fastfetch-off`. Your own `~/.config/fastfetch/config.jsonc` wins over our layout |
| Title bars | Auto, with Oni Blue's picks for a few apps (a bar on Ghostty, Android apps (our app and each Android app) and Wallpapers; none on DMS's windows), in `/usr/share/oni-blue/hypr/hyprbars-defaults.txt`, updated with the OS | Your Show, Hide, All windows and button choices (Title bars tab, saved in `~/.config/hypr/hyprbars-*.txt`) load after ours and always win |
| Colors | DMS's own Material palette ("dms"), from the wallpaper | DMS Settings → Theme & Colors → Material palette (2021, 2025 or dms) |
| Helium | A new profile ("Personal") starts in Compact layout with GTK colors (they follow your wallpaper), and doesn't nag to be the default browser (the browser picker is, on purpose) | Change the layout or theme in Helium; updates leave it alone |
| Thorium | A new profile draws its own title bar with its own close button ("Use system title bar and borders" off), so Oni Blue's title bar doesn't add a second one | Thorium's Settings → Appearance; updates leave it alone |
| Browsers | The ones you picked in the installer (Helium if it had no internet), installed once | Add or remove the Flathub ones in Bazaar. Helium and Thorium aren't in Bazaar: `ujust remove-helium` / `ujust remove-thorium` (profiles stay; `ujust install-…` brings them back). Updates never put a removed one back |
| Wi-Fi | The network you joined in the installer | DMS's network settings (forget it, or join others) |
| Default browser | Links go through the browser picker, which asks every time. It stays the default: when a browser makes itself the default (or one is picked in DMS Settings → Default apps), the picker takes links back, shows that browser first and says so in a notice (owner, 2026-11-30) | Picker settings (gear or `S`): turn off "Keep the picker as the default browser", and a default you pick in DMS Settings → Default apps stays; "Never ask" opens your default profile straight away. Or `ujust browser-picker off` |
| Window glass | Windows start see-through at 87% (DMS's own Window opacity setting, owner 2026-11-30). Oni Blue sets no opacity or blur in Hyprland, so DMS's settings always work (owner, 2026-11-29) | DMS Settings → Hyprland → Window opacity, and Theme → Surfaces → Background blur. The bar's Window transparency button switches between solid and your opacity |
| Bar opacity | The Main Bar starts at 65% opacity (DMS's own bar setting, owner 2026-11-30) | DMS Settings → Bar → Appearance → Opacity |
| Light or dark | Dark, or Light if you picked it on the installer's Your style screen (DMS's own setting, set once) | The bar's Light or dark button, or DMS's Dark mode tile |
| Window buttons | On the right, or on the left if you picked "Buttons on the left" on the installer's Your style screen (on to start with when you pick Mac). Written once to Title bars' own file, `~/.config/hypr/hyprbars-style.txt` | DMS → Title bars → Buttons on the left or right |
| Top bar with a notch | Only if you picked "My screen has a notch" on the installer's Your style screen: DMS's own Spacer (400 px) fills the middle of the bar; system monitors and music move to the end of the left side, the clock and the rest to the start of the right. Written once to DMS's `settings.json`. It shows on every screen, external ones too | DMS Settings → Bar → Widgets: change the Spacer's width, remove it, or move widgets back |
| Light or dark button | In the bar, right after the weather (`oniLightDark`, on for new accounts) | Click it, or DMS's Dark mode tile. Remove it in DMS Settings → Bar → Widgets |
| Resize from any window edge | On, with a 24 px grab area (DMS's `hyprlandResizeOnBorder` and `hyprlandBorderGrabArea`) | DMS Settings → Hyprland |
| GTK apps and blur | When windows are see-through, GTK 4 apps get Hyprland's blur like every other window: `GDK_WAYLAND_DISABLE=ext_background_effect_manager_v1` in `/etc/xdg/uwsm/env-hyprland` (GTK 4.24 asked for no blur) | `export GDK_WAYLAND_DISABLE=` in `~/.config/uwsm/env-hyprland` gives GTK its own blur request back. Yours loads after ours |
| Hyprland look (gaps, animations) and notices (no update news or donation pop-ups) | Oni Blue defaults in `/usr/share/oni-blue/hypr` (no opacity or blur: those are DMS's) | Anything you set in DMS Settings or in `hyprland.lua` wins, because it loads after them |
| Touchpad | Usual scroll direction (natural scrolling off), and a two-finger click is a right-click (DMS's `touchpadNaturalScroll: false` and `touchpadClickMethod: clickfinger`) | DMS Settings → Mouse & touchpad |
| Touchpad gestures | Mac-like: 3 fingers sideways, up and down; thumb and 3 fingers pinch. Our Gestures plugin is on for new accounts; older accounts keep the lines in `~/.config/hypr/dms/binds.lua` until they switch the plugin on | DMS Settings → Plugins → Gestures. Your own `hl.gesture` lines in `binds-user.lua` win |
| Screen scale | 1x on every screen (Hyprland would guess, often 1.5x on laptops) | Set a scale in DMS Settings → Displays and it wins: DMS saves its own rule after ours. Once you save Displays, DMS also adds its own rule for any other screen (scale auto), which replaces our 1x |
| Wallpapers: Super+Shift+W, random order, Any | `Super+Shift+W` picks the next wallpaper at random from this mode's folder, and the 15-minute rotation is random too (DMS's `wallpaperCyclingRandom`). Colorful ones that suit both modes go in Pictures → Wallpapers → Any, with a link in Dark and Light; a picture you add to Any gets its links too | DMS Settings → Wallpaper → Cycling (turn Random off), or DMS Settings → Keybinds. A link you delete from Dark or Light stays deleted |
| Tiling layout and Num Lock | Dwindle, with preserve split on, smart split off and new windows to the right; Num Lock on at login. Set in DMS's own settings, so DMS shows them | DMS Settings → Hyprland → Layout, and Keyboard → Num Lock at startup |
| Keyboard layout | The one you picked in the installer, in DMS's keyboard setting. The installer's keyboard menu follows the language you pick until you choose a layout yourself | DMS Settings → Keyboard |
| System language | The language you picked in the installer becomes the system's (`/etc/locale.conf`, for example `de_DE.UTF-8`; the keyboard picks the region, so German with a Swiss keyboard is `de_CH`). DMS, our apps and the welcome guide follow it | DMS Settings → Language for the desktop, or `localectl set-locale` for the system |
| Fonts | Atkinson Hyperlegible Next (text), Atkinson Hyperlegible Mono (code, terminal), IBM Plex Sans Light (display), in DMS's `settings.json`, set once. GTK apps and anything that asks for sans-serif or monospace get the same two (system defaults: `90_oni-blue.gschema.override`, `/usr/share/fontconfig/conf.avail/52-oni-blue-fonts.conf`). Ghostty's `font-family` in its skel config | DMS Settings → Theme → Fonts, GNOME Tweaks or `gsettings`, `~/.config/fontconfig/fonts.conf`, Ghostty's config: yours wins |
| Kernel free-memory reserve | 16 MB (`vm.min_free_kbytes`, `/usr/lib/sysctl.d/60-oni-blue-memory.conf`); the kernel picked 66 MB | A file in `/etc/sysctl.d/` wins |
| Cursor | Bibata is the system default (`cursor-theme`), so DMS's "System Default" means Bibata | DMS Settings → Cursor, or GNOME's settings: yours wins |
| GTK 3 apps (virt-manager and others) | They draw dark in dark mode and light in light mode, in the DMS colors: `gtk-theme` starts as `adw-gtk3-dark` (system default in `/usr/share/glib-2.0/schemas/90_oni-blue.gschema.override`). A new account's first login presses DMS's "Apply GTK colors" once for you (`oni-gtk-first-apply.service`), and from then on DMS switches the theme with the mode. Accounts made before this have no change: press the button yourself | Switch Dark mode in DMS or the bar's Light or dark button. Pick your own GTK theme (for example in Tweaks or `gsettings set org.gnome.desktop.interface gtk-theme ...`) and DMS leaves it alone. DMS Settings → Wallpaper & colors → App theming: "Apply GTK colors", and the GTK switch under the templates turns the recoloring off |
| Window corners | Squircle corners (`rounding_power` 4); how round they are is DMS's | DMS Settings → Theme (corner radius). For the shape, set `decoration.rounding_power` in `hyprland.lua` |
| Default apps (images, video, text, archives, folders) | Under Hyprland, images open in Loupe, video and music in Celluloid, text in Text Editor, archives in File Roller, folders in Files, PDFs in PDF Viewer, Word, spreadsheet and presentation files (docx, xlsx, pptx and the OpenDocument ones) in File Roller until an office app ships, and Ghostty is the terminal (`/usr/share/applications/hyprland-mimeapps.list`, `~/.config/xdg-terminals.list`). Web pages go to the browser. The welcome guide shows what your computer really uses | DMS Settings → Default apps, or right-click → Open with → "Always use": yours wins |
| Mail and Maps links | None picked: a click on a mail or map link asks which website gets it (Gmail, Outlook / OpenStreetMap), says what goes there, and opens nothing on Cancel. Those sites are listed in DMS Settings → Default apps | DMS Settings → Default apps → Mail and Maps: your pick wins (`~/.config/mimeapps.list`) |
| Open and save dialogs | Dux Files, DMS's file manager, shows every app's open and save dialog (`/etc/xdg/xdg-desktop-portal/hyprland-portals.conf`). It floats in the middle of the screen (Hyprland rule `oni-file-dialogs`) | `ujust file-dialogs gtk` for GTK's dialog, `ujust file-dialogs dux` back. It writes `~/.config/xdg-desktop-portal/hyprland-portals.conf`, which wins. A DMS window rule of yours wins over the floating |
| Android apps | What you picked on the installer's Android screen ("Not now" starts picked), downloaded once at first boot | `ujust setup-android` to add, change or remove it. Removing it sticks: first boot's download never runs again |
| RAM saver | Asked in the installer: picked when the computer has under 5.5 GB or no GPU drawing; on, it writes DMS's blur, frame and window opacity once | `ujust ram-saver on` or `off`, or the same settings in DMS Settings |
| Android app windows | Each Android app opens in its own window (Waydroid's multi-window mode, set once when Android is set up) | `waydroid prop set persist.waydroid.multi_windows false` for one window with all of Android |
| Wisp (shortcut feedback) | On, at the top, apps only | DMS Settings → Plugins → Wisp. Turning it off sticks |
| Gestures plugin | On, with the Mac-like gestures above; three-finger drag off | DMS Settings → Plugins → Gestures. Off means Oni Blue's defaults |
| Presets (keys, gestures, scrolling like Windows, Mac or GNOME) | Nothing applied: Oni Blue's defaults. A style you pick in the installer is applied once, at the first login, then never again. The app is on for new accounts (`oniPresets`) | The Presets app, any time. A shortcut you set yourself in DMS Settings → Keybinds is never changed by a preset, and **Back to Oni Blue's defaults** removes only what the app set. DMS Settings still changes every key, gesture and scroll direction one by one |
| Use ⌘ in apps, like a Mac (Mac keys) | Off. Only the Presets app turns it on (after Save), and only with Mac keys | The switch in the Presets app. The ⌘ keys are ordinary DMS keybinds: change or remove each one in DMS Settings → Keybinds, and the app never puts it back |
| Put ⌘ next to the space bar (Mac keys) | Off. Only the Presets app turns it on (after Save) | The switch in the Presets app, or DMS Settings → Keyboard → XKB options (`altwin:swap_alt_win`). The app removes only that option, and only when you leave Mac keys or switch it off |
| Magnifier (zoom) | Normal size | The zoom keys of a style. It is never saved: a reload or a new login is back to normal |
| Newer presets from GitHub | Nothing downloaded. The shipped list is used | **Check for newer presets** in the Presets app downloads one file, only when you press it. GitHub sees your internet address, as any website does |
| Launcher | New accounts: Oni Blue's launcher on, its button in the dock instead of DMS's Applications button (DMS's own dock switch), the launcher keys call `oni-launcher`, apps A–Z (DMS's `sortAppsAlphabetically`). Web search off. Accounts made before it keep DMS's launcher | DMS Settings → Plugins → Launcher, and DMS Settings → Dock. `ujust launcher oni` or `dms` switches the plugin, the dock button and the four launcher keys; a key you changed stays yours |
| Web apps in the launcher | On for new accounts: labeled by profile. The second line says browser and profile; the profile goes in the name only when an app is in more than one profile. Every profile shows | DMS Settings → Plugins → Web apps. A name you set or a web app you show again stays yours. "As the browser made them", "Put everything back" or switching the plugin off removes only what it set |
| Oni Color Picker, Emoji | On. Color: HEX, card at the top for 6 s, 12 recent colors. Emoji: `:` trigger, type and copy | DMS Settings → Plugins. Recent colors and emoji are kept in `~/.local/state/dms/plugins/` |
| Oni UPS (battery backup plugin) | Off, so nothing checks for a UPS every 30 s. All notes on, low at 30% once it's on. `oni-setup-ups` turns it on when you set up a UPS | `oni-setup-ups` (or the notice when a UPS is plugged in), or DMS Settings → Plugins → Battery backup. `oni-setup-ups --off` turns it off again |
| DMS screen frame and background blur | Frame on, connected style (owner, 2026-11-30; it was off from 2026-11-29). Background blur on: the bar and DMS's panels are frosted glass (owner, 2026-11-29) | DMS Settings → Bar → Frame, and Interface style → Background blur |
| Digital wellbeing (screen time) | Off: DMS keeps no log of which apps you use (it would write one every minute) | DMS Settings → Digital wellbeing: turn it on and it stays on |
| Night light | On (DMS's night mode, its own temperatures). It follows the sun where you are when setup knows the place: the city you typed, or "Find my city once" (the place setup found). Setup writes DMS's latitude and longitude; sunset is worked out on this computer, nothing more is sent. Offline, no weather, or no answer: 6 p.m. to 6 a.m. (DMS's time mode). Accounts made later get the time mode | DMS Settings → Displays → Gamma control (Night mode, Automatic control, Time or Location). Updates never change it |
| Brightness slider | Right after the volume slider in quick settings | DMS's quick settings Edit button: move or remove it |
| Weather location | You choose on the installer's Privacy screen: "Find my city once" (setup asks BeaconDB once where you are, from nearby Wi-Fi or your internet address, and OpenStreetMap for the city's name, then shows it with a Change button), a city you type, or no weather. "Find my city once" starts picked there, one tap to change; there's no default city. Nothing follows you afterwards: GeoClue's helper (its agent) stays off, so GeoClue tells no app where you are. Accounts made later start with no place set, so the bar shows "--" until you pick one. The forecast comes from Open-Meteo, a place name from OpenStreetMap | DMS Settings → Weather (Auto location, or type a city; or turn weather off). `ujust location on` or `off` starts or stops GeoClue's helper |
| Wallpapers | Oni Blue's own and the extras you kept in the installer, in Pictures → Wallpapers (Dark and Light). The desktop rotates through them every 15 minutes | Delete or add pictures there, or pick another wallpaper or folder in DMS Settings → Wallpaper. Updates never add or bring back wallpapers |
| Wallpaper groups | The installer's styles (Anime, Pixel Oni, Oni Blue…) become your first groups in the Wallpapers app, in `Pictures/Wallpapers/.groups.json` | Rename, pause or remove them in the Wallpapers app, and put a picture in more than one. Updates never write that file |
| Sharing: install count, Homebrew analytics, Wi-Fi sign-in check | Off, unless you switched one on on the installer's Privacy screen. Homebrew's switch is set once, when it first unpacks | `ujust countme on`, `brew analytics on` and `ujust connectivity-check on` (each also takes `off`). `ujust privacy` lists them. Updates keep your choice |
| Firewall | Ports 1025-65535 open to your network, as on Fedora Workstation; port 22 (ssh) and other ports below 1025 closed. Rules in `/usr/share/oni-blue/firewall/`, updated with the OS | `ujust firewall open 22/tcp` (or any port, `close` too) writes `/etc/oni-blue/firewall.d/local.nft`, which updates never touch. `ujust firewall use-firewalld` switches to Fedora's firewalld; updates keep that too |
| DMS Settings → Plugins list | Shows every plugin, on or off (DMS's list filter set to All in its `~/.cache/dms/cache.json`, owner 2026-11-30). DMS's own default shows only plugins that are on, so a plugin you switched off seemed to vanish | The Filter menu on that page. Your pick stays |
| DMS plugin browser | Off: only Oni Blue's plugins | `ujust dms-plugins on` (writes `/etc/dms/cli-policy.json`, which wins over ours) |
| Login screen look | Oni Blue's: a new account's wallpaper, colors and settings (`/usr/lib/tmpfiles.d/oni-blue-greeter.conf`), updated with the OS. Keyboard layout from the installer, written once to `/etc/greetd/dms-hypr.lua` | DMS Settings → Greeter, or `dms-greeter sync`: copies your account's look to the login screen and wins. It adds you to the `greeter` group and lets the login screen read your DMS settings files, so it's your choice, never automatic. Edit `/etc/greetd/dms-hypr.lua` as root for another layout; it's never rewritten |
| PIN login | Off, unless you picked it in the installer (a PIN only you typed; its hash is in `/var/lib/oni-blue/pin`, root only) | DMS Settings → Plugins → Login and PIN or `ujust pin`: on, change, how long, off. Updates never change it |
| TPM unlock at start-up | Off, unless you picked "PIN at start-up" in the installer | `ujust tpm on\|off`. The disk password always stays as a second way in |
| Boot menu | Hidden on a normal start (Shift or Esc shows it); shown for 10 s after a start that didn't finish, in the Oni Blue look. Copied to `/boot/grub2/oni-blue` when you install | Edit or delete `/boot/grub2/oni-blue/menu.cfg`; updates never rewrite it |
| Start-up screen | After you log in, the Oni Blue mark turns with "Starting your desktop" until the bar and wallpaper are up (it only appears if that takes more than about half a second). Remembers your first login in `~/.local/state/oni-blue/desktop-started` | `systemctl --user mask oni-startup-screen.service` turns it off; updates leave that alone |
| Welcome guide at first login | A new account's first desktop login opens the welcome guide, once. `/etc/skel` gives the account `~/.local/state/oni-blue/welcome-guide-pending`; `oni-welcome-guide.service` removes it and opens the guide | Close it; it never opens by itself again. Open it any time from the launcher (Welcome to Oni Blue). Updates never add the marker to an existing account |
| Prompt (starship) and shell aliases (fish) | The Oni Blue prompt and aliases, kept current by updates | Make `~/.config/starship.toml` or add to `~/.config/fish/config.fish`, and yours wins |

The one trade-off: when we improve a default you already have a copy of (for example
the Ghostty config), your copy doesn't change. You can compare it with the new one in
`/etc/skel/`.

## Pain points we fix by design

| Old pain | Why it goes away |
|---|---|
| Polkit agent crash loops, unreliable password prompts | DMS provides the single polkit agent; nothing else ships one |
| Portals starting too early, file picker crashes | Standard Fedora portal setup under the uwsm session |
| Browser cookies lost (keyring) | Fedora's keyring (oo7), unlocked by the password you type at the login screen |
| Nautilus taking 15-27 s to open (bloated `XDG_DATA_DIRS`) | NixOS-specific; doesn't happen on Fedora |
| PWA / Flatpak path fixers | NixOS-specific; not needed |
| hyprbars reload races | Every title bar rule is made in one ordered step, rebuilt on each config load |
| hyprlock vs DMS lock | DMS lock only |
| Missing terminal font | Font installed in the image |
| Apps with no tray icon in the DMS tray | Flatpak apps are allowed to show tray icons (blocked by Flatpak by default), Signal's tray icon is switched on, and the tray libraries are in the image |

## Left out (machine-specific)

AMD-only tweaks, USB speaker preference, ultrawide layout rule,
Bluetooth driver patch, VHDX/BitLocker tools, Steam (Bazzite territory, or install via Bazaar).
These can live in a personal layer on top later.
