# Welcome to Oni Blue

A short guide for people coming from Windows, a Mac or another Linux. It explains what
the pieces are, what works differently, and where to find things.
It opens by itself the first time you log in, and asks whether you'd like it full
screen or in a window. Open it again any time: **Welcome to Oni Blue** in the launcher.
There it's a set of slides: it asks where you're coming from, compares each piece with
what you know, and after each part asks whether you're comfortable with it yet. The bar
at the top shows your answers, so you can come back to the parts you marked, or reset
them all. Parts you say you already know get a tick and are skipped: **Next** goes past
them, and **Skip to …** beside it jumps to the next part you haven't covered. Looking for
one thing? Press `/` or **Search** on any slide.
The guide speaks the desktop's language: the one picked in DMS Settings, or else your
system's. The language button on the first slide switches it at once; Arabic, Persian
and Hebrew read right to left.

**Your Super key.** Most shortcuts start with one key, called **Super**. On a PC keyboard
it's the one with the Windows logo, between Ctrl and Alt; on a Mac keyboard it's
`⌘` Command, next to the space bar. Tap it alone for the launcher, or hold it and press
another key for a shortcut: `Super+T` opens a terminal. In the slides, right after you
say where you're coming from, the guide shows you that key, and from then on every
shortcut is drawn with it instead of the word "Super". Coming from another Linux, you
pick which key your keyboard has: the Windows key, `⌘` Command, or both (then shortcuts
show both, with a slash between them).

**In 30 seconds:**

- Click the Oni Blue logo in the dock to open your apps, or press `Super+Space` (`Super` is the Windows key, or `⌘` on a Mac keyboard).
- Shortcuts are optional. Everything works with a mouse, touchpad or touch screen: the dock, the bar's menus, Settings and the title bar buttons. When you want to go faster, `Super+/` lists every shortcut.
- Get apps from **Bazaar**, the app store. They update on their own.
- The system updates itself at night. A notification says when a restart will finish the update. After the restart, another shows what changed; **What's new** in the launcher shows it again, with your version number under its title.
- If an update ever goes wrong, pick the previous version in the boot menu (hold Shift while the PC starts to see it). If it can't start properly, your PC goes back by itself. Your files are never touched.

---

## The pieces, in plain words

| Piece | What it is | Like… |
|---|---|---|
| **Oni Blue** | The whole operating system: everything below, set up to work together | Windows or macOS as a whole |
| **Fedora Silverblue** | The foundation: the Linux system underneath, the drivers and the core programs. Oni Blue is built on it | The part of Windows you never see |
| **Hyprland** | The *window manager*. It draws your windows, arranges them and animates them | The part of Windows that moves and snaps windows |
| **DMS** (Dux Modular Shell) | Everything around your windows: the top bar, app launcher, notifications, quick settings, lock screen and settings app | The taskbar, Start menu, Action Center and lock screen together |
| **Quickshell** | The toolkit DMS is built with. You never need to touch it: if DMS is the house you live in, Quickshell is the bricks | The parts the taskbar is made of |

You don't need to know any of these names to use Oni Blue. They help when you search the
web for help, or when someone says "that's a Hyprland thing".

---

## What works differently

### Windows arrange themselves (tiling)

Hyprland is a *tiling* window manager. New windows don't pile up on top of each other.
They split the screen, so everything you opened stays visible.

- Open a second window and the screen splits in two. Open a third and one half splits again.
- `Super+J` flips the split from side-by-side to top-and-bottom.
- Want a normal floating window? Press `Super+Shift+F`. Press it again to put it back.
- Move a window with the mouse: drag it by its title bar. Drop it on another window and it
  takes the side nearest your pointer: left, right, top or bottom. You can also hold `Super`
  and drag anywhere in a window. Resize with `Super` and the right mouse button, or drag the
  edge between two windows.
- `Super+Left` / `Super+Right` snap a window to one side, and `Super+Up` maximizes it, like on Windows.
- Dialogs and small pop-ups float on their own.

### Title bars appear only where they're needed

Many apps draw their own title bar with their own buttons, so Oni Blue adds no second one.
Windows without one get a slim bar with buttons to float, maximize or close them. These bars
come from **hyprbars**, a Hyprland plugin. On **Auto**, the default, Oni Blue does its best to
tell which windows already have a bar, but it can guess wrong. When it does, change that app:

