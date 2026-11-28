# Oni Blue: pre-configured features

What ships ready on first boot. Drawn from the current Onitsoga Labs NixOS setup:
what worked, what was painful, and what Bluefin-DX + DMS already solve.

Legend: ✅ carry over · 🔧 carry over, but fixed · 🎁 already in Bluefin-DX / DMS · ❌ leave out

## Look and feel

| Feature | Plan | Notes |
|---|---|---|
| Bibata-Modern-Classic cursor, size 24 | ✅ | Set once, in every place that needs it (GTK, Hyprland, XCursor) |
| Frosted glass windows (blur, slight transparency) | ✅ | Plus the one-key frosted/solid toggle |
| Smooth slide animations | ✅ | |
| Material You colors from wallpaper | 🎁 | DMS built-in |
| Inter UI font, Nerd Font for terminals | 🔧 | Install the font the terminal actually asks for |
| Wallpaper picker and 15-min rotation | ✅ | With seven Oni Blue wallpapers, each in a light and a dark version (`/usr/share/backgrounds/oni-blue/`, built by `branding/wallpapers/build_wallpapers.py`) |
| Title bars on windows (hyprbars) | 🔧 | Same smart policy as now (see below), minus the reload hacks |
| Lock screen | 🔧 | Use the DMS lock only; the old setup fought hyprlock vs DMS |
| Dark mode | 🎁 | |
| No "recent files" tracking | ✅ | Privacy default |

### Title bars: smart, not on/off

Matches the current NixOS setup:

- **On** for apps that have no title bar of their own (terminals, Signal, Volume Control...),
  so every window can be grabbed, maximized and closed with the mouse, like on Windows.
- **Off** for apps that already draw their own title bar, so there's never a double bar:
  browsers, editors (Cursor, VS Code, Antigravity, Zed), GNOME/libadwaita apps (Files,
  Calculator, Mission Center, Bazaar, Disk Usage...), Electron apps (Obsidian, Claude),
  Steam, OBS, virt-manager, Trayscale, Celluloid, QDirStat, KDE apps and DMS's own windows.
- **Per-app override** in DMS → Title bars tab (the existing plugin): force any app on or off.
- **Style:** 30 px bar, Inter 14, title on the left, close and maximize buttons on the
  right, opaque (no blur seam flicker). Bar colors follow the DMS theme instead of fixed gray.
- **Source:** `hyprland-plugins` package from the same COPR as Hyprland, so it always
  matches the Hyprland version. No `hyprpm` builds on the user's machine.

## Keybindings

**Goal: a Windows user sits down and the keys just work.** `Super` is the Windows key.
Where Windows has a standard shortcut, we use it. Where Windows has none, we use the
Onitsoga Labs defaults. A cheatsheet is one key away (`Super+/`, DMS built-in).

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
| `Super+.` | Emoji picker |
| `Super+I` | Settings |
| `Super+A` | Quick settings (DMS control center) |
| `Super+N` | Notifications |
| `Super+R` | Run a command (launcher) |
| `Super+X` | Power menu |
| `Super+P` | Display settings (DMS) |
| `Super+Tab` | Overview of all windows and desktops |
| `Alt+Tab` | Switch windows |
| `Alt+F4` | Close window |
| `Super+Left/Right` | Snap window left/right |
| `Super+Up` / `Super+Down` | Maximize / restore |
| `Super+Shift+Left/Right` | Move window to other monitor |
| `Super+Ctrl+Left/Right` | Switch desktop (workspace) |
| `Super+Ctrl+D` | New desktop |
| `Super+Shift+S`, `Print` | Screenshot (area) to file and clipboard |
| `Super+Shift+C` | Color picker (like PowerToys) |
| `Ctrl+Shift+Esc` | Task manager (Mission Center) |
| `Ctrl+Alt+Del` | Lock / log out / power menu |

**Onitsoga Labs extras** (no Windows equivalent)

| Keys | Action |
|---|---|
| `Super+Space` | Launcher |
| `Super+T`, `Ctrl+Alt+T` | Terminal (Ghostty) |
| `Super+B` | Browser profile picker |
| `Super+Q` | Close window (asks first for terminals and editors) |
| `Super+F` / `Super+Shift+F` | Fullscreen / float |
| `Super+J` | Toggle split direction |
| `Super+1–0` / `Super+Shift+1–0` | Go to / move window to desktop 1–10 |
| `Super+Y` | Wallpaper picker |
| `Super+,` | Settings (same as `Super+I`) |
| 3-finger swipe | Switch desktop; swipe up for overview |

**Changes from the NixOS setup, to match Windows:** clipboard moves to `Super+V`
(split toggle moves to `Super+J`), lock moves to `Super+L`, `Super+arrows` now snap
windows (desktops move to `Super+Ctrl+arrows`), and `Super+M` shows the desktop
(processes stay on `Ctrl+Shift+Esc`). All of it can be changed back in DMS Settings.

## Apps

