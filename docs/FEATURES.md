# Oni Blue: pre-configured features

What ships ready on first boot. Drawn from the current Onitsoga Labs NixOS setup:
what worked, what was painful, and what Bluefin-DX + DMS already solve.

Legend: ✅ carry over · 🔧 carry over, but fixed · 🎁 already in Fedora / DMS · ❌ leave out

## Look and feel

| Feature | Plan | Notes |
|---|---|---|
| Oni Blue logo everywhere Fedora's was | 🔧 | About page, menus, boot splash and the app launcher at the left end of the DMS dock (the full mark on a disc in your theme's main color, the mark in that color's matching ink, so it stays clear on a see-through dock; change the color or logo in DMS Settings → Dock). Rendered from `branding/logo` at build time, using the file `branding/BRAND.md` picks for each place |
| Papirus icons, dark and light | ✅ | Papirus-Dark in dark mode, Papirus-Light in light mode, for app, folder and tray icons in DMS, GTK and Qt apps. From Papirus's own release (Fedora's package is over a year behind) |
| Bibata-Modern-Classic cursor, size 24 | ✅ | Set once, in every place that needs it (GTK's default `cursor-theme`, which DMS's "System Default" reads, Hyprland, XCursor) |
| Window glass (see-through windows, blur) | ✅ | DMS controls it: Settings → Hyprland → Window opacity (windows start see-through at 87%), and Theme → Surfaces → Background blur. The Window transparency tile in quick settings switches between solid and your opacity; a right-click opens the setting. The bar and DMS's panels are frosted glass. GTK 4 apps (GNOME apps, Celluloid, Bazaar, Files) get the blur too: the session keeps GTK from asking Hyprland for an empty blur area (`/etc/xdg/uwsm/env-hyprland`). Ghostty asks for blur itself (`background-blur = true`) |
| Smooth slide animations | ✅ | |
| Material You colors from wallpaper | 🎁 | DMS built-in |
| Fonts: Atkinson Hyperlegible, IBM Plex Sans Light | 🔧 | Atkinson Hyperlegible Next for text, Atkinson Hyperlegible Mono for code and the terminal, IBM Plex Sans Light for big display text (the clock). Picked for easy reading (owner, 2026-12-01). Set in DMS's own Font, Monospace and Display settings, and as the GTK and system default. Ghostty has the Nerd Font icons built in, so the prompt's icons stay. Letters these fonts lack (Cyrillic, Greek, Arabic, Hebrew, CJK, Vietnamese) come from Noto |
| Wallpaper picker and 15-min rotation | ✅ | Seven Oni Blue wallpapers, each in a light and a dark version (built by `branding/wallpapers/build_wallpapers.py`). `/usr/share/backgrounds/oni-blue/` has `dark/`, `light/` and `all/` (both modes). Every install gets them. The installer's Wallpapers screen offers 53 extras in seven styles (anime, cinematic, cosmic, painterly, photo, pixel Oni, pixel vivid). All start picked; leave out the dark or light ones, a style, single pictures, or all of them. Oni Blue's own and the kept extras go in your Pictures → Wallpapers (Dark and Light, by how bright they are, and Any for colorful ones that suit both, linked into Dark and Light). That folder is yours: delete or add pictures, and updates never add or bring back any. WebP works (qt6-qtimageformats). DMS uses a separate wallpaper per mode and rotates within that mode's folder every 15 minutes. Default: procession. GNOME, and accounts made later, use the same set from the system |
| Wallpapers app | ✅ | **Wallpapers** in the launcher: every wallpaper as a thumbnail, by mode (In dark mode, In light mode, Both modes, Paused) and by your own groups. Add pictures or a whole folder (button or drag from Files): they're copied, with a suggested look you can change, and duplicates and name clashes handled. Change a look in one click or with D, L, A, many at once. Make, rename, pause and remove groups; a picture can be in several (G shows a check per group). Use one now, or for the other mode; a Light picture while dark asks: switch to light mode and use it, or add it to dark mode too. The Dark mode and Light mode cards on top switch the desktop's mode (through DMS). Pause pictures or groups (kept, out of rotation; a picture you paused yourself stays paused when its group resumes). Remove goes to the Trash with Undo. Shows which one is on now in each mode, and warns when a mode has none |
| Title bars on windows (hyprbars) | ✅ | Auto per window, with Show/Hide per app (see below) |
| Lock screen | 🔧 | Use the DMS lock only; the old setup fought hyprlock vs DMS |
| Dark mode | 🎁 | |
| Brightness in quick settings | ✅ | A Brightness slider next to the sound row (`Super+A`). Laptop screens use the backlight. Desktop monitors that speak DDC/CI change their own brightness: DMS talks to them over the graphics card's I2C bus, which Oni Blue opens to the person at the computer (`60-oni-blue-ddc.rules`, ddcutil's rule). Other screens and virtual machines get DMS's software dimming. With no screen it can reach, the slider shows greyed out |
| Night light (blue light filter) | ✅ | On for new accounts, with DMS's own settings (4500 K at night). When setup knows your place, it follows your sunset there; otherwise it runs from 6 p.m. to 6 a.m. See "Your settings are yours" |
| No "recent files" tracking | ✅ | Privacy default |
| Wi-Fi in the installer | ✅ | Optional Internet screen: shows a cable connection, lists Wi-Fi networks to join (or Skip). With a camera, "Scan a QR code" reads the Wi-Fi code on a router or a phone that shares its Wi-Fi, and joins (hidden networks too). The camera is on only while the scan is open, and the picture stays on the computer. The installed system keeps the network you joined, so your apps download at first boot. Work (802.1X) networks: set them up after installing |
| Your style in the installer | ✅ | Right after the account: light or dark (Dark starts picked, each shown as a tiny desktop), and where you're coming from: Windows (picked to start with), Mac or GNOME. Keys, touchpad gestures and scrolling then work like that system from the first login (the Your Style app's styles). The switches that come with the pick are grouped and tagged with the systems that turn them on: natural scrolling on the touchpad (Windows, Mac, GNOME) and, apart from it, on the mouse wheel (Mac), and "Use ⌘ in apps, like a Mac" (on with Mac; it needs the Mac keys, so it is greyed out for the others). Each follows the pick until you flip it; a flip stays when you pick again. Both scroll switches work at once in the installer, so you can try them. "My screen has a notch" (off to start with) keeps the middle of the top bar free for a camera notch. Change any of it later in the Your Style app (the bar: DMS → Bar → Widgets). Window buttons are always on the right. The installer itself always leaves room at the top for a notch |
| Account picture in the installer | ✅ | The account screen has a grid of 72 Oni Blue pictures (oni, wisps, yokai, food, space, nature, objects, shapes and a "cool" set), with a big preview next to your name. A random one starts picked each time; Shuffle picks another. Arrow keys or a click choose. It becomes your picture at the login screen, the lock screen and in DMS (AccountsService). Change it later in DMS Settings → Users & accounts |
| Privacy always marked in setup | ✅ | Every setup choice that touches privacy (computer name, weather, sharing) carries a blue PRIVACY note saying who gets what, and the Privacy screen lists them all with a Change button |
| Nothing shared unless you say so | ✅ | Privacy default. The installer has a Privacy screen: the weather ("Find my city once", which starts picked but sends nothing until you press "Find my city now"; a city; or none) and three switches, all off: Fedora's weekly install count (countme), Homebrew's analytics, and NetworkManager's Wi-Fi sign-in check (asks fedoraproject.org every 5 minutes). `ujust privacy` shows what's on and how to change it |
| Privacy controls in the bar | ✅ | DMS's privacy icons, but a click opens a popout that acts (Oni Blue's `oniPrivacy` plugin, on for new accounts). **Microphones:** one switch mutes every one, and any plugged in while muted; apps hear silence. **Camera off:** apps keep running and see a black picture (PipeWire), and USB cameras are detached, so apps that open the camera themselves (Chrome, Zoom) find none. It stays off after a restart, until you turn it on, and asks no password. Built-in cameras that can't be detached (newer Intel laptops) still give a black picture through PipeWire; the popout says so and names any app that holds the camera itself, with Close. **Screen sharing:** each app sharing, with Stop. Nothing switches from the bar itself (owner, 2026-12-03) |

### Title bars: Auto, Show or Hide

- **Auto (the default for every app):** our hyprbars build checks how each window asks
  to be decorated. A window that asks the desktop for a title bar gets one. One that draws
  its own, or never asks (GTK, libadwaita, Chromium, Electron), gets none, so there's
  never a double bar. It decides per window, not per app: a Chromium browser's main window draws its
  own bar, but its profile picker doesn't, so the picker gets ours. X11 apps keep a bar.