1. Press `Super+Shift+T`, or type **title bars** in the launcher. The Title bars panel opens
   on **This window**: the one you used last. **Click a window** picks another one on screen.
2. Pick **Auto**, **Show** or **Hide**. It's saved for every window of that app.
3. It changes at once. **Undo** puts it back.

**Other open windows** lists the rest, with a **Changed** tag on the ones you set. **All
windows** at the bottom is **Auto**, **On for all** or **Off**; apps you set one by one keep
their choice. The **Buttons** tab moves the buttons left or right.

Bar or no bar, these always work:

| Keys | What they do |
|---|---|
| `Super` + drag | Move a window |
| `Super` + right-drag | Resize it |
| `Super+Q` | Close it |
| `Super+Up` / `Super+Down` | Maximize / restore |
| `Super+Left` / `Super+Right` | Snap it to a side |

### Colors follow your wallpaper

DMS picks the colors of the bar, menus, buttons and many apps from your wallpaper. Change
the wallpaper (`Super+W`, or `Super+Shift+W` for a random next one) and the whole desktop
follows. Light and dark mode each have their own wallpapers, the colorful ones in
Pictures → Wallpapers → Any show in both, and the wallpaper changes every 15 minutes. Windows start see-through,
at 87%. Change how much in **Window opacity** in DMS Settings → Hyprland; **Background blur** in
Theme → Surfaces frosts what shows through. The **Window transparency** button in the top
bar switches between solid and your setting, and the sun and moon button after the color
picker switches light and dark.

### Plugins add the little things

DMS takes plugins: small add-ons that live in the bar or pop up when you need them. Oni
Blue comes with its own, all in **DMS Settings → Plugins**. **Wisp**: press a shortcut that
opens an app and a glowing pill says what's opening, then fades when the window appears,
so a slow app never feels like a missed key. Others set title bars and touchpad gestures,
make web apps, switch window transparency or light and dark from the bar, pick a color
from the screen, find emoji, and show a battery backup (UPS). The launcher and Your Style
are plugins too.

### Microphone, camera and screen sharing

The microphone, camera and screen icons in the top bar change color while an
app uses them. Click one to see which apps, and to switch: **mute every microphone** (apps
hear silence), **turn the camera off** (apps see a black picture and keep running; it stays
off after a restart until you turn it on), or **Stop** a screen share. Nothing switches
from the bar itself, so a stray click never cuts a call.

### The launcher

Press `Super+Space` or click the logo in the dock. Type to find apps, web
apps, files and settings.

- Type `=` for sums and unit conversions. `Super+R` runs a command, `Super+.` finds an emoji.
- **Chips** under the search box sort your apps: All, Web apps, Internet, Media and more;
  the rest wait under **More ▾**. Scroll over them or press `Ctrl+Tab` to move along, and
  `Ctrl+1` to `Ctrl+9` jump to one.
- Web apps say which browser and profile they open in, like "Gmail · Work".
- The gear in the search box (or typing **launcher settings**) opens its settings: which
  chips show, and their order. Web search stays off until you turn it on there.
- It's see-through like your windows and speaks your desktop's language.

### Your Style: your old habits in one click

Open **Your Style** from the launcher. Pick **Windows**, **Mac** or **GNOME** for the keyboard
shortcuts, the touchpad gestures and the scroll direction, or keep Oni Blue's own. Nothing
changes until you press **Save**, then it works at once. Shortcuts you set yourself are
kept. The installer's **Your style** screen asks the same question.

### Your wallpapers

Open **Wallpapers** from the launcher to add and sort your own pictures.

- **Add pictures** (or **Add a folder**), or drag pictures from Files onto the window.
  They're copied into Pictures → Wallpapers; the originals stay where they are. Each
  one gets a suggested look. Check it and press Add.
- Every picture is **Dark**, **Light** or **Both**. Dark mode takes turns through the
  Dark and Both ones, light mode through the Light and Both ones. Select pictures and
  press D, L or A to change them, many at once.
