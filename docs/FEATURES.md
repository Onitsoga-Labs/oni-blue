# Oni Blue: pre-configured features

What ships ready on first boot. Drawn from the current Onitsoga Labs NixOS setup:
what worked, what was painful, and what Bluefin-DX + DMS already solve.

Legend: ✅ carry over · 🔧 carry over, but fixed · 🎁 already in Bluefin-DX / DMS · ❌ leave out

## Look and feel

| Feature | Plan | Notes |
|---|---|---|
| Oni Blue logo everywhere Fedora's was | 🔧 | About page, menus, login screen, boot splash and the app launcher at the left end of the DMS dock (the full mark as a white knockout, which DMS tints in your theme's main color; change the color or logo in DMS Settings → Dock). Rendered from `branding/logo` at build time, using the file `branding/BRAND.md` picks for each place |
| Bibata-Modern-Classic cursor, size 24 | ✅ | Set once, in every place that needs it (GTK, Hyprland, XCursor) |
| Frosted glass windows (blur, slight transparency) | ✅ | On by default, terminals included. The Window transparency button in the bar switches between Frosted and Solid (the bar keeps its glass). Known gap: GTK 4.24 apps (Celluloid, Text Editor, GNOME apps) tell Hyprland 0.57 "no blur", so in Frosted they are see-through without the blur. Ghostty asks for blur itself (`background-blur = true`), and Qt and Chromium apps are not affected |
| Smooth slide animations | ✅ | |
| Material You colors from wallpaper | 🎁 | DMS built-in |
| Inter UI font, Nerd Font for terminals | 🔧 | Install the font the terminal actually asks for |
| Wallpaper picker and 15-min rotation | ✅ | Seven Oni Blue wallpapers, each in a light and a dark version (built by `branding/wallpapers/build_wallpapers.py`). `/usr/share/backgrounds/oni-blue/` has `dark/`, `light/` and `all/` (both modes). The installer adds 53 more in seven styles (anime, cinematic, cosmic, painterly, photo, pixel Oni, pixel vivid) on its own Wallpapers screen. All start picked; leave out the dark or light ones, a style, or single pictures. The kept ones go in your Pictures → Wallpapers (Dark and Light, by how bright they are). That folder is yours: delete or add pictures, and updates never add or bring back any. WebP works (qt6-qtimageformats). DMS uses a separate wallpaper per mode and rotates within that mode's folder every 15 minutes. Default: procession. GNOME, and accounts made later, use the same set from the system |
| Title bars on windows (hyprbars) | ✅ | Auto per window, with On/Off per app (see below) |
| Lock screen | 🔧 | Use the DMS lock only; the old setup fought hyprlock vs DMS |
| Dark mode | 🎁 | |
| No "recent files" tracking | ✅ | Privacy default |
| Nothing shared unless you say so | ✅ | Privacy default. The installer has a Privacy screen: the weather (your location, a city, or none; no default) and three switches, all off: Fedora's weekly install count (countme), Homebrew's analytics, and NetworkManager's Wi-Fi sign-in check (asks fedoraproject.org every 5 minutes). `ujust privacy` shows what's on and how to change it |

### Title bars: Auto, On or Off

- **Auto (the default for every app):** our hyprbars build checks how each window asks
  to be decorated. A window that asks the desktop for a title bar gets one. One that draws
  its own, or never asks (GTK, libadwaita, Chromium, Electron), gets none, so there's
  never a double bar. It decides per window, not per app: Helium's main window draws its
  own bar, but its profile picker doesn't, so the picker gets ours. X11 apps keep a bar.
- **On / Off per app** in DMS → Title bars tab. This always wins over Auto. Ghostty ships
  as On (it draws no bar of its own); change it there like any other app.
- **Style:** 30 px bar, Inter 14, title on the left, opaque dark gray (no blur seam
  flicker). Buttons on the right are small round dots: close in coral, maximize in Onibi
  blue (fullscreen cream, float amber if you add them). Their glyphs (× + ↗ •) show when
  the cursor comes near, and on windows you're not using the dots turn gray.
- **Buttons feel like buttons:** a dot lights up under the cursor, presses in (darker,
  a bit smaller) while you hold it, and acts when you let go, but only if you're still on
  it, so you can drag off to cancel. Touch acts at once.
- **Source:** built from `hyprland-plugins` for the exact Hyprland in the image, with two
  small Oni Blue patches (`build_files/build-hyprbars.sh`): Auto bars, and the button
  feedback. Colors and glyphs are in `/usr/share/oni-blue/hypr/general.lua`.
  No `hyprpm` builds on the user's machine.