- **Oni Blue's own Auto picks** for a few apps (`/usr/share/oni-blue/hypr/hyprbars-defaults.txt`,
  updates with the OS): a bar for Ghostty (it draws none), none for DMS's own windows and
  our Wallpapers and Security windows (they draw their own maximize and close at the top right).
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
  centered). Always on the right, close in the corner (owner, 2026-12-03: no left side;
  an old `side=left` in `hyprbars-style.txt` is ignored). A live preview of the bar;
  move them, remove them, or add Full screen.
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
| `Super+Space` | Launcher (like the Start menu): apps, files, settings, a calculator. `Super` alone does nothing (owner, 2026-12-03): it never opens anything by accident |
| `Super+E` | Files |
| `Super+L` | Lock |
| `Super+D` / `Super+M` | Show desktop; press again to go back (accounts made from 2026-11-30) |
| `Super+V` | Clipboard history |
| `Alt+Space` | Dictation: talk, press it again, and the words are typed where the cursor is. The first press asks to turn it on |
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
| Change the gestures | DMS Settings → Plugins → **Gestures**: what each swipe and pinch does, four-finger swipes, Mac-style three-finger drag, swipe distance. A touchscreen follows the same choices with 3 or 4 fingers |
| Like Windows, a Mac or GNOME | The **Your Style** app (in the launcher) sets shortcuts, gestures and scrolling to one of these styles: pick, then Save. See Oni Blue tools |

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
| AI | None preinstalled. The **AI Tools** app (or `ujust ai`) lists 21 tools: AI agents, the desktop apps their makers publish for Linux, and Ollama and LM Studio for models on this PC. Type to find a tool by its name, maker or command, then click **Install** for its command line or its desktop app (an app always comes with its command line). The installer's own lines show while it works, and **Open** starts it when it's done. In a terminal, `ujust ai` keeps the numbered list, where `all` installs every command line and `all+` every app as well. Each tool shows with its maker's logo. Command lines install with each maker's own installer, into your home folder, and start from a terminal by name (`claude`, `codex`); **Open** in the window starts one in the terminal too. Desktop apps come from each maker's download, checked against its signature or checksum where it publishes one, show in the launcher with their maker's own icon, and update daily. Removing one keeps its settings. Agents, with their apps: Claude Code (Claude Desktop), Codex (ChatGPT), Antigravity CLI (Antigravity), Grok Build CLI (Grok Build, formerly Cursor), Copilot CLI (GitHub Copilot), Amp (Amp Desktop), OpenCode (OpenCode Desktop), Droid (Factory), Hermes Agent (Hermes Desktop), OpenClaw (OpenClaw), Goose (Goose), Qwen Code (Qwen Code Desktop), T3 Code (T3 Code), Devin (Devin Desktop, formerly Windsurf), Kimi Code, Kilo, Muse Code, Crush, Aider. What they need comes with DX (Dev, below). Hermes Agent installs with its voice: speech to text (faster-whisper) and spoken replies (Piper), both on this PC (`ujust ai setup hermes` for one installed earlier). Desktop apps keep their sign-ins in the keyring | Each maker's installer; Anthropic's, OpenAI's, Amp's and Cognition's signed repositories; GitHub releases; each maker's download page or feed |
| Dictation | **Off until you turn it on.** The first `Alt+Space` asks, and so does **Dictation** in the launcher; turning it on downloads a 142 MB speech model (the English one, or the multilingual one set to your language). Then press `Alt+Space`, talk, press it again, and the words are typed where the cursor is. Speech becomes text on this PC and never leaves it. A tray icon shows while it's on. `ujust dictation on`, `off` or `status`. x86 PCs from 2013 on (AVX2); not on ARM yet | Voxtype's own Fedora package with a pinned checksum, trimmed to its CPU build (about 62 MB) |
| Editors | Text Editor. VS Code, Zed and others are in Bazaar. VS Code built in: planned | Flathub |
| Terminals | **Ghostty (default)** with fish, colors from DMS (follow the wallpaper), a solid background (see-through and frosted when DMS's Window opacity is under 100%), JetBrainsMono Nerd Font 13, a comet cursor trail, and the starship prompt from the NixOS setup (time, folder and git pills with icons; old prompts shrink to the arrow). The only terminal: kitty was dropped, nothing needed it | Default config in `system_files/etc/skel/.config/ghostty/config` |
| Shell | **fish** inside the terminal (Ghostty); bash stays the login shell so AI tools and scripts keep working. Starship prompt, zoxide (`cd`), fzf, eza (`ls`, `ll`, `lt`), bat (`cat`), micro as the editor. `grep` and `find` stay the real ones so copied commands work | `/usr/share/fish/vendor_conf.d/oni-blue.fish` (updates with the OS); your own in `~/.config/fish/config.fish` |
| Browsers | **GNOME Web (Epiphany)** comes with Oni Blue, the one browser in the image (like elementary OS). The installer doesn't offer others: if you want one, install it yourself from Bazaar (Firefox, Brave, Chromium, Chrome and more) | GNOME Web: a Flatpak from Flathub, like every app, so you can uninstall it (the launcher, or Bazaar). Others from Flathub too. All system-wide, updated daily by `oni-flatpak-update.timer`. Its search suggestions are off (they send what you type to DuckDuckGo): GNOME Web's Settings → Search. Sync is off, tracking protection is on |
| Dev | Podman, toolbox, QEMU/KVM with virt-manager (VMs through libvirt, with a NAT network and a TPM for Windows 11) and virt-viewer (the SPICE window), Homebrew. make, gcc, g++ and cmake; Node.js 26 with npm and npx (`npm install -g` installs into your home folder); uv and uvx (fetches an older Python when a tool needs one); pip and the Python headers. gh (GitHub), tmux, git-lfs (set up for every account), podman-compose, sqlite3, ninja, strace, tesseract (OCR), sox and vulkaninfo. git keeps HTTPS tokens in the keyring. Docker, devcontainers, lazygit and direnv: planned (today: `brew install lazygit direnv`) | RPM / Homebrew |
| Task manager | DMS process list | Built into DMS |
| Disk usage | Disk Usage Analyzer, **QDirStat** | Flathub / RPM |
| Gaming | **Steam**, one click in Bazaar (not preinstalled). Game controllers and VR headsets work in it at once: the image has Valve's controller rules (`steam-devices`), which a Flatpak can't add itself. Big Picture opens full screen and goes back to full screen when a game quits (`Super+F` toggles full screen for any window). Games are always solid (never see-through like other windows), and a full-screen game keeps the screen awake while you play with a gamepad. The first start takes a few minutes while Steam updates itself | Flathub; the controller rules update with the OS |
| Graphics drivers | AMD and Intel run Mesa, Fedora's open-source drivers, in every image. NVIDIA has two extra images for x86 PCs with NVIDIA's own driver: **oni-blue-dx-nvidia** for GTX 16, RTX 20 and newer, and **oni-blue-dx-nvidia-legacy** for GTX 900 and GTX 10 (NVIDIA's 580 driver, the last one for those cards). The download page asks which graphics you have and picks the installer. On the standard image an NVIDIA card runs the open-source driver, which is slower and has no DLSS, and GTX 10 and older cards run games very slowly on it. At login, a notification says when another image fits your graphics better, with Switch, Not now and Don't ask again (it reads this PC only; nothing is sent). `ujust graphics` shows the same and switches. With Secure Boot on, NVIDIA's driver needs a key set up once, on a blue screen at the next restart; the password is `universalblue`, the same as Bazzite and Bluefin. At each start, the NVIDIA images add any missing Flatpak driver parts for the running driver, so Steam keeps working after a driver update. Not yet tried on a real NVIDIA card | Mesa from Fedora; NVIDIA's driver from Universal Blue's signed builds |
| Disks | GNOME Disks | RPM |
| Files | **Dux Files** (DMS's file manager: tabs, split panes, opens zip/7z/rar itself). No Dolphin | RPM from the Dux COPR |
| Video | **Celluloid** (default player) | Flathub |
| Images, text, calculator | Image Viewer (Loupe), Text Editor, Calculator | Flathub |
| Camera | **Camera** (GNOME Snapshot): photos and videos from the webcam | Flathub |
| PDFs | **PDF Viewer**, Oni Blue's own (pages, search, zoom, print, filled-in forms): WebKitGTK with the PDF.js reader Firefox uses | Image |
| Office, photo, video, design, 3D | In Bazaar: the **ArtCraft launcher** and its apps, from ArtCraft's own source (nothing installed until you pick it; `ujust artcraft on` installs the launcher). Pick apps in it: WordCraft, GridCraft, DeckCraft, PdfCraft, PhotoCraft, FilmCraft, VectorCraft, CADCraft and more | Bazaar checks ArtCraft's source (getartcraft.com) for its app list; `ujust artcraft off` removes the source |
| Archives | File Roller, and **Akizip** (a modern 7-Zip front end: makes 7z, zip and tar; opens rar, gz, bz2 and xz too). In the terminal: `7z` (7-Zip), `zip`, `unzip`, `unar` (opens RAR), `xz`, `zstd` | Flathub / RPM |
| Passwords | The keyring (oo7) keeps apps' sign-ins and opens with your login password. For website passwords, pick your own manager in Security → Saved passwords: 1Password (`ujust install-1password`, from 1Password's own repository, with its browser link and SSH agent), Bitwarden, KeePassXC or GNOME Secrets (Flathub), or Proton Pass's browser extension. Links to Dashlane, Keeper, NordPass, Enpass, LastPass and RoboForm. Command lines for apps and AI agents: `op`, `bw`, `rbw`, `pass-cli` (`ujust install-proton-pass-cli`), `keepassxc-cli`, `pass`, `gopass`, `lpass`, `secret-tool`. KeePassXC's browser extension needs the RPM: `rpm-ostree install keepassxc`, then restart | Your choice |
| USB writer | Impression (Linux ISOs). Ventoy for Windows ISOs: planned | Flathub |
| Stores | Bazaar, Gear Lever, Flatseal, Warehouse | Flathub |
| Display settings | DMS built in (monitor layout, scaling, profiles) | No separate app |
| Network | Tailscale isn't in the image; one command adds it (below) | `ujust` |

**Flathub** apps are listed in `system_files/usr/share/oni-blue/flatpaks.list`. They come with the
installer and are copied while you type your account, so they're there at first start,
even offline; they update by themselves once online. Anything still missing (an app an OS update
added) downloads at first boot, and a notice says when it
waits, downloads and is ready (`oni-apps-status`). A removed one stays removed. **RPM** ones are in the image. The welcome guide (Apps
chapter) and `docs/GUIDE.md` explain each one: keep them in step with these lists.

### Optional apps

Steam, creative apps, Obsidian and VM tools are one click away in **Bazaar** (the
app store). No app picker pops up at first login; only the welcome guide opens, once.

### One-command extras (`ujust`)

In a terminal, type `ujust ` and press Tab: it lists every command with what it does.
Tab after a command offers its choices, such as `on`, `off` and `status`, and after
`ujust ai install` the tools not installed yet. It works in fish and bash.

| Command | Installs |
|---|---|
| `ujust install-ventoy` | **Planned.** Ventoy, the most reliable way to make Windows install USBs |
| `ujust install-mx-tools` | **Planned.** Choose OpenLogi or Solaar for Logitech MX devices |
| `ujust ai` | The AI Tools list in the terminal: type numbers, or `ujust ai install codex chatgpt`, `ujust ai remove codex`, `ujust ai list`. Does what the AI Tools app does. `ujust ai setup hermes` sets up Hermes's voice on an earlier install |
| `ujust install-ollama` | Ollama, to run AI models on this PC, from Ollama's GitHub releases (checked against the release's checksums). Installs into your home folder, serves on this PC only (127.0.0.1:11434) and updates daily, waiting while a model is loaded. NVIDIA PCs get CUDA; AMD and Intel cards use Vulkan. Cloud models and web search start off (`~/.ollama/server.json`). `--remove` undoes it and keeps your models |
| `ujust install-claude-desktop` | Claude Desktop (Chat, Cowork, Claude Code) from Anthropic's signed repository, x86 and ARM, with Claude Code (the same as Claude Desktop's Install button in AI Tools). Checks Anthropic's signature and hashes like apt does, installs into your home folder and updates daily with no restart. Anthropic officially supports Debian and Ubuntu; on Oni Blue it's community-supported. `--remove` undoes it |
| `ujust install-tailscale` | Tailscale from Tailscale's own signed Fedora repository (the same steps as Tailscale's guide for Fedora Silverblue), plus Trayscale (the Tailscale app, from Flathub, also in Bazaar). It works at once, no restart (when a system update is already waiting, it says to restart and run it again), and updates with the OS. Running it again is safe: it only turns the service on and sets you as operator. Doing it by hand works too: add Tailscale's repo file to `/etc/yum.repos.d/`, then `sudo rpm-ostree install --apply-live tailscale` and `sudo systemctl enable --now tailscaled`. The firewall already lets Tailscale through. `--remove` undoes it |
| `ujust install-docker` | Docker Engine, Compose and Buildx from Fedora's own packages (`moby-engine`). No third-party repository, so it never holds back a Fedora upgrade. Adds you to the `docker` group (as good as root) and turns on `docker.socket`; log out and in once. `brew install docker` offers it. `--remove` undoes it; containers and images stay in `/var/lib/docker` |
| `ujust install-vscode` | Visual Studio Code from Microsoft's signed repository, which has no Fedora version in its path, so it never holds back a Fedora upgrade. Updates with the system. `--remove` undoes it; your settings stay |
| `ujust channel stable\|testing` | Switches where updates come from. `stable` is a build that also passed a test boot; `testing` is every build, often a day ahead. Both are signed the same way, your files and settings stay, and the switch applies at the next restart. Needs an admin |
| `ujust graphics` | Shows your graphics cards, the image in use and the one that fits, and offers to switch. `ujust graphics nvidia`, `nvidia-legacy` or `standard` switches to that image. Your edition, channel, files, apps and settings stay, and the switch applies at the next restart. With Secure Boot on, switching to NVIDIA also sets up its key and shows what to press on the blue screen; `ujust graphics secureboot` brings that screen back if you missed it. Needs an admin |
| `ujust ssh on\|off\|status` | Turns the SSH server on and opens port 22, or turns both off again. Off by default. Needs an admin |
| `ujust homebrew-owner NAME` | Gives Homebrew and its automatic updates to another account. Run it before you delete the account that owns Homebrew. Needs an admin |