- **Groups** are yours: Anime, Nature, Family. Select pictures, press G, pick a group.
  **Pause** a group (or one picture, P) to keep it without seeing it as a wallpaper.
- **Use now** (or double-click) sets it right away. Right-click → "Use in light mode"
  sets it for the other mode; you see it next time you switch.
- **Delete** moves pictures to the Trash. Undo brings them back.
- How often it changes, and in which order, is in DMS Settings → Wallpaper. The app
  links there.

### Desktops (workspaces)

You have up to 10 desktops. `Super+1` to `Super+0` jump between them.
`Super+Shift+1` to `0` move the current window there. `Super+Tab` shows everything at once.
On a touchpad, like on a Mac: three fingers sideways switch desktops, three fingers up show
everything. Pinch in with your thumb and three fingers to see all apps; spread them out
for an empty desktop. Change them in **Your Style** or DMS Settings → Plugins → Gestures.

### The system can't break itself

Oni Blue is *image-based* (also called *atomic* or *immutable*):

- The system files are read-only. Apps and updates can't damage them.
- An update is a complete new copy of the system. It downloads in the background and
  switches over when you restart. Nothing changes while you work.
- The previous version stays on disk. If something is wrong after an update, restart and
  choose the older entry in the boot menu (hold Shift while the PC starts to see it).
- Your home folder (documents, photos, settings) is separate. Updates and rollbacks never touch it.

**Rolling back covers the system, not your files.** Keep backups of your own files, as on any computer.

### The firewall

The firewall is on from the start, set like Fedora's: apps and games you run can be
reached from your home network (ports 1025 to 65535), and system services can't (ports
below that, SSH among them). Your own connections out are never blocked.

Open **Security** in the launcher, then **Firewall**, to see it. **Rules** starts with SSH,
a web server, LocalSend, KDE Connect, Syncthing and Steam, all off. Turn a rule on and
other computers on your network can reach its ports; off closes them, even above 1024.
**Edit** changes a rule's name, ports and protocol, or deletes it. **Add a rule** makes
your own, like one for a Minecraft server on 25565. Each change asks for your password
and stays after updates. In a terminal: `ujust firewall`.

Making something people should reach, like a game server or a website? Keep
**Security → Firewall** open next to it. **Listening now** shows your program as soon as it starts,
and whether other devices can reach it, with **Open** right there. The addresses at the
top are what to type on the other device.

### Saved passwords

Apps like Claude and VS Code keep their sign-ins in the keyring, which opens with your
login password when you log in. Change your password in **Security** and the keyring
follows.

For website passwords, open **Security → Saved passwords** and pick a password manager:
1Password, Bitwarden, Proton Pass, KeePassXC and GNOME Secrets install from there.
Dashlane, Keeper, NordPass, Enpass, LastPass and RoboForm have links to their makers. Add
your manager's browser extension too. 1Password locks when your screen locks. Install
1Password and Proton Pass here rather than from Bazaar: Bazaar's copies lack the parts that
let other apps use them, so Bazaar doesn't list them.

AI agents and scripts can read a secret from your manager instead of you pasting it.
**For apps and AI agents** on the same page lists each manager's command, such as `op`
for 1Password or `rbw` for Bitwarden, and installs the missing ones along with their apps.
The same page picks which app hands your SSH keys to `ssh` and `git`: the keyring,
1Password or Bitwarden. If `ssh` can't reach it, the page says why (the app is closed, its
agent is off, or it's 1Password from Flathub) and what to do. In a terminal:
`ujust passwords`.

With auto-login, the disk password you type at start-up opens the keyring too. On a disk
without encryption there's nothing to type, so the keyring asks for your password the first
time an app needs it. If a notice says your saved passwords are locked, click **Fix it**.

### Installing apps