## Keybindings

**Goal: a Windows user sits down and the keys just work.** `Super` is the Windows key.
Where Windows has a standard shortcut, we use it. Where Windows has none, we use the
Onitsoga Labs defaults. A cheatsheet is one key away (`Super+/`, DMS built-in). It reads the
live config, so it shows the shipped shortcuts and any you changed. In Hyprland the launcher's
**Help** opens it; the GNOME session keeps GNOME's usual Help.

**Editable in DMS Settings → Keybinds.** The defaults below ship as DMS's own binds file,
so the built-in keybind editor owns them and users can change any of them without
touching config files. This requires Hyprland's Lua config (the editor is read-only
with the old `.conf` format), so Oni Blue ships a Lua config.

**Same as Windows**

| Keys | Action |
|---|---|
| `Super` (tap) | Launcher (like the Start menu) |
| `Super+E` | Files |
| `Super+L` | Lock |
| `Super+D` / `Super+M` | Show desktop |
| `Super+V` | Clipboard history |
| `Super+.` | Emoji: search by name or everyday word ("lol", "+1", "jp"), recent and most-used first, your skin tone. Enter types it and copies it (like Windows `Win+.`) |
| `Super+I` | Settings |
| `Super+A` | Quick settings (DMS control center) |
| `Super+N` | Notifications |
| `Super+R` | Run a command (launcher) |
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
| `Super+,` | Settings (same as `Super+I`) |
| 3-finger swipe sideways | Switch desktop (`Super+Tab` for the overview) |

**Changes from the NixOS setup, to match Windows:** clipboard moves to `Super+V`
(split toggle moves to `Super+J`), lock moves to `Super+L`, `Super+arrows` now snap
windows (desktops move to `Super+Ctrl+arrows`), and `Super+M` shows the desktop
(processes stay on `Ctrl+Shift+Esc`). All of it can be changed back in DMS Settings.

**Quit protection** (carried over from NixOS): a frosted-glass "Quit?" dialog in your
wallpaper colors guards the apps in `/etc/oni-blue/quit-protect.list` (Ghostty, kitty,
Ptyxis). Everything else closes at once. The window is picked when you press the key,
so changing focus never closes the wrong one. To protect other apps, copy the list to
`~/.config/oni-blue/quit-protect.list` and add their window class.

## Apps