Everything else (Obsidian, Signal...) is one click away in Bazaar instead of baked in.
Keeps the image lean.

## Oni Blue tools

| Tool | Form | Notes |
|---|---|---|
| Window transparency toggle | DMS plugin | A tile in quick settings: solid, or see-through at DMS's Window opacity. Right-click it (or its bar button) to open that setting in DMS. It only changes that DMS setting |
| Oni Audio | DMS plugin (`oniAudio`) | One row in quick settings (`Super+A`) for sound, in place of DMS's volume slider and its output and input tiles (owner, 2026-12-03): the speaker and a volume slider. The slider sets the volume of the sound output in use. Click the speaker and a panel drops down with every sound output and input: pick one to use it. Right-click the speaker to mute or unmute. DMS Settings → Plugins → Oni Audio swaps the two clicks. Everything goes through DMS's own audio service |
| Light or dark button | DMS plugin (`oniLightDark`) | A tile in quick settings, next to Window transparency (owner's layout, 2026-12-03): one click switches DMS between light and dark mode. Also a bar button you can add in DMS Settings → Bar → Widgets |
| Window title bars | DMS plugin, dash tab and launcher entry | Auto by default (see Title bars above), Show/Hide per app, Undo |
| Security (was Firewall) | Our own Quickshell app (`/usr/share/oni-blue/security-app`, `/usr/libexec/oni-blue/security-app`) and launcher entry | **Security** in the launcher: one window with a menu (Password, PIN, Fingerprint and keys, Auto-login, Accounts for admins, Firewall). Firewall page: its own window, floating in the middle like DMS's settings; drag it next to the app you test, or maximize it. On or off, this computer's addresses, apps, what is listening now, ports to open or close, your changes with Reset. Runs only while open. Changes go through `/usr/libexec/oni-blue/firewall` with pkexec (DMS's password prompt). Same as `ujust firewall` |
| Your Style: Windows, Mac or GNOME | DMS plugin (system, `oniPresets`), dash tab and launcher entry | **Your Style** in the launcher. At the top, **Everything at once** sets all three parts to Windows, Mac or GNOME with one pick (it shows picked only when all three match). Below, three parts, each with Windows, Mac or GNOME: **keys** (Mac: `Super+Tab` switches apps, `Ctrl+Up` shows every window, `Super+Shift+3/4/5` take screenshots, `Super+Ctrl+Q` locks; GNOME: `Super+A` apps, `Super+V` notifications, `Super+Page Up/Down` desktops; Windows: Oni Blue's keys, which already follow Windows), **gestures** (Windows: three fingers sideways switch desktops, four fingers switch apps, three down show the desktop or leave the overview) and **scrolling** (natural or traditional, for the touchpad and the mouse). Each style adds what its people reach for first. Windows: `Win+S` search, `Win+;` emoji, `Win+Print`, `Win+Shift+Space` next keyboard layout, the magnifier (`Win+=`, `Win+-`, `Win+Esc`). Mac: also `⌥⌘Space` Files, `⌘⇧/` shortcuts, `⌘H` show desktop, `⌃⌥←/→` snap (as Rectangle), `⌃⌥⌘←/→` other monitor, `⌥⌘8` zoom. GNOME: also `Super+Shift+Space` layout, `Super+Alt+←/→` desktops, `Super+Shift+Page Up/Down` move the window, `Super+Alt+8` zoom. Mac keys add two switches, off unless you pick them. **Use ⌘ in apps, like a Mac**: `⌘` with a letter, number or sign reaches the app as `Ctrl` (`Ctrl+Shift` in a terminal, so `⌘C` copies there too), `⌘⇧` as `Ctrl+Shift`, the Mac text keys work (`⌘←`, `⌥←`, `⌥⌫`…), browsers get `⌘[` `⌘]` and `⌘Y`, and Oni Blue's own keys move to `⌃⌘` (`⌃⌘V` clipboard) with desktops on `⌃←/→` and `⌃1–9`. **Put ⌘ next to the space bar** swaps the Windows-logo key and Alt on a PC keyboard (DMS's XKB options). `Super+Space` opens the launcher in every style; `Super` alone does nothing. These are ordinary keys in DMS Settings → Keybinds, so you can change or remove each one there. Picking only previews: nothing changes until you press **Save** (Cancel, or leaving the tab, drops it). A shortcut you set yourself is never changed: the app leaves it alone and says so. **Back to Oni Blue's defaults** undoes only what the app set. **Check for newer presets** downloads the newest list from GitHub, only when you press it. Keys go through DMS's own keybind tool, so DMS Settings → Keybinds shows them. Every style is a starting point: **Open Keybinds** opens that page to change any shortcut or add your own. The installer can ask for a style; it is applied once at the first login. Command line: `/usr/libexec/oni-blue/presets status`, `apply`, `reset` |
| Wisp: shortcut feedback | DMS plugin (system, in `/etc/xdg/quickshell/dms-plugins/wisp`) | Press a shortcut that opens an app (`Super+B`, `Super+T`, `Super+E`) and a small glowing pill shows "Opening …" with the keys you pressed, above every window. Its words never change while it's on screen: it fades away when the window appears, and never takes clicks or keys. The name: *onibi* is the Japanese will-o'-the-wisp. **Settings** (DMS Settings → Plugins → Wisp): apps only or every shortcut, top / center / bottom, size, show keys, and how long to wait. How it works: `/usr/share/oni-blue/hypr/general.lua` has each exec shortcut write one line to `$XDG_RUNTIME_DIR/oni-wisp` before it runs; DMS itself is not changed. On for new accounts; on an older account, switch it on in the plugin list |
| Browser profile picker (`Super+B`, and every link you click) | **Standalone Quickshell app**, separate from DMS | **Works with any browser.** Finds every installed browser (native or Flatpak) and its profiles: GNOME Web (one profile, listed last, private window with `--incognito-mode`), Chromium family (Chrome, Brave, Chromium, Edge, Vivaldi...) and Firefox family (Firefox, LibreWolf, Zen). A card per profile with its own name, color and photo, New window or Open link, Private (the incognito hat and glasses; Phosphor duotone icons on these buttons), and that profile's web apps with their real icons. A link shows its site's icon, and **Copy** (or `C`) puts the link on the clipboard instead of opening it. Site icons come only from what your browsers already saved on this computer, never the internet. Each browser shows in its brand color. Asks only when there's a choice; `R` remembers a site's profile. It stays up until you choose, press Escape or click its close button: a click outside, a notification or another window can't close it. Stays the default browser: a browser that makes itself the default goes first in the picker instead. Colors follow DMS. **Settings** (the gear, or `S`): when links ask, a default profile, hide or reorder browsers and profiles, show or hide web apps, the private button, hints and the link's source, roomy or compact cards, and remembered sites you can forget. Its glass follows DMS (popup transparency and Background blur). Arrow keys move between profiles, their buttons and web apps; Enter opens. Saved in `~/.config/oni-blue/browser-picker.json`. `ujust browser-picker off` makes links open straight in your default browser. Still to come: making web apps from the picker |
| DMS settings | Shipped defaults | Copied from the NixOS setup: wallpaper-based colors, animation speed, dock. The dock has a 2 px border in the theme's primary color and no magnification (DMS Settings → Dock changes both). `Super`, `Super+Space` and the launcher button at the left end of the dock open Oni Blue's launcher (see Oni Blue tools; `ujust launcher dms` brings DMS's own back). The owner's look (2026-11-30): the connected screen frame is on (bar 40 px, frosted, primary-container color, slightly bigger icons), windows are see-through at 87% with proportional blur, a 1 px border, no forced split, windows aren't centered when dragged, and a middle click on a dock icon closes the app. DMS's background blur is on (frosted bar and panels) |
| Oni Color Picker (`Super+Shift+C`) | DMS plugin (system) | Pick any color on screen. A card shows it with its nearest name and copies it (HEX by default; RGB, HSL, OKLCH, HSV, CMYK and Hyprland's own format too). Recent colors, shades, readability on white and black, and a typed-in color box in the bar popout. Settings: DMS → Plugins → Oni Color Picker. Inspired by bernardopg's Color Picker |
| Oni Emoji (`Super+.`) | DMS plugin (system, launcher) | Search by name or everyday word, recent and most-used first, your skin tone, categories. Enter types it and copies it, or copy only |
| Launcher (`Super`, `Super+Space`, the dock button) | DMS plugin (system, `oniLauncher`) | Oni Blue's own launcher. One search for apps, files, folders, clipboard, settings, emoji and DMS plugins, with a details pane and every action on the keyboard. Adds an offline calculator and unit conversion (`=`, or just type `12*4` or `5 km in mi`), Run (`>`), Web apps grouped by browser and profile, and web search (`!`, off until you turn it on; you pick DuckDuckGo, Startpage, Brave Search, Google or your own address). Category chips with duotone icons: the ones that fit, then **More ▾** with the rest; the mouse wheel, `Ctrl+Tab` and `Ctrl+1–9` step through them; pick which chips show and their order in its settings. The gear at the end of the search box (or typing "launcher settings") opens its settings. As see-through as your windows (DMS's Window opacity), with DMS's blur. In every language DMS offers. Log out, restart and shut down ask once. `ujust launcher dms` goes back to DMS's launcher |
| Web apps | DMS plugin (system, background) | Tells web apps apart in the launcher. Each one says which browser and profile it opens: "Chrome · Work" on the second line, and "Gmail · Work" in the name when the same app is in more than one profile. Or hide them and open them from the browser picker. Settings: the mode, when the profile goes in the name, what the second line says, and which profiles show. "Put everything back" undoes it all |
| Oni UPS | DMS plugin (system, bar widget) | Battery-backup status, hidden until a UPS answers. Calm notes when power goes out and comes back, a popout with charge, time left, load and a 24-hour graph. Grew from acmagn's DMS UPS Monitor |
| Welcome guide | Its own window (`/usr/libexec/oni-blue/welcome`, WebKitGTK) | **Welcome to Oni Blue** in the launcher: what Hyprland and DMS are, what works differently, the launcher, Your Style, title bars, shortcuts, apps and what opens your files. Speaks the desktop's language (DMS's language setting, then the system's; a language button on the first slide switches it, and its list opens by itself the first time; right to left for Arabic, Persian and Hebrew). Opens by itself once, at a new account's first desktop login (after the installer, or for an account added later), when the bar is up. Never again after that, and never for accounts that existed before an update |
| App download notice | Notification (`oni-apps-status`) | The included apps come with the installer. Apps that still need a download (Flathub browsers, apps an update adds) get a notice: waiting for the internet, downloading, ready, or tried again in 5 minutes. The welcome guide shows the same line |
| What's new | DMS plugin (system, `oniWhatsNew`), notification and launcher entry | When an update is ready, a notification says a restart will finish it, with its new notes, **What's new** and **Restart…** (DMS's power menu). After an update, a notification lists what changed, with a **What's new** button for the whole list: the version you run, an update waiting for a restart (by its number), this version's notes, and the notes before it. The notes come with the image, so nothing is downloaded. **What's new** in the launcher or `ujust whats-new` shows them again. In English, with translated headings |
| Toolbox and distrobox apps | Background timer (`oni-container-apps.timer`, every 2 minutes) | Apps you install in a toolbox or distrobox container show in the launcher with their icon, and you can pin them to the dock. They start inside their container. Remove the app or the container and its entry goes too. `/usr/libexec/oni-blue/container-apps --list` shows them |
| Toolbox app | Launcher entry (`toolbox-open`) | **Toolbox** opens a terminal in your toolbox, the Fedora container where `dnf` works. With none, it says what a toolbox is and offers to make one (about 400 MB, only after you say yes). With several, it asks once which one to open; right-click → **Pick a toolbox** to change it |
| Homebrew and root | `/usr/bin/brew` in front of Homebrew (`brew-guard`) | Homebrew runs as you. When a formula's service needs root (`brew services start tailscale`), `brew` explains why that can't work from Homebrew and offers the system way first: Oni Blue's `ujust install-<name>`, or `rpm-ostree install`. `brew install tailscale` offers `ujust install-tailscale` before downloading. `sudo brew` says to leave out sudo. You can still start Homebrew's copy as yourself |
| Plugins from the DMS plugin browser | Off at first | Only Oni Blue's own plugins load, from `/etc/xdg/quickshell/dms-plugins`, and they update with the system. `ujust dms-plugins on` lets you add any plugin |

### Browser web apps show up as real apps

When you "Install as app" in a Chromium-family browser (Chrome, Brave, Edge,
Chromium...), the web app appears in the launcher, the dock and the app list right away,
with its own icon and window. The browser writes a standard app shortcut to
`~/.local/share/applications`, and DMS picks it up live.

What makes it reliable:
- **Fixed browser paths.** A web-app shortcut remembers how to start its browser. On
  NixOS that path changed with every update, which broke web apps and needed a fix-up
  service. On Oni Blue, system and Flatpak browsers never move, so web apps keep working.
- **Web apps tile like normal windows** and get no extra title bar.
- **You can tell profiles apart.** Install Gmail in your Work and your Personal profile and
  the browser makes two "Gmail" entries with the same icon. Our Web apps plugin labels
  them in the launcher: "Gmail · Work" and "Gmail · Personal", with "Chrome · Work" on the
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
| Terminal logo (fastfetch) | ✅ | Ghostty shows the Oni Blue logo (text art, so it scales and moves with the text) and system info (OS, version, Hyprland, DMS, hardware) when a window opens. Other terminals and the console show the same when you type `fastfetch`. `ujust fastfetch off` or the installer turns the greeting off. See "Your settings are yours" |
| Firewall | ✅ | Oni Blue's own rules, no program running: the same protection as Fedora Workstation's firewall, but port 22 (ssh) is closed. Rules you name and edit in Security → Firewall (SSH, web server, LocalSend, KDE Connect, Syncthing and Steam to start, all off). `ujust firewall` shows it, opens or closes a port, turns it off, or goes back to firewalld. See "Your settings are yours" |
| Security app | ✅ | **Security** in the launcher: your password (the main account's also opens the disk; other accounts' never touch it), the recovery key and the chip, your PIN, fingerprints and security keys, auto-login (the main account only, applied by DMS), saved passwords, and for admins the accounts on this computer, with Reset password for another account (their files stay; their PIN goes off and their saved passwords start empty). Adding and removing accounts stays in DMS Settings → Users. The window floats in the middle (drag it anywhere, maximize or close it from its own buttons). Its Saved passwords page: whether the keyring is open, opening it after auto-login, a fix when it opens with an older password (or a fresh start), a password manager (1Password, Bitwarden, KeePassXC and GNOME Secrets install from there; Proton Pass links to Proton; more managers link to their makers), each manager's command line for apps and AI agents (Ready, or Install), and which app hands your SSH keys to ssh and git (the keyring, 1Password or Bitwarden). Its Firewall page: whether the firewall is on, your rules (each with a name, ports and protocol, Edit and a switch; SSH, a web server, LocalSend, KDE Connect, Syncthing and Steam to start, all off; Add a rule for your own), what is listening now (each program, reachable or blocked, with Open or Close; localhost-only ones folded away), this computer's addresses on your network (to test from another device), and Turn off / Turn on. Each firewall change asks for your password in DMS's own prompt and stays after restarts and updates. Follows the DMS colors, in every language, nothing running while it's closed |
| Updates and accounts | ✅ | Every account gets updates. Each night the PC prepares the next version, which takes effect at the next restart. Apps update daily, apps installed "just for me" too. Anyone signed in can install a system update early (Software updates, or `ujust update`). An admin's password is needed to switch image or channel, add system packages or install apps for everyone. Updates never change an account's settings. Add accounts in DMS Settings → Users & accounts. Details: MAINTAINING → Who can update |
| Login screen | 🔧 | DMS's own greeter on greetd (GDM and the GNOME desktop are gone), in Oni Blue's wallpaper and colors, with the keyboard layout from the installer. Sessions: **Oni Blue** and **Oni Blue (safe mode)** (a clean desktop with Oni Blue's settings, yours untouched; `ujust reset-desktop` starts over). No screen reader there yet. To switch user, log out |
| Disk encryption, picked in the installer | ✅ | The Disk screen asks how the disk unlocks: Don't encrypt, Password at start-up, or Password at start-up and a PIN at the login screen (picked to start with). One password opens the disk and logs you in. With a TPM 2.0 chip the password goes through the chip, which stops guessing, so 6 characters are enough (10 without a chip); updates never break it (no PCRs). A recovery key is shown once at the end of the install. Encryption can't be turned on or off after the install. DMS Settings → Plugins → Password and PIN, or `ujust password`, changes the password everywhere, makes a new recovery key, sets the chip up again or forgets its wrong tries |
| Fingerprint and security key | ✅ | Security → Fingerprint and keys: add or remove fingerprints and security keys (YubiKey and other FIDO keys); they unlock the screen and work for `sudo` (then the password), and the login screen too when switched on in Settings → Greeter (with a PIN, while the PIN works). They stay on the computer. Readers that need a closed driver (Dell XPS 13 9300/9310's Goodix) don't work yet |
| PIN login, like a phone | ✅ | On an encrypted disk: after your password (at start-up, a login or an unlock), a short PIN logs you in and unlocks the screen for 72 hours (or 8 h, 24 h, a week). A restart or 5 wrong PINs ask for the password again. Opens the keyring too. Security → PIN, or `ujust pin`. An administrator can turn off another account's PIN |
| `ujust timezone`, `locale`, `firmware` | ✅ | The time zone, the system language and firmware updates from a terminal (they were in GNOME Settings) |
| Disk health alerts (SMART) | ✅ | Generic, not tied to one drive |
| UPS (battery backup) support | ✅ | NUT installed by default. Plug in a USB UPS and a notice asks once: "Set up" finds it, turns on safe shutdown at low battery, and shows it in the bar. Run `oni-setup-ups` any time (`--off` to undo). The plugin starts off: no UPS means no widget, no error and no checking |
| "Something is crashing" watcher | ✅ | Failed units, restart storms, coredumps, as a desktop notification |
| RAM saver | ✅ | Turns off blur, see-through windows and the screen frame to use less memory. The installer asks (on the Your style screen), already picked on computers under 5.5 GB or without GPU drawing. `ujust ram-saver on`, `off` or `status` later; `off` keeps any change you made in DMS Settings meanwhile |
| Sleep and battery | ✅ | Closing the lid or pressing the power button locks the computer and puts it to sleep, plugged in or not. With an external screen connected, closing the lid does nothing. Left alone, the screen turns off, then locks, then the computer sleeps: after 3, 5 and 15 minutes on battery, 5, 10 and 30 plugged in. Apps that ask to keep the screen on (video players, browsers playing video, full-screen Steam games) keep it on. On battery DMS warns at 20% and 10% and turns on Power Saver at 20%; Balanced comes back when you plug in. At 2% the computer powers off cleanly. A desktop wakes from its keyboard or mouse. The login screen keeps its screen on until someone logs in or closes the lid. No hibernation. On the NVIDIA images the GPU keeps its memory through sleep. Details: MAINTAINING → Sleep and battery |
| Coredump size limits | ✅ | Stops a crashing app from thrashing the disk |
| zram, fstrim, journal size cap | 🎁 | Fedora / Bluefin defaults |
| Samba, network discovery (Avahi) | 🎁 | |
| Keyring that just works | 🔧 | It opens with your login password, and follows when you change the password (Security app, `ujust password`, `passwd`). If it ever opens with an older one, a notice at login offers the fix (Security → Saved passwords). Chromium browsers keep saved passwords and cookies in it on their own (Chrome and Chromium from Flathub checked). Signal and Slack from Flathub, and VS Code (`ujust install-vscode`), get the setting that keeps their own sign-ins there too; Signal then skips its plain-text warning. A setting you made yourself stays. With auto-login on an encrypted disk, the password you type at start-up opens it too, so you type one password, as on another desktop. 1Password (`ujust install-1password`) locks when the screen locks. Tested in the VM, including a real encrypted start-up with the TPM chip (2026-12-08); 1Password with a stand-in. Still to test: real hardware |
| Weekly antivirus scan (ClamAV) | ✅ | Daily signature updates, weekly low-priority scan of `/home`, desktop alert on a find |
| Logitech MX mouse/keyboard | ➕ | Optional extra: the user chooses OpenLogi or Solaar from a `ujust` menu. The command makes sure only one runs, since they conflict |

## Your settings are yours

Oni Blue sets things up nicely once, then never takes them back. Updates change the
system, not your choices.

| What | First setup | After that |
|---|---|---|
| App settings: Ghostty, DMS, Hyprland, title bars | Copied into your home folder when your account is made | Yours. Updates never touch them |
| Software updates | DMS checks at startup and tells you when an update is ready (accounts made from 2026-12-05). Its System packages line names the build you run, such as ONI BLUE DX 45.20261207.95, and so do the boot menu entries | DMS Settings → Software updates. Older accounts keep what they had and can turn both on there |
| Game controllers and VR headsets (Valve's `steam-devices` rules) | The person at the computer may use gamepads, VR headsets and virtual input (`/dev/uinput`), which Steam Input needs. Nothing leaves the computer | A system default: rules in `/etc/udev/rules.d` with the same name replace it |
| Screen off, lock and sleep | Locks before every sleep. On battery the screen turns off after 3 minutes idle, locks at 5 and the computer sleeps 10 minutes after the lock; plugged in: 5, 10, and sleep 20 minutes after the lock. The lock comes with no fade (`fadeToLockEnabled` off): DMS's fade can't finish on screens that are already off. DMS's own keys (`lockBeforeSuspend`, `batteryMonitorTimeout`, `batteryLockTimeout`, `batterySuspendTimeout` and the `ac…` ones), copied into your home once. Older accounts keep what they had: `ujust sleep-defaults` shows what differs, `ujust sleep-defaults apply` sets these | DMS Settings → Power & sleep. Your choice stays |
| Battery warnings and Power Saver | A warning at 20% and at 10%. Power Saver turns on at 20%, and Balanced comes back when you plug in (DMS keys `batteryNotifyLow`, `batteryAutoPowerSaver`, `acProfileName`, once) | DMS Settings → Battery |
| Battery at 2% | The computer powers off cleanly (`CriticalPowerAction=PowerOff` in `/etc/UPower/UPower.conf.d/50-oni-blue.conf`). UPower's own choice would be to sleep, and a laptop asleep at 2% can run flat | A later file there, such as `90-mine.conf`, wins |
| Lid and power button | Both sleep, plugged in or not. With an external screen connected, closing the lid does nothing. A system default in `/usr/lib/systemd/logind.conf.d/50-oni-blue-power.conf` | A file in `/etc/systemd/logind.conf.d/` wins, for example `HandlePowerKey=poweroff` |
| Hibernation | Off, in `/usr/lib/systemd/sleep.conf.d/50-oni-blue.conf`: Secure Boot blocks it, and Oni Blue has no swap on disk to hold memory | A file in `/etc/systemd/sleep.conf.d/` turns it back on, for a setup with swap on disk and Secure Boot off |
| A mouse wakes a desktop | USB mice can wake a desktop from sleep, like keyboards already do. Laptops stay as the kernel sets them (`/usr/lib/udev/rules.d/90-oni-blue-wake.rules`) | A rule with the same name in `/etc/udev/rules.d/` replaces it |
| Terminal logo (fastfetch) | On, unless you turned it off in the installer. The layout is `/etc/xdg/fastfetch/config.jsonc`, updated with the OS | `ujust fastfetch off` saves your choice in `~/.config/oni-blue/fastfetch-off`. Your own `~/.config/fastfetch/config.jsonc` wins over our layout |
| Title bars | Auto, with Oni Blue's picks for a few apps (a bar on Ghostty; none on DMS's windows, Wallpapers and Security, which draw their own maximize and close), in `/usr/share/oni-blue/hypr/hyprbars-defaults.txt`, updated with the OS | Your Show, Hide, All windows and button choices (Title bars tab, saved in `~/.config/hypr/hyprbars-*.txt`) load after ours and always win |
| Colors | DMS's own Material palette ("dms"), from the wallpaper | DMS Settings → Theme & Colors → Material palette (2021, 2025 or dms) |
| Browsers | GNOME Web only (no other browser is installed for you) | Add or remove others in Bazaar. Updates never put a removed one back |
| GNOME Web search suggestions | Off (seeded once into GNOME Web's own settings file, also for accounts made before it was a Flatpak). They would send what you type to DuckDuckGo | GNOME Web's Settings → Search, or `ujust privacy` shows it. Your choice always wins |
| Wi-Fi | The network you joined in the installer | DMS's network settings (forget it, or join others) |
| Default browser | Links go through the browser picker, which asks every time. It stays the default: when a browser makes itself the default (or one is picked in DMS Settings → Default apps), the picker takes links back, shows that browser first and says so in a notice (owner, 2026-11-30) | Picker settings (gear or `S`): turn off "Keep the picker as the default browser", and a default you pick in DMS Settings → Default apps stays; "Never ask" opens your default profile straight away. Or `ujust browser-picker off` |
| Window glass | Windows start see-through at 87% (DMS's own Window opacity setting, owner 2026-11-30). Oni Blue sets no opacity or blur in Hyprland, so DMS's settings always work (owner, 2026-11-29). One exception: games from Steam are always solid, and a full-screen one keeps the screen awake (2026-12-03) | DMS Settings → Hyprland → Window opacity, and Theme → Surfaces → Background blur. The bar's Window transparency button switches between solid and your opacity |
| Bar opacity | The Main Bar starts at 50% opacity in DMS's default bar color (DMS's own bar settings, owner 2026-12-02) | DMS Settings → Bar → Appearance → Opacity |
| Light or dark | Dark, or Light if you picked it on the installer's Your style screen (DMS's own setting, set once) | The Light or dark tile in quick settings, or DMS's Dark mode tile |
| Window buttons | Always on the right (owner, 2026-12-03: no left option). Apps that draw their own title bar (GTK, libadwaita, Firefox, Chrome and other Chromium browsers) follow: GNOME's `button-layout`, `appmenu:maximize,close` by default (system default, `90_oni-blue.gschema.override`). Qt and KDE apps get our title bar | DMS → Title bars → the buttons (this changes apps' own title bars too) |
| Top bar with a notch | Only if you picked "My screen has a notch" on the installer's Your style screen: DMS's own Spacer (400 px) fills the middle of the bar; the clock and weather move to the start of the left side, before the desktops, and the PC stats and music to the start of the right (owner, 2026-12-03). Written once to DMS's `settings.json`. It shows on every screen, external ones too | DMS Settings → Bar → Widgets: change the Spacer's width, remove it, or move widgets back |
| Quick settings and the bar | The owner's layout (2026-12-03), in DMS's own `controlCenterWidgets`, `controlCenterColumns` (7) and `barConfigs`, in your home once. Quick settings: Bluetooth, network, VPN and Do not disturb; one sound row (`oniAudio`) and Brightness; Window transparency, Light or dark and Keep awake; disk and running apps. DMS's audio output and input tiles aren't in it | DMS's quick settings Edit button, and DMS Settings → Bar → Widgets |
| Light or dark button | A tile in quick settings (`oniLightDark`, on for new accounts) | Click it, or DMS's Dark mode tile. Move or remove it with quick settings' Edit button |
| Privacy controls | In the bar instead of DMS's privacy indicator (`oniPrivacy`, on for new accounts). Microphones on and the camera on: nothing is muted or turned off for you | Click an icon to mute the microphones or turn the camera off; it stays as you left it. Which icons show: DMS Settings → Plugins → Privacy controls. Remove it, or bring DMS's indicator back, in DMS Settings → Bar → Widgets |
| Resize from any window edge | On, with a 24 px grab area (DMS's `hyprlandResizeOnBorder` and `hyprlandBorderGrabArea`) | DMS Settings → Hyprland |
| Sudo for DMS | When DMS needs admin rights (applying auto-login, the login screen), it uses sudo and doesn't ask "sudo or run0?": `DMS_PRIVESC=sudo` in `/etc/xdg/uwsm/env-hyprland` | `export DMS_PRIVESC=run0` in `~/.config/uwsm/env-hyprland`. Yours loads after ours |
| GTK apps and blur | When windows are see-through, GTK 4 apps get Hyprland's blur like every other window: `GDK_WAYLAND_DISABLE=ext_background_effect_manager_v1` in `/etc/xdg/uwsm/env-hyprland` (GTK 4.24 asked for no blur) | `export GDK_WAYLAND_DISABLE=` in `~/.config/uwsm/env-hyprland` gives GTK its own blur request back. Yours loads after ours |
| Hyprland look (gaps, animations) and notices (no update news or donation pop-ups) | Oni Blue defaults in `/usr/share/oni-blue/hypr` (no opacity or blur: those are DMS's) | Anything you set in DMS Settings or in `hyprland.lua` wins, because it loads after them |
| Touchpad and mouse scrolling | As you set them on the installer's Style screen (touchpad natural with Windows, Mac and GNOME; the mouse wheel natural with Mac), written once into DMS's `touchpadNaturalScroll` and `mouseNaturalScroll`. Without an installer pick: the usual direction for both. A two-finger click is a right-click (`touchpadClickMethod: clickfinger`) | DMS Settings → Mouse & touchpad. Updates never change it |
| Account picture | The one you picked in the installer (a random one starts picked), as AccountsService's icon for your account (`/var/lib/AccountsService/icons/<you>`), written once. Accounts made later have none | DMS Settings → Users & accounts. Updates never change it |
| Touchpad gestures | Mac-like: 3 fingers sideways, up and down; thumb and 3 fingers pinch. A touchscreen or tablet does the same: 3 or 4 fingers on the screen do what they do on the touchpad, whatever you pick. Our Gestures plugin is on for new accounts; older accounts keep the lines in `~/.config/hypr/dms/binds.lua` until they switch the plugin on | DMS Settings → Plugins → Gestures. Your own `hl.gesture` lines in `binds-user.lua` win |
| Screen scale | 1x on every screen (Hyprland would guess, often 1.5x on laptops) | Set a scale in DMS Settings → Displays and it wins: DMS saves its own rule after ours. Once you save Displays, DMS also adds its own rule for any other screen (scale auto), which replaces our 1x |
| Wallpapers: Super+Shift+W, random order, Any | `Super+Shift+W` picks the next wallpaper at random from this mode's folder, and the 15-minute rotation is random too (DMS's `wallpaperCyclingRandom`). Colorful ones that suit both modes go in Pictures → Wallpapers → Any, with a link in Dark and Light; a picture you add to Any gets its links too | DMS Settings → Wallpaper → Cycling (turn Random off), or DMS Settings → Keybinds. A link you delete from Dark or Light stays deleted |
| Tiling layout and Num Lock | Dwindle, with preserve split on, smart split off and new windows to the right; Num Lock on at login. Set in DMS's own settings, so DMS shows them | DMS Settings → Hyprland → Layout, and Keyboard → Num Lock at startup |
| Keyboard layout | The one you picked in the installer, in DMS's keyboard setting. The installer's keyboard menu follows the language you pick until you choose a layout yourself | DMS Settings → Keyboard |
| System language | The language you picked in the installer becomes the system's (`/etc/locale.conf`, for example `de_DE.UTF-8`; the keyboard picks the region, so German with a Swiss keyboard is `de_CH`). DMS, our apps and the welcome guide follow it | DMS Settings → Language for the desktop, or `localectl set-locale` for the system |
| Fonts | Atkinson Hyperlegible Next (text), Atkinson Hyperlegible Mono (code, terminal), IBM Plex Sans Light (display), in DMS's `settings.json`, set once. GTK apps and anything that asks for sans-serif or monospace get the same two (system defaults: `90_oni-blue.gschema.override`, `/usr/share/fontconfig/conf.avail/52-oni-blue-fonts.conf`). Ghostty's `font-family` in its skel config | DMS Settings → Theme → Fonts, GNOME Tweaks or `gsettings`, `~/.config/fontconfig/fonts.conf`, Ghostty's config: yours wins |
| Kernel free-memory reserve | 16 MB (`vm.min_free_kbytes`, `/usr/lib/sysctl.d/60-oni-blue-memory.conf`); the kernel picked 66 MB | A file in `/etc/sysctl.d/` wins |
| Icons | Papirus: DMS's per-mode icon themes (`iconThemePerMode`, `iconThemeDark` `Papirus-Dark`, `iconThemeLight` `Papirus-Light`) in skel `settings.json`, set once. At the first login DMS applies them once to GTK, Qt and the portal (`gtk-first-apply` sets `iconThemePerMode` to its own value through DMS's IPC; DMS applies only on a change). GTK's default `icon-theme` is `Papirus-Dark` (`90_oni-blue.gschema.override`), for the GNOME session and apps that start before DMS. Qt apps follow GTK's icons: `QT_QPA_PLATFORMTHEME=gtk3` in `/etc/xdg/uwsm/env-hyprland`, as DMS's own setup does | DMS Settings → Theme → Icon theme (one for both modes, or one per mode): yours wins |
| Cursor | Bibata is the system default (`cursor-theme`), so DMS's "System Default" means Bibata | DMS Settings → Cursor, or GNOME's settings: yours wins |
| GTK 3 apps (virt-manager and others) | They draw dark in dark mode and light in light mode, in the DMS colors: `gtk-theme` starts as `adw-gtk3-dark` (system default in `/usr/share/glib-2.0/schemas/90_oni-blue.gschema.override`). A new account's first login presses DMS's "Apply GTK colors" once for you (`oni-gtk-first-apply.service`), and from then on DMS switches the theme with the mode. Accounts made before this have no change: press the button yourself | Switch Dark mode in DMS or the bar's Light or dark button. Pick your own GTK theme (for example in Tweaks or `gsettings set org.gnome.desktop.interface gtk-theme ...`) and DMS leaves it alone. DMS Settings → Wallpaper & colors → App theming: "Apply GTK colors", and the GTK switch under the templates turns the recoloring off |
| Window corners | Squircle corners (`rounding_power` 4); how round they are is DMS's | DMS Settings → Theme (corner radius). For the shape, set `decoration.rounding_power` in `hyprland.lua` |
| Default apps (images, video, text, archives, folders) | Under Hyprland, images open in Loupe, video and music in Celluloid, text in Text Editor, archives in File Roller, folders in Files, PDFs in PDF Viewer, Word, spreadsheet and presentation files (docx, xlsx, pptx and the OpenDocument ones) in File Roller until an office app ships, and Ghostty is the terminal (`/usr/share/applications/hyprland-mimeapps.list`, `~/.config/xdg-terminals.list`). Web pages go to the browser. The welcome guide shows what your computer really uses | DMS Settings → Default apps, or right-click → Open with → "Always use": yours wins |
| Mail and Maps links | None picked: a click on a mail or map link asks which website gets it (Gmail, Outlook / OpenStreetMap), says what goes there, and opens nothing on Cancel. The sites are not apps in the launcher (owner, 2026-12-03) | A mail or maps app you install shows in DMS Settings → Default apps → Mail and Maps: your pick wins (`~/.config/mimeapps.list`) |
| Open and save dialogs | Dux Files, DMS's file manager, shows every app's open and save dialog (`/etc/xdg/xdg-desktop-portal/hyprland-portals.conf`). It floats in the middle of the screen (Hyprland rule `oni-file-dialogs`) | `ujust file-dialogs gtk` for GTK's dialog, `ujust file-dialogs dux` back. It writes `~/.config/xdg-desktop-portal/hyprland-portals.conf`, which wins. A DMS window rule of yours wins over the floating |
| RAM saver | Asked in the installer: picked when the computer has under 5.5 GB or no GPU drawing; on, it writes DMS's blur, frame and window opacity once | `ujust ram-saver on` or `off`, or the same settings in DMS Settings |
| Wisp (shortcut feedback) | On, at the top, apps only | DMS Settings → Plugins → Wisp. Turning it off sticks |
| Gestures plugin | On, with the Mac-like gestures above; three-finger drag off | DMS Settings → Plugins → Gestures. Off means Oni Blue's defaults |
| Your Style (keys, gestures, scrolling like Windows, Mac or GNOME) | Nothing applied: Oni Blue's defaults. A style you pick in the installer is applied once, at the first login, then never again. The app is on for new accounts (`oniPresets`) | The Your Style app, any time. A shortcut you set yourself in DMS Settings → Keybinds is never changed by a preset, and **Back to Oni Blue's defaults** removes only what the app set. DMS Settings still changes every key, gesture and scroll direction one by one |
| Use ⌘ in apps, like a Mac (Mac keys) | Off. Only the Your Style app turns it on (after Save), and only with Mac keys | The switch in the Your Style app. The ⌘ keys are ordinary DMS keybinds: change or remove each one in DMS Settings → Keybinds, and the app never puts it back |
| Put ⌘ next to the space bar (Mac keys) | Off. Only the Your Style app turns it on (after Save) | The switch in the Your Style app, or DMS Settings → Keyboard → XKB options (`altwin:swap_alt_win`). The app removes only that option, and only when you leave Mac keys or switch it off |
| Magnifier (zoom) | Normal size | The zoom keys of a style. It is never saved: a reload or a new login is back to normal |
| Newer presets from GitHub | Nothing downloaded. The shipped list is used | **Check for newer presets** in the Your Style app downloads one file, only when you press it. GitHub sees your internet address, as any website does |
| Launcher | New accounts: Oni Blue's launcher on, its button in the dock instead of DMS's Applications button (DMS's own dock switch), the launcher keys call `oni-launcher`, apps A–Z (DMS's `sortAppsAlphabetically`). Web search off. Accounts made before it keep DMS's launcher | DMS Settings → Plugins → Oni Launcher, and DMS Settings → Dock. `ujust launcher oni` or `dms` switches the plugin, the dock button and the four launcher keys; a key you changed stays yours |
| Web apps in the launcher | On for new accounts: labeled by profile. The second line says browser and profile; the profile goes in the name only when an app is in more than one profile. Every profile shows | DMS Settings → Plugins → Web apps. A name you set or a web app you show again stays yours. "As the browser made them", "Put everything back" or switching the plugin off removes only what it set |
| Oni Color Picker, Emoji | On. Color: HEX, card at the top for 6 s, 12 recent colors. Emoji: `:` trigger, type and copy | DMS Settings → Plugins. Recent colors and emoji are kept in `~/.local/state/dms/plugins/` |
| Oni UPS (battery backup plugin) | Off, so nothing checks for a UPS every 30 s. All notes on, low at 30% once it's on. `oni-setup-ups` turns it on when you set up a UPS | `oni-setup-ups` (or the notice when a UPS is plugged in), or DMS Settings → Plugins → Battery backup. `oni-setup-ups --off` turns it off again |
| DMS screen frame and background blur | Frame on, connected style (owner, 2026-11-30; it was off from 2026-11-29). Background blur on: the bar and DMS's panels are frosted glass (owner, 2026-11-29) | DMS Settings → Bar → Frame, and Interface style → Background blur |
| Digital wellbeing (screen time) | Off: DMS keeps no log of which apps you use (it would write one every minute) | DMS Settings → Digital wellbeing: turn it on and it stays on |
| Night light | On (DMS's night mode, its own temperatures). It follows the sun where you are when setup knows the place: the city you typed, or "Find my city once" (the place setup found). Setup writes DMS's latitude and longitude; sunset is worked out on this computer, nothing more is sent. Offline, no weather, or no answer: 6 p.m. to 6 a.m. (DMS's time mode). Accounts made later get the time mode | DMS Settings → Displays → Gamma control (Night mode, Automatic control, Time or Location). Updates never change it |
| Brightness slider | Next to the sound row in quick settings | DMS's quick settings Edit button: move or remove it |
| Weather location | You choose on the installer's Privacy screen: "Find my city once", a city you type, or no weather. "Find my city once" starts picked, but nothing is sent until you press **Find my city now**: then setup asks BeaconDB once where you are (from nearby Wi-Fi and your internet address) and OpenStreetMap for the city's name, and shows it with a Change button. Install without pressing it and the weather starts off; there's no default city. Nothing follows you afterwards: GeoClue's helper (its agent) stays off, so GeoClue tells no app where you are. Accounts made later start with no place set, so the bar shows "--" until you pick one. The forecast comes from Open-Meteo, a place name from OpenStreetMap | DMS Settings → Weather (Auto location, or type a city; or turn weather off). `ujust location on` or `off` starts or stops GeoClue's helper |
| Wallpapers | Oni Blue's own and the extras you kept in the installer, in Pictures → Wallpapers (Dark and Light). The desktop rotates through them every 15 minutes | Delete or add pictures there, or pick another wallpaper or folder in DMS Settings → Wallpaper. Updates never add or bring back wallpapers |
| Wallpaper groups | The installer's styles (Anime, Pixel Oni, Oni Blue…) become your first groups in the Wallpapers app, in `Pictures/Wallpapers/.groups.json` | Rename, pause or remove them in the Wallpapers app, and put a picture in more than one. Updates never write that file |
| Sharing: install count, Homebrew analytics, Wi-Fi sign-in check | Off, unless you switched one on on the installer's Privacy screen. Homebrew's switch is set once, when it first unpacks | `ujust countme on`, `brew analytics on` and `ujust connectivity-check on` (each also takes `off`). `ujust privacy` lists them. Updates keep your choice |
| Firewall | Ports 1025-65535 open to your network, as on Fedora Workstation; port 22 (ssh) and other ports below 1025 closed. Rules in `/usr/share/oni-blue/firewall/`, updated with the OS | Security → Firewall's rules and `ujust firewall open 22/tcp` (or any port, `close` too) write `/etc/oni-blue/firewall-rules.json`; your own nft rules go in `/etc/oni-blue/firewall.d/`. Updates never touch either. `ujust firewall use-firewalld` switches to Fedora's firewalld; updates keep that too. The app's Turn off stays off until you turn it on |
| DMS Settings → Plugins list | Shows every plugin, on or off (DMS's list filter set to All in its `~/.cache/dms/cache.json`, owner 2026-11-30). DMS's own default shows only plugins that are on, so a plugin you switched off seemed to vanish | The Filter menu on that page. Your pick stays |
| DMS plugin browser | Off: only Oni Blue's plugins | `ujust dms-plugins on` (writes `/etc/dms/cli-policy.json`, which wins over ours) |
| Login screen look | Oni Blue's: a new account's wallpaper, colors and settings (`/usr/lib/tmpfiles.d/oni-blue-greeter.conf`), updated with the OS. Keyboard layout from the installer, written once to `/etc/greetd/dms-hypr.lua`. It opens on the account made in the installer (`lastSuccessfulUser` in the greeter's `memory.json`, written once), then on whoever logged in last | DMS Settings → Greeter, or `dms-greeter sync`: copies your account's look to the login screen and wins. It adds you to the `greeter` group and lets the login screen read your DMS settings files, so it's your choice, never automatic. Edit `/etc/greetd/dms-hypr.lua` as root for another layout; it's never rewritten |
| PIN login | On for an encrypted disk with the installer's starting choice (password at start-up, PIN at the login screen); off otherwise (a PIN only you typed; its hash is in `/var/lib/oni-blue/pin`, root only) | Security → PIN or `ujust pin`: on, change, how long, off. Updates never change it |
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
| Apps with no tray icon in the DMS tray | Flatpak apps are allowed to show tray icons (blocked by Flatpak by default), Signal's tray icon is switched on, the tray libraries are in the image, and old X11 apps (Wine, Java) show theirs through KDE's xembedsniproxy. Apps that start at login (1Password, Discord) wait until the tray is up, so their icon shows |

## Left out (machine-specific)

AMD-only tweaks, USB speaker preference, ultrawide layout rule,
Bluetooth driver patch, VHDX/BitLocker tools, Steam (Bazzite territory, or install via Bazaar).
These can live in a personal layer on top later.