| You want… | Use |
|---|---|
| Desktop apps (browsers, chat, office, games, creative apps) | **Bazaar**, the app store. Apps come from Flathub and update daily on their own |
| An app that's only offered as an AppImage | **Gear Lever**. It installs and updates AppImages |
| Command-line and developer tools | **Homebrew**, for tools that run as you: `brew install <name>`. For AI agents such as Claude Code, Codex, Hermes and OpenClaw, their desktop apps and code editors, and Ollama or LM Studio for models on your own PC, open **AI Tools**, type its name and click **Install** (the desktop app comes first and brings its command line; a code editor has its own Install button). Each tool shows its website, its license, what you need to use it and how it installs: into your home folder, with no admin password, and system updates stay the same. Agent managers such as Herdr run several agents side by side. An agent starts from a terminal by its name, such as `claude`; a desktop app shows in the launcher, and you can pin it to the dock. They also install with the command on their own website: Node.js, npm, uv and a C/C++ compiler are already here. Hermes installs with its voice, so dictation and voice chat work, and both run on your PC. To build and test with Fedora packages, open the **Toolbox** app. Apps you install in a toolbox show in the launcher, and you can pin them to the dock |
| System services and drivers (VPNs like Tailscale, anything that runs as root) | **Part of the system**, not Homebrew. Look for a `ujust` command first, like `ujust install-tailscale`. If there isn't one, `sudo dnf install <name>` adds a Fedora package. It works at once and stays after a restart, and each package you add makes updates a little slower. **System Packages** lists what you and your apps added |

Apps update while you use them. They never need a full restart, only a restart of that app.

**Graphics drivers come with the system.** AMD and Intel graphics get their full speed
from the start. NVIDIA cards need NVIDIA's own driver for full speed in games, and Oni
Blue has an image with it. If your PC fits another image, a notification at login offers
to switch; `ujust graphics` in a terminal shows the same and switches too. Your files and
apps stay. With Secure Boot on, a blue screen asks about a key at the next restart: choose
**Enroll MOK**, then **Continue** and **Yes**, type `universalblue` and choose **Reboot**.

**3D modeling.** Blender, FreeCAD and OpenSCAD are in Bazaar, and they draw with your
graphics card. Blender's Cycles can render with the card too. On NVIDIA, Blender from
Bazaar already does; on AMD and Intel, run `ujust blender-gpu` once. It adds Blender from
blender.org as **Blender (GPU rendering)**, tells you which card it renders with, and keeps
it updated. A 3D mouse (3Dconnexion SpaceMouse) works as soon as you plug it in. Leave
Blender's drawing backend (Preferences → System) on OpenGL, the default. With Vulkan, a
Blender bug closes it as soon as it opens. If that happens, run
`flatpak run org.blender.Blender --gpu-backend opengl` and set it back to OpenGL.

### Work apps

Bazaar's **Curated** tab lists the apps people need for work, so you don't have to know
their names: meetings and chat, remote desktops, office and email, and 3D printing.
Once a slicer is installed, AI agents can use it too: `prusa-slicer`, `orca-slicer`,
`bambu-studio`, `CuraEngine` and `openscad` work in a terminal, so an agent can make a
model and slice it for you. PancakeSlicer, which comes as an AppImage, works too: open
it with Gear Lever, and `pancakeslicer-cli mcp` connects an agent to it (for Claude Code:
`claude mcp add pancakeslicer -- pancakeslicer-cli mcp`).

| You need… | How |
|---|---|
| Zoom, Teams, Slack | **Bazaar → Curated**. For Teams, pick **Portal for Teams**, or open Teams in Chrome or Edge and install it as a web app. Zoom and Slack are for x86 PCs only |
| Google Meet, Webex | In your browser |
| Remote Desktop to a Windows PC or a server | **Remmina** or **Connections**, in **Bazaar → Curated** |
| VMware Horizon or Citrix | Neither is on Flathub. Use their web client in a browser, if your workplace offers one |
| A company VPN | Got a `.ovpn` or WireGuard `.conf` file? Import it in DMS's network settings, under VPN. For Cisco AnyConnect, GlobalProtect, Fortinet, Pulse, IPsec or SSTP, open **Advanced Network Configuration** from the launcher, press **+** and pick the type. It then shows in the network menu |
| A smart card or YubiKey | Plug it in: the smart card service and the readers' driver are built in |
| A printer | **DMS Settings → Printers → Add printer** |
| Windows or another system in a window | **Virtual Machine Manager**. VMware Workstation and VirtualBox can't run on Oni Blue: they build drivers into the system, which is read-only |
| Someone to help you remotely | Share your screen in a call. Apps that take control of a PC from elsewhere (TeamViewer, AnyDesk, RustDesk) can connect out from Oni Blue, but can't control it yet |