| Area | Ships with | Source |
|---|---|---|
| AI | **Your pick** from the AI tools menu (see below). None preinstalled | Homebrew / Flathub |
| Editors | VS Code 🎁 | Bluefin-DX |
| Terminals | **Ghostty (default)** with fish, colors from DMS (follow the wallpaper), a solid background frosted like every other window, JetBrainsMono Nerd Font 13, a comet cursor trail, and the starship prompt from the NixOS setup (time, folder and git pills with icons; old prompts shrink to the arrow). Kitty also installed | Default config in `system_files/etc/skel/.config/ghostty/config` |
| Shell | **fish** inside the terminal (Ghostty and kitty); bash stays the login shell so AI tools and scripts keep working. Starship prompt, zoxide (`cd`), fzf, eza (`ls`, `ll`, `lt`), bat (`cat`), micro as the editor. `grep` and `find` stay the real ones so copied commands work | `/usr/share/fish/vendor_conf.d/oni-blue.fish` (updates with the OS); your own in `~/.config/fish/config.fish` |
| Browsers | **Helium (default)**: privacy-first Chromium, built-in ad blocker, near-daily releases, installs Chrome Web Store extensions | Homebrew (`helium-browser`), **not** baked into the image, so it updates live with no computer restart. "Reopen to finish" notification after an update |
| Dev | Docker, Podman, devcontainers, VMs 🎁, gh, lazygit, direnv | Bluefin-DX / Homebrew |
| Task manager | DMS system monitor | Built into DMS |
| Disk usage | Disk Usage Analyzer 🎁, **QDirStat** | Flatpak |
| Calculator | Calculator 🎁 | Flatpak |
| Gaming | **Steam**, preinstalled with controller support | Flatpak |
| Disks | GNOME Disks 🎁 | |
| Files | **Dux Files** (DMS's file manager: tabs, split panes, opens zip/7z/rar itself). Nautilus 🎁 stays for the GNOME session. No Dolphin | RPM from the Dux COPR |
| Video | **Celluloid** (default player), Showtime 🎁 | Flatpak |
| Images, text, calculator | Loupe 🎁, Text Editor 🎁, Calculator 🎁 | Flatpak |
| Archives | File Roller 🎁, 7-Zip 🎁, unar (opens RAR) | Flatpak / RPM |
| Passwords | **KeePassXC**. Helium is already linked for the KeePassXC-Browser extension: add the extension, then turn on Browser Integration in KeePassXC | RPM (a Flatpak can't talk to the browser extension) |
| USB writer | Impression 🎁 (Linux ISOs). Ventoy via `ujust` for Windows ISOs | Flatpak / ujust |
| Stores | Bazaar 🎁, Gear Lever, Flatseal 🎁, Warehouse 🎁 | Flatpak |
| Display settings | DMS built in (monitor layout, scaling, profiles) | No separate app |
| Network | Tailscale is an add-on, not in the image (below) | `ujust` |

🎁 = already ships with Bluefin-DX, nothing to add.

### Optional apps

Steam, the creative suite, Obsidian and VM tools are one click away in **Bazaar** (the
app store), or one command with `ujust` (below). Nothing pops up at first login.

### One-command extras (`ujust`)

| Command | Installs |
|---|---|
| `ujust install-ai-tools` | AI tools menu (below) |
| `ujust install-creative` | Creative suite: GIMP, Krita, Inkscape, Blender, Darktable, Kdenlive, Audacity, OBS |
| `ujust install-ventoy` | Ventoy, the most reliable way to make Windows install USBs |
| `ujust install-mx-tools` | Choose OpenLogi or Solaar for Logitech MX devices |
| `ujust setup-android` | Android apps menu (below) |
| `ujust install-claude-desktop` | Claude Desktop (Chat, Cowork, Claude Code) from Anthropic's signed repository, x86 and ARM. Checks Anthropic's signature and hashes like apt does, installs into your home folder and updates daily with no restart. Anthropic officially supports Debian and Ubuntu; on Oni Blue it's community-supported. `--remove` undoes it |
| `ujust install-tailscale` | Tailscale plus Trayscale (the Tailscale app, from Flathub, also in Bazaar). Tailscale runs from Tailscale's own official image and updates daily on its own, never with the OS and never needing a restart. Nothing is layered onto the system. `--remove` undoes it. (DMS Tailscale widget: planned) |

Everything else (Obsidian, Signal...) is one click away in Bazaar instead of baked in.
Keeps the image lean.

### Android apps

Android apps run in **Waydroid**: a real Android in a sealed-off container, with each
app in its own window next to your Linux apps. Waydroid is in the image but off; it only
uses resources while an Android app is open. `ujust setup-android` asks,
and `oni-android setup nogoogle|google` does the same from a terminal:

| Choice | What you get |
|---|---|
| **None** (default) | Nothing installed |
| **No Google** (recommended) | **Aurora Store** (Play Store apps, no Google account needed), F-Droid, and double-click any `.apk` to install it |
| **Google Play** | The real Play Store. The menu downloads it from Waydroid's own servers, then opens Google's official device-registration page with your device ID already copied |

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

A checklist: pick any number, or none. Shown on first login (welcome screen) and
anytime with `ujust install-ai-tools`. Everything installs per user and **stays on the
latest version automatically** (Bluefin's updater upgrades Homebrew and Flatpaks).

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
| Window transparency toggle | DMS plugin | Frosted / Solid |
| Window title bars | DMS plugin | Auto by default (see Title bars above), On/Off per app |
| Wisp: shortcut feedback | DMS plugin (system, in `/etc/xdg/quickshell/dms-plugins/wisp`) | Press a shortcut that opens an app (`Super+B`, `Super+T`, `Super+E`) and a small glowing pill shows "Opening …" with the keys you pressed, above every window. It turns into a check when the window appears, says "Still starting…" if the app is slow, and never takes clicks or keys. The name: *onibi* is the Japanese will-o'-the-wisp. **Settings** (DMS Settings → Plugins → Wisp): apps only or every shortcut, top / center / bottom, size, show keys, the check, and how long to wait. How it works: `/usr/share/oni-blue/hypr/general.lua` has each exec shortcut write one line to `$XDG_RUNTIME_DIR/oni-wisp` before it runs; DMS itself is not changed. On for new accounts; on an older account, switch it on in the plugin list |
| Browser profile picker (`Super+B`, and every link you click) | **Standalone Quickshell app**, separate from DMS | **Works with any browser.** Finds every installed browser (native or Flatpak) and its profiles: Chromium family (Helium, Thorium, Chrome, Brave, Chromium, Edge, Vivaldi) and Firefox family (Firefox, LibreWolf, Zen). A card per profile with its own name, color and photo, New window or Open link, Private, and that profile's web apps with their real icons. Each browser shows in its brand color. Asks only when there's a choice; `R` remembers a site's profile. Colors follow DMS. **Settings** (the gear, or `S`): when links ask, a default profile, hide or reorder browsers and profiles, show or hide web apps, the private button, hints and the link's source, glass level, roomy or compact cards, and remembered sites you can forget. Saved in `~/.config/oni-blue/browser-picker.json`. `ujust browser-picker off` makes links open straight in Helium. Still to come: making web apps from the picker |
| DMS settings | Shipped defaults | Copied from the NixOS setup: wallpaper-based colors, spotlight launcher, animation speed, dock. The screen frame and DMS's own background blur start off (about 65 MB less RAM); windows stay frosted |
| Oni Color Picker (`Super+Shift+C`) | DMS plugin (system) | Pick any color on screen. A card shows it with its nearest name and copies it (HEX by default; RGB, HSL, OKLCH, HSV, CMYK and Hyprland's own format too). Recent colors, shades, readability on white and black, and a typed-in color box in the bar popout. Settings: DMS → Plugins → Oni Color Picker. Inspired by bernardopg's Color Picker |
| Oni Emoji (`Super+.`) | DMS plugin (system, launcher) | Search by name or everyday word, recent and most-used first, your skin tone, categories. Enter types it and copies it, or copy only |
| Oni UPS | DMS plugin (system, bar widget) | Battery-backup status, hidden until a UPS answers. Calm notes when power goes out and comes back, a popout with charge, time left, load and a 24-hour graph. Grew from acmagn's DMS UPS Monitor |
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

Firefox-family browsers can't make installable web apps on Linux. The browser picker
can make one for any site using an installed Chromium-family browser.

## System

| Feature | Plan | Notes |
|---|---|---|
| Shell tools: starship, zoxide, fzf, eza, bat, ripgrep, fd | 🔧 | Same tools and aliases (`ls`→eza, `cat`→bat...), now in fish. fish has autosuggestions and highlighting built in, so no zsh plugins |
| Firewall with "allow on my LAN only" dev-ports tool | 🔧 | Port the GUI to firewalld on Fedora |
| Disk health alerts (SMART) | ✅ | Generic, not tied to one drive |
| UPS (battery backup) support | ✅ | NUT installed by default. Plug in a USB UPS and a notice asks once: "Set up" finds it, turns on safe shutdown at low battery, and shows it in the bar. Run `oni-setup-ups` any time (`--off` to undo). No UPS means no widget and no error |
| "Something is crashing" watcher | ✅ | Failed units, restart storms, coredumps, as a desktop notification |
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
| App settings: Ghostty, kitty, DMS, Hyprland, title bars | Copied into your home folder when your account is made | Yours. Updates never touch them |
| Colors | DMS's own Material palette ("dms"), from the wallpaper | DMS Settings → Theme & Colors → Material palette (2021, 2025 or dms) |
| Helium | A new profile ("Personal") starts in Compact layout with GTK colors (they follow your wallpaper), and doesn't nag to be the default browser (the browser picker is, on purpose) | Change the layout or theme in Helium; updates leave it alone |
| Default browser | Links go through the browser picker, which asks every time and puts itself back if a browser makes itself the default | Picker settings (gear or `S`): "Never ask" opens your default profile straight away; turn off "Keep the picker as the default browser" to let another browser take over |
| Window glass | Frosted, terminals included | The DMS button remembers your choice |
| Hyprland look (blur, opacity, gaps) and notices (no update news or donation pop-ups) | Oni Blue defaults in `/usr/share/oni-blue/hypr` | Anything you set in DMS Settings or in `hyprland.lua` wins, because it loads after them |
| Screen scale | 1x on every screen (Hyprland would guess, often 1.5x on laptops) | Set a scale in DMS Settings → Displays and it wins: DMS saves its own rule after ours |
| Default apps (images, video, text, archives, folders) | Under Hyprland, images open in Loupe, video and music in Celluloid, text in Text Editor, archives in File Roller, folders in Files (`/usr/share/applications/hyprland-mimeapps.list`). PDFs and web pages go to the browser | Right-click → Open with → "Always use", or `~/.config/mimeapps.list`: yours wins |
| Wisp (shortcut feedback) | On, at the top, apps only | DMS Settings → Plugins → Wisp. Turning it off sticks |
| Oni Color Picker, Emoji, UPS | On. Color: HEX, card at the top for 6 s, 12 recent colors. Emoji: `:` trigger, type and copy. UPS: all notes on, low at 30% | DMS Settings → Plugins. Recent colors and emoji are kept in `~/.local/state/dms/plugins/` |
| DMS screen frame and background blur | Off: a plain top bar and solid DMS panels, about 65 MB less RAM. Windows are still frosted (that is Hyprland's blur) | DMS Settings → Bar → Frame, and Interface style → Background blur |
| Digital wellbeing (screen time) | Off: DMS keeps no log of which apps you use (it would write one every minute) | DMS Settings → Digital wellbeing: turn it on and it stays on |
| Weather location | You choose on the installer's Privacy screen: your location (GeoClue finds you from nearby Wi-Fi or your internet address, at BeaconDB; if it can't, DMS asks ip-api.com by your internet address), a city you type, or no weather. Nothing is on by itself, and there's no default city. GeoClue's helper (its agent) starts at login only if you chose your location; without it GeoClue tells no app where you are. Accounts made later start with no place set, so the bar shows "--" until you pick one. The forecast comes from Open-Meteo, a place name from OpenStreetMap | DMS Settings → Weather (Auto location, or type a city; or turn weather off). `ujust location on` or `off` starts or stops GeoClue's helper |
| Wallpapers | The ones you kept in the installer, in Pictures → Wallpapers (Dark and Light). The desktop rotates through them every 15 minutes | Delete or add pictures there, or pick another wallpaper or folder in DMS Settings → Wallpaper. Updates never add or bring back wallpapers |
| Sharing: install count, Homebrew analytics, Wi-Fi sign-in check | Off, unless you switched one on on the installer's Privacy screen. Homebrew's switch is set once, when it first unpacks | `ujust countme on`, `brew analytics on` and `ujust connectivity-check on` (each also takes `off`). `ujust privacy` lists them. Updates keep your choice |
| DMS plugin browser | Off: only Oni Blue's plugins | `ujust dms-plugins on` (writes `/etc/dms/cli-policy.json`, which wins over ours) |
| Boot menu | Hidden on a normal start (Shift or Esc shows it); shown for 10 s after a start that didn't finish, in the Oni Blue look. Copied to `/boot/grub2/oni-blue` when you install | Edit or delete `/boot/grub2/oni-blue/menu.cfg`; updates never rewrite it |
| Start-up screen | After you log in, the Oni Blue mark turns with "Starting your desktop" until the bar and wallpaper are up (it only appears if that takes more than about half a second). Remembers your first login in `~/.local/state/oni-blue/desktop-started` | `systemctl --user mask oni-startup-screen.service` turns it off; updates leave that alone |
| Prompt (starship) and shell aliases (fish) | The Oni Blue prompt and aliases, kept current by updates | Make `~/.config/starship.toml` or add to `~/.config/fish/config.fish`, and yours wins |

The one trade-off: when we improve a default you already have a copy of (for example
the Ghostty config), your copy doesn't change. You can compare it with the new one in
`/etc/skel/`.

## Pain points we fix by design

| Old pain | Why it goes away |
|---|---|
| Polkit agent crash loops, unreliable password prompts | DMS provides the single polkit agent; nothing else ships one |
| Portals starting too early, file picker crashes | Standard Fedora portal setup under the uwsm session |
| Browser cookies lost (keyring) | Standard GNOME keyring + PAM from Bluefin |
| Nautilus taking 15-27 s to open (bloated `XDG_DATA_DIRS`) | NixOS-specific; doesn't happen on Fedora |
| PWA / Flatpak path fixers | NixOS-specific; not needed |
| hyprbars reload races | Optional and off by default |
| hyprlock vs DMS lock | DMS lock only |
| Missing terminal font | Font installed in the image |
| Apps with no tray icon in the DMS tray | Flatpak apps are allowed to show tray icons (blocked by Flatpak by default), Signal's tray icon is switched on, the tray libraries are in the image, and the GNOME fallback session shows tray icons too |

## Left out (machine-specific)

AMD-only tweaks, USB speaker preference, ultrawide layout rule,
Bluetooth driver patch, VHDX/BitLocker tools, Steam (Bazzite territory, or install via Bazaar).
These can live in a personal layer on top later.