| Area | Ships with | Source |
|---|---|---|
| AI | **Your pick** from the AI tools menu (see below). None preinstalled | Homebrew / Flathub |
| Editors | VS Code 🎁 | Bluefin-DX |
| Terminals | **Ghostty (default)** with fish, colors from DMS (follow the wallpaper), frosted glass, JetBrainsMono Nerd Font 13, and a comet cursor trail. Kitty also installed | Default config in `system_files/etc/skel/.config/ghostty/config` |
| Shell | **fish** inside the terminal; bash stays the login shell so AI tools and scripts keep working | |
| Browsers | **Helium (default)**: privacy-first Chromium, built-in ad blocker, near-daily releases, installs Chrome Web Store extensions | Homebrew (`helium-browser`), **not** baked into the image, so it updates live with no computer restart. "Reopen to finish" notification after an update |
| Dev | Docker, Podman, devcontainers, VMs 🎁, gh, lazygit, direnv | Bluefin-DX / Homebrew |
| Task manager | Mission Center 🎁 | Flatpak |
| Disk usage | Disk Usage Analyzer 🎁, **QDirStat** | Flatpak |
| Calculator | Calculator 🎁 | Flatpak |
| Gaming | **Steam**, preinstalled with controller support | Flatpak |
| Disks | GNOME Disks 🎁 | |
| Files | **Dux Files** (DMS's file manager: tabs, split panes, opens zip/7z/rar itself). Nautilus 🎁 stays for the GNOME session. No Dolphin | RPM from the Dux COPR |
| Video | **Celluloid** (default player), Showtime 🎁 | Flatpak |
| Images, text, calculator | Loupe 🎁, Text Editor 🎁, Calculator 🎁 | Flatpak |
| Archives | File Roller 🎁, 7-Zip 🎁, unar (opens RAR) | Flatpak / RPM |
| USB writer | Impression 🎁 (Linux ISOs). Ventoy via `ujust` for Windows ISOs | Flatpak / ujust |
| Stores | Bazaar 🎁, Gear Lever, Flatseal 🎁, Warehouse 🎁 | Flatpak |
| Display settings | DMS built in (monitor layout, scaling, profiles) | No separate app |
| Network | Tailscale 🎁 + **Trayscale** (full Tailscale app), plus the DMS Tailscale widget for quick status | Flatpak |

🎁 = already ships with Bluefin-DX, nothing to add.

### One-command extras (`ujust`)

| Command | Installs |
|---|---|
| `ujust install-ai-tools` | AI tools menu (below) |
| `ujust install-creative` | Creative suite: GIMP, Krita, Inkscape, Blender, Darktable, Kdenlive, Audacity, OBS |
| `ujust install-ventoy` | Ventoy, the most reliable way to make Windows install USBs |
| `ujust install-mx-tools` | Choose OpenLogi or Solaar for Logitech MX devices |

Everything else (Obsidian, Signal...) is one click away in Bazaar instead of baked in.
Keeps the image lean.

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
| Window transparency toggle | DMS plugin | Frosted / solid per window |
| Window title bars | DMS plugin | Smart default (see Title bars above), override per app |
| Browser profile picker (`Super+B`) | **Standalone Quickshell app**, separate from DMS | **Works with any browser.** Finds every installed browser and its profiles: Chromium family (Thorium, Helium, Chrome, Brave, Chromium, Edge, Vivaldi) and Firefox family (Firefox, LibreWolf, Zen). A column per profile with New Window, Private window and that profile's web apps. Configurable: which browsers and profiles show, order, default, pinned web apps. Uses DMS colors and can create web apps |
| DMS settings | Shipped defaults | Copied from the NixOS setup: wallpaper-based colors, spotlight launcher, frame and blur, animation speed, dock |
| Extra DMS plugins | Preinstalled | Color picker (for `Super+Shift+C`) and UPS monitor (battery-backup status in the bar) |

## System

| Feature | Plan | Notes |
|---|---|---|
| Shell tools: starship, zoxide, fzf, eza, bat, ripgrep, fd | 🔧 | Same tools and aliases (`ls`→eza, `cat`→bat...), now in fish. fish has autosuggestions and highlighting built in, so no zsh plugins |
| Firewall with "allow on my LAN only" dev-ports tool | 🔧 | Port the GUI to firewalld on Fedora |
| Disk health alerts (SMART) | ✅ | Generic, not tied to one drive |
| UPS (battery backup) support | ✅ | NUT installed by default: plug in a USB UPS and it's detected. Switches to power-saver on battery, safe shutdown when low. DMS UPS plugin shows status |
| "Something is crashing" watcher | ✅ | Failed units, restart storms, coredumps, as a desktop notification |
| Coredump size limits | ✅ | Stops a crashing app from thrashing the disk |
| zram, fstrim, journal size cap | 🎁 | Fedora / Bluefin defaults |
| Samba, network discovery (Avahi) | 🎁 | |
| Keyring that just works for browsers | 🔧 | Was a recurring pain; test on day one |
| Weekly antivirus scan (ClamAV) | ✅ | Daily signature updates, weekly low-priority scan of `/home`, desktop alert on a find |
| Logitech MX mouse/keyboard | ➕ | Optional extra: the user chooses OpenLogi or Solaar from a `ujust` menu. The command makes sure only one runs, since they conflict |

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

## Left out (machine-specific)

AMD-only tweaks, USB speaker preference, ultrawide layout rule,
Bluetooth driver patch, VHDX/BitLocker tools, Steam (Bazzite territory, or install via Bazaar).
These can live in a personal layer on top later.