### Already on your computer

Oni Blue's own apps: **Welcome to Oni Blue** (this guide), **Your Style**, **Title bars**,
**Wallpapers** (Dark, Light or Both), **Security** (password, PIN, fingerprints, saved passwords,
accounts and the firewall), **Browser Profiles** and **PDF Viewer**.

Apps marked *Flathub* come with the installer and update by themselves once you're online.
If one didn't come along, a notice says when it's waiting for the internet, downloading,
and ready. If you remove one, it stays removed.

| App | What it's for | |
|---|---|---|
| **Bazaar** | The app store. Search for an app, install it, and it updates by itself | Flathub |
| **Flatseal** | See and change what each app may use: your files, camera, microphone, the internet | Flathub |
| **Gear Lever** | For apps that come as an AppImage. Adds them to the launcher and keeps them updated | Flathub |
| **Files** | Your files and folders. Drives and USB sticks show up here too | Built in |
| **Text Editor** | Notes and plain text files | Flathub |
| **Calculator** | Sums, plus a scientific mode and unit conversion | Flathub |
| **Image Viewer** | Opens photos and pictures | Flathub |
| **Camera** | Takes photos and videos with your webcam | Flathub |
| **Celluloid** | Plays videos and music, in nearly any format | Flathub |
| **File Roller** | Opens and makes archives: zip, 7z, tar, and opens rar too | Flathub |
| **Akizip** | A modern look for 7-Zip: makes and opens 7z, zip and tar, and opens rar, gz, bz2 and xz | Flathub |
| **PDF Viewer** | Reads PDFs: search, zoom, print and fill in forms. Oni Blue's own | Built in |
| **ArtCraft launcher** | Office, photo, video, design and 3D apps to pick from (WordCraft, PhotoCraft, FilmCraft, CADCraft and more). In Bazaar, from ArtCraft's own source, or `ujust artcraft on` | ArtCraft (getartcraft.com) |
| **Tailscale** | Your own private network between your devices. Only if you added it: `ujust install-tailscale` (no restart; brings the Trayscale app; `--remove` takes it away) | Tailscale's own repository |
| **Docker** | Containers with Docker. Only if you added it: `ujust install-docker` (log out and back in once afterwards; `--remove` takes it away) | Fedora |
| **VS Code** | Microsoft's code editor, with full access to your tools. Only if you added it: `ujust install-vscode` (updates with the system; `--remove` takes it away) | Microsoft's own repository |
| **Ghostty** | The terminal, for typed commands | Built in |
| **Disk Usage Analyzer** | A picture of what fills your disk | Flathub |
| **QDirStat** | The same in detail: find the biggest files and folders | Built in |
| **Disks** | Format a drive, check its health, or make a disk image | Built in |
| **Impression** | Writes an installer (.iso file) to a USB stick | Flathub |
| Archive tools | `7z` (7-Zip), `zip`, `unzip`, `unar` (rar and more), `xz` and `zstd` in the terminal | Built in |

They come with the installer, so they're there the first time you start, even
offline, and update by themselves once you're online. Missing one of the Flathub apps?
Run `sudo systemctl restart oni-flatpak-install.service` to try the download again now.

### Every link asks where it belongs

Work, personal, school: most of us have several browser profiles, and links land in
whichever was open last. Oni Blue asks first.

- **Every browser, every profile.** GNOME Web (it comes with Oni Blue), plus
  any browser you add from Bazaar (Firefox, Chrome, Brave...), native or Flatpak, found on their own. Each profile gets a
  card with its own name, color and photo, and its web apps.
- **Asks first, every time.** Press `R` and that site always opens in that profile. `C`
  copies the link. `Shift` with a number opens a private window. `Super+B` opens the
  picker without a link.
- **Your call.** The picker starts as the default browser. Pick another in DMS Settings
  → Default apps, or keep **Keep the picker as the default browser** on and the browser
  you pick there comes first in the picker. Want no question at all? The gear (or `S`)
  opens its settings, where you can choose **Never ask**.

### Sleep and battery

Close the lid or press the power button: the screen locks and the computer sleeps. With
an external screen plugged in, closing the lid does nothing, so a docked laptop keeps
working.

Left alone on battery, the screen turns off after 3 minutes, locks at 5 and the
computer sleeps 10 minutes later. Plugged in, it's 5 minutes, 10, and sleep 20 minutes
after the lock. Videos and full-screen Steam games keep the screen on while they play.
Change the times in **DMS Settings → Power & sleep**. The login screen has no timer
yet: it stays on until you log in or close the lid. For a long download, turn on
**Keep awake** in quick settings and leave the lid open.

On battery you get a warning at 20% and at 10%, and Power Saver turns on at 20% to make
the rest last. Plug in and it goes back to Balanced. **DMS Settings → Battery** changes
both. At 2% the computer shuts down. There's no hibernate: Secure Boot blocks it.

---

## Coming from Windows

| On Windows | On Oni Blue |
|---|---|
| Start menu | Press and release `Super`, or click the Oni Blue logo at the left end of the dock |
| Taskbar | The bar at the top of the screen |
| System tray (clock, Wi-Fi, volume) | The right side of the top bar |
| Action Center / quick settings | `Super+A` |
| Settings | `Super+I` |
| File Explorer | **Files**, `Super+E` |
| Task Manager | **System monitor** (built into DMS), `Ctrl+Shift+Esc` |
| Snipping Tool | `Super+Shift+S` or `Print` |
| Clipboard history | `Super+V` |
| Emoji panel (`Win+.`) | `Super+.` |
| Voice typing (`Win+H`) | `Alt+Space`, talk, then `Alt+Space` again. The first time, it asks to turn on dictation (so does **Dictation** in the launcher). For a bigger model (more accurate, a little slower), words that appear while you talk, or other settings, right-click **Dictation** in the launcher and pick **Dictation settings** |
| Lock | `Super+L` |
| Show desktop | `Super+D` |
| Snap Layouts | Automatic tiling, plus `Super+arrows` |
| Task View / virtual desktops | `Super+Tab`, and `Super+Ctrl+Left/Right` |
| `Alt+Tab`, `Alt+F4`, `Ctrl+Alt+Del` | The same |
| Microsoft Store | **Bazaar** |
| Search | `Super+Space` and type. `=` does sums |
| Edge / Chrome | **GNOME Web** comes with Oni Blue. Want another browser (Firefox, Chrome, Brave...)? Get it in **Bazaar** |
| Choosing a browser profile | `Super+B`. Every link you click asks which browser and profile to use. The gear (or `S`) opens its settings |
| Windows Update | Automatic. It never restarts your computer for you |
| System Restore | Choose the previous version in the boot menu |
| PowerToys Color Picker | `Super+Shift+C` |
| Windows Defender Firewall | **Security** → Firewall in the launcher |
| Settings → Accounts → Sign-in options | **Security** in the launcher: password, PIN, fingerprint |
| Credential Manager | **Security** → Saved passwords |
| Camera and microphone privacy settings | Click the microphone or camera icon in the top bar: mute every microphone, turn the camera off |
| Your Windows shortcuts and gestures | **Your Style** → Windows |

**`.exe` programs don't run directly.** Most popular apps have a Linux version in Bazaar.
Many others work as web apps. Steam runs most Windows games on its own.

**Copy and paste are the same:** `Ctrl+C`, `Ctrl+V`. In a terminal, use `Ctrl+Shift+C` and `Ctrl+Shift+V`.

---

## Coming from a Mac

The `⌘` key on a Mac keyboard works as `Super`. One big difference: **copy and paste use
`Ctrl`, not `⌘`**: `Ctrl+C`, `Ctrl+V`, `Ctrl+Z`, `Ctrl+S`. `Super` is for the system:
opening apps, moving windows and switching desktops.

| On a Mac | On Oni Blue |
|---|---|
| Spotlight (`⌘+Space`) | `Super+Space` |
| `⌘+Tab` | `Alt+Tab` |
| `⌘+Q` | `Super+Q` (terminals ask first) |
| Mission Control | `Super+Tab` |
| Spaces | Desktops: `Super+1`…`0`, or a three-finger swipe |
| Finder | **Files**, `Super+E` |
| Activity Monitor | **System monitor** (built into DMS), `Ctrl+Shift+Esc` |
| System Settings | `Super+I`. Quick settings: `Super+A` |
| Control Center | `Super+A` |
| Screenshot (`⌘+Shift+4`) | `Super+Shift+S` |
| Emoji & Symbols (`Ctrl+⌘+Space`) | `Super+.` |
| App Store | **Bazaar** |
| Keychain Access | **Security** → Saved passwords |
| Dock | At the bottom, like the Mac dock, with the Oni Blue logo at the left end for the launcher. Switch windows with `Alt+Tab` or `Super+Tab` |
| The menu bar's app menus | Each app keeps its menus in its own window |
| Time Machine | Rollback covers the system only. Use a backup app for your files |
| Mac shortcuts (`⌘+Tab`, `⌘+Shift+4`, `⌘` in apps) | **Your Style** → Mac |

---

## Coming from another Linux

The parts that work differently from a classic distro:

- **`sudo dnf install` works, and the package stays.** The base is a read-only image, and dnf
  adds packages on top of it: a package works at once and is still there after a restart.
  **System Packages** lists what you and your apps added. Each one makes updates a little
  slower, so get apps from Flathub and put CLI tools in Homebrew (`brew`) or a toolbox.
  `dnf upgrade` has nothing to do (the system updates as a whole; `ujust update` checks now),
  and `dnf remove` takes only what was added.
- **Updates are whole images.** They're built nightly and come in the background. They apply on
  restart, and the last version stays in the boot menu. `rpm-ostree status` shows what you're running.
- **It reports itself as Oni Blue, built on Fedora.** `/etc/os-release` says `ID=oni-blue` and
  `ID_LIKE="fedora"`, like Bluefin. Install scripts that support Fedora read `ID_LIKE`; one that
  checks only `ID=fedora` may say "unsupported", so use its Fedora instructions or a toolbox.
  `toolbox create` makes a Fedora container matching this release; the **Toolbox** app opens it.
- **Homebrew runs as you, never as root.** `sudo brew` stops and says so. When a formula's service
  needs root (`brew services start tailscale`), `brew` explains and offers the system way: a `ujust`
  command, or `sudo dnf install`. You can still start Homebrew's copy as yourself.
- **Hyprland uses its Lua config** (`~/.config/hypr/hyprland.lua`), not the old `.conf` format.
  DMS owns the files in `~/.config/hypr/dms/`: shortcuts, colors, monitors and window rules. Edit
  those in DMS Settings, not by hand, or DMS will overwrite them. Put your own tweaks in
  `binds-user.lua` and your own files.
- **The session runs under uwsm**, so apps start as systemd units. Start apps with `uwsm app -- <app>`
  in your binds. Log out with `uwsm stop`.
- **The shell is fish**, with starship, zoxide (`cd` jumps to folders you use often), eza and bat.
  `micro` is the default editor. bash is still there.
- **The terminal is Ghostty** (`Super+T`).

---

## Keyboard shortcuts

Press **`Super+/`** any time for the full list. It reads your current setup, so it also shows
any shortcuts you changed. Change any of them in **DMS Settings → Keybinds**.

The full default list is in [FEATURES.md](FEATURES.md#keybindings).

## When something's wrong

1. **Not sure what's wrong?** Open a terminal and run `ujust check-health`. It checks updates, disks, space and services. `ujust clean-system` frees up space safely.
2. **What does this computer share?** Run `ujust privacy`. It lists every privacy choice and how to change it.
3. **An app misbehaves:** close it and open it again. Apps update separately from the system.
4. **An app asks for an old password, or says there's no keyring:** open **Security → Saved passwords**.
5. **Something broke after an update:** restart and choose the previous version in the boot menu.
6. **Someone else wants to use this PC:** give them their own account. Open **DMS Settings → Users & accounts** (your picture at the top of its menu), then click **Add user**. A standard account uses apps and gets updates. Changes to the system ask for an admin's password.
7. **Still stuck:** open an issue at [github.com/Onitsoga-Labs/oni-blue/issues](https://github.com/Onitsoga-Labs/oni-blue/issues).
