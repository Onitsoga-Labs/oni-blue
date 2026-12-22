<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="branding/wordmark/oni-blue-wordmark-dx-on-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="branding/wordmark/oni-blue-wordmark-dx-on-light.svg">
  <img alt="Oni Blue DX" src="branding/wordmark/oni-blue-wordmark-dx-on-dark.svg" width="520">
</picture>

### A calm, beautiful Linux that just works.

Hyprland&nbsp;·&nbsp;DMS&nbsp;·&nbsp;Fedora&nbsp;Silverblue&nbsp;&nbsp;—&nbsp;&nbsp;image-based, self-healing, x86&nbsp;and&nbsp;ARM

[![Build](https://img.shields.io/github/actions/workflow/status/Onitsoga-Labs/oni-blue/build.yml?branch=main&style=flat-square&label=nightly%20build&labelColor=0A1020&color=4F8DF5)](https://github.com/Onitsoga-Labs/oni-blue/actions/workflows/build.yml)
![Fedora](https://img.shields.io/badge/Fedora-45-4F8DF5?style=flat-square&labelColor=0A1020&logo=fedora&logoColor=F3ECE0)
![Arch](https://img.shields.io/badge/arch-x86__64%20%7C%20arm64-4F8DF5?style=flat-square&labelColor=0A1020)
![Desktop](https://img.shields.io/badge/desktop-Hyprland%20%2B%20DMS-4F8DF5?style=flat-square&labelColor=0A1020)
![Image](https://img.shields.io/badge/ghcr.io-oni--blue--dx-4F8DF5?style=flat-square&labelColor=0A1020&logo=github&logoColor=F3ECE0)

**[Website](https://oniblue.onitsoga.com)** &nbsp;·&nbsp; **[Download](https://oniblue.onitsoga.com/download/)** &nbsp;·&nbsp; **[Welcome guide](docs/GUIDE.md)** &nbsp;·&nbsp; **[Every feature](docs/FEATURES.md)** &nbsp;·&nbsp; **[Install](#install)** &nbsp;·&nbsp; **[Try it in a VM](#testing-in-a-virtual-machine)** &nbsp;·&nbsp; **[Public board](https://kanbanmcp.com/p/YNzpQvCO-lysbChy5rZUE2okrL3gRaj9FBRagKDs-Oc?layout=rows&empty=hide)**

<br>

<img alt="The Oni Blue desktop: Files and a terminal side by side, frosted glass over a colorful space wallpaper, the DMS bar on top and the dock below" src="docs/images/showcase/desktop.webp" width="900">

</div>

<br>

Oni Blue is an atomic Linux desktop in the [Universal Blue](https://universal-blue.org/)
family. It's **Fedora Silverblue** with Universal Blue's Homebrew underneath, and a
**Hyprland** desktop powered by **[Dux Modular Shell](https://github.com/duxlabs-dev/dux-shell)** (DMS) on top.

> [!TIP]
> **New here, or switching from Windows, a Mac or another Linux?** Read the
> [Welcome guide](docs/GUIDE.md): what Hyprland and DMS are, what works differently, and
> where everything is. On Oni Blue itself, the guide opens in its own window, before any
> browser is installed: try tiling, a clickable keyboard, the launcher, Your Style, the
> browser picker and charge limits right there, in your desktop's language.

> [!NOTE]
> **Status: early, and working.** Nightly x86 and ARM images build, and the x86 ones pass
> a boot test in a VM before PCs get them (ARM has no boot test yet). The installer ISO is new: every build that passes gets one
> (x86), on the [download page](https://oniblue.onitsoga.com/download/) until a newer one replaces it. Or
> switch to Oni Blue from another bootc system. See the [Roadmap](#roadmap), or follow the
> work as it happens on the [public board](https://kanbanmcp.com/p/YNzpQvCO-lysbChy5rZUE2okrL3gRaj9FBRagKDs-Oc?layout=rows&empty=hide).

## A look around

Real pictures from our test VM: frosted glass, colors that follow the wallpaper, light and
dark mode. One script takes them all again after a change (`scripts/readme-shots/run.sh`).

<table>
<tr>
<td width="50%" valign="top"><img alt="The launcher in light mode over a pixel-art cherry blossom canal" src="docs/images/showcase/launcher.webp"><br><sub><b>Launcher.</b> Apps, files and settings in one search. Its colors come from your wallpaper.</sub></td>
<td width="50%" valign="top"><img alt="Quick settings in dark mode over a glowing mushroom grotto" src="docs/images/showcase/quick-settings.webp"><br><sub><b>Quick settings.</b> Network, sound, see-through windows and light or dark, one click each.</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img alt="The Your Style page over an anime coastal lookout" src="docs/images/showcase/your-style.webp"><br><sub><b>Your Style.</b> Shortcuts, gestures and scrolling like Windows, a Mac or GNOME.</sub></td>
<td width="50%" valign="top"><img alt="The dashboard with clock, calendar and notifications over a red cliffside teahouse" src="docs/images/showcase/dash.webp"><br><sub><b>Dashboard.</b> Clock, calendar, weather, media and notifications.</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img alt="The browser picker asking where to open a GitHub link" src="docs/images/showcase/browser-picker.webp"><br><sub><b>Browser picker.</b> Every link asks which browser and profile, or goes where you told it to.</sub></td>
<td width="50%" valign="top"><img alt="The welcome guide on the Oni Blue procession wallpaper" src="docs/images/showcase/welcome-guide.webp"><br><sub><b>Welcome guide.</b> A hands-on tour for Windows and Mac switchers, on the desktop itself.</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img alt="The Wallpapers app over a cosmic supernova lake" src="docs/images/showcase/wallpapers.webp"><br><sub><b>Wallpapers.</b> Dark, light and both-mode pictures that rotate on their own.</sub></td>
<td width="50%" valign="top"><img alt="The Security app over a neon vinyl shop" src="docs/images/showcase/security.webp"><br><sub><b>Security.</b> Password, PIN, fingerprints, accounts and the firewall in one app.</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img alt="DMS Settings, Theme and colors, on the Oni Blue moonrise light wallpaper" src="docs/images/showcase/settings.webp"><br><sub><b>Settings.</b> DMS Settings: the theme follows your wallpaper, or pick your own.</sub></td>
<td width="50%" valign="top"><img alt="The lock screen on the Oni Blue city wallpaper" src="docs/images/showcase/lock-screen.webp"><br><sub><b>Lock screen.</b> PIN or fingerprint, over your wallpaper.</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img alt="A note in Text Editor and the Turn on dictation? notification over a blue-hour wetland" src="docs/images/showcase/dictation.webp"><br><sub><b>Dictation.</b> Alt+Space, talk, Alt+Space again: your words are typed where the cursor is. Off until you say yes, and speech never leaves your PC.</sub></td>
<td width="50%" valign="top"><img alt="The AI Tools app over a pixel-art library at night" src="docs/images/showcase/ai-tools.webp"><br><sub><b>AI Tools.</b> 33 AI tools: assistants, coding agents with their desktop apps and code editors, agent managers and model runners, each from its maker's own installer, with its links and how it installs. Nothing AI comes preinstalled.</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img alt="The Security app's Firewall page with six named rules, all switched off, over an amber nebula" src="docs/images/showcase/firewall.webp"><br><sub><b>Firewall.</b> Rules with a name and a switch, all off for a new account. Add your own with a name, ports and TCP or UDP.</sub></td>
<td width="50%" valign="top"><img alt="The emoji panel over a colorful pixel-art studio" src="docs/images/showcase/emoji.webp"><br><sub><b>Emoji.</b> Super+. searches by name or everyday word, recent and most-used first.</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img alt="Blender with Suzanne, its monkey head, inside a ring" src="docs/images/showcase/blender.webp"><br><sub><b>Blender.</b> From Bazaar, drawing with the graphics card. On AMD and Intel, <code>ujust blender-gpu</code> renders on the card too.</sub></td>
<td width="50%" valign="top"></td>
</tr>
</table>

### The installer

Eight short pages, every one in your language. The copy starts as soon as you pick the disk.

<table>
<tr>
<td width="50%" valign="top"><img alt="The installer's disk page with encryption choices" src="docs/images/showcase/installer-disk.webp"><br><sub><b>Pick a disk.</b> Encrypted by default, with a PIN for every day.</sub></td>
<td width="50%" valign="top"><img alt="The installer's Your style page" src="docs/images/showcase/installer-style.webp"><br><sub><b>Your style.</b> Windows, Mac or GNOME habits, light or dark, set before the first login.</sub></td>
</tr>
<tr>
<td width="50%" valign="top"><img alt="The installer's wallpaper picker" src="docs/images/showcase/installer-wallpapers.webp"><br><sub><b>Wallpapers.</b> 53 extras to keep or leave out, while Oni Blue copies in the background.</sub></td>
<td width="50%" valign="top"><img alt="The installer's privacy page, everything off" src="docs/images/showcase/installer-privacy.webp"><br><sub><b>Your privacy.</b> Nothing that shares data starts on. Every such choice in one list.</sub></td>
</tr>
</table>

## Built in the open

Every card, question and decision behind Oni Blue lives on one public board, run on
[KanbanMCP](https://kanbanmcp.com). People and AI agents work the same cards, and you can
watch it happen.

<a href="https://kanbanmcp.com/p/YNzpQvCO-lysbChy5rZUE2okrL3gRaj9FBRagKDs-Oc?layout=rows&empty=hide">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/board-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/board-light.svg">
  <img alt="The Oni Blue board: what just landed, what's in progress and what's next. Click to open the live board." src="docs/images/board-dark.svg" width="900">
</picture>
</a>

- **Just landed:** a Security app for your password, PIN, fingerprints, accounts and
  firewall; privacy controls in the bar (mute the mic, see and stop camera and screen
  sharing); and touchscreens and tablets that follow your touchpad gestures.
- **In progress:** one audio widget in quick settings, joining Wi-Fi in the installer by
  scanning its QR code, and these README pictures, retaken by one script.
- **Up next:** unlocking the disk with the TPM plus a PIN, face unlock with IR cameras,
  and browsers straight from their makers' signed packages.

**[Open the live board →](https://kanbanmcp.com/p/YNzpQvCO-lysbChy5rZUE2okrL3gRaj9FBRagKDs-Oc?layout=rows&empty=hide)**

---

## What we stand for

Every decision in this project is checked against nine principles:

1. **Easy to use. It just works.** Things work out of the box, without a terminal or a
   wiki. Photos, videos, PDFs and documents show previews everywhere you'd expect.
2. **Easy coming from Windows.** Familiar shortcuts, familiar ways of doing things.
3. **Super stable.** Updates can't break your computer, and problems fix themselves.
4. **Fast and light.** Fast to install, fast to boot, fast to use. Low memory use,
   especially right after login with nothing open, so your apps get the RAM.
5. **Secure.** Signed updates, fast security patches, safe defaults.
6. **AI-forward.** AI is built into the desktop, works with the AI you choose, and only
   uses memory while you're using it.
7. **Modern.** Current tech, not legacy: Wayland, the latest Fedora, today's best
   tools. Apps that stop being maintained get replaced.
8. **Beautiful.** It looks good from the first boot: a frosted-glass bar, one theme across every
   app, and our own wallpapers and fonts. Details matter.
9. **Calm.** Quiet by default. Few pop-ups, no nagging and no clutter. It asks once, only
   when it must, then gets out of your way.

---

## Editions

Two editions, built from this one repo. Same desktop, same safety, same updates.

| Edition | For | Image | Status |
|---|---|---|---|
| **Oni Blue** | Everyone, especially people coming from Windows. A complete desktop | `ghcr.io/onitsoga-labs/oni-blue` | Planned |
| **Oni Blue DX** | Developers and power users. Everything in Oni Blue, **plus** developer tools | `ghcr.io/onitsoga-labs/oni-blue-dx` | **Primary**, built first |

**Both editions** include the everyday essentials: archive tools (zip, 7z, rar), USB
writer, image viewer, video player, text editor, calculator, disk tools, task manager,
a PDF reader (our own), the app stores and a **Security** app: your password, PIN,
fingerprints and security keys, auto-login, saved passwords and SSH keys (with your pick
of password manager: 1Password, Bitwarden, KeePassXC, GNOME Secrets or Proton Pass, and
their command lines for AI agents), the accounts on
this computer, and the firewall (on like Fedora's; a switch for SSH, LocalSend, Steam or your own game server, each one you can rename and edit). The Flathub apps come
with the installer, so they're there at first start, even offline, and update by
themselves. Steam and the rest are one click away in Bazaar. Tailscale isn't
in the image; `ujust install-tailscale` adds it from Tailscale's own repository.

**DX adds:** Podman and toolbox containers, virtual machines (QEMU, virt-manager and
virt-viewer), and Homebrew for
developer command-line tools. Docker and VS Code are planned. "DX" stands for *Developer Experience*.

DX is built *on top of* Oni Blue, so everything in the base edition is always in DX too.

**Graphics.** Each edition also comes with NVIDIA's own driver, for x86 PCs:

| Image | Graphics |
|---|---|
| `oni-blue-dx` | AMD and Intel, and NVIDIA on the open-source driver (slower in games). x86 and ARM |
| `oni-blue-dx-nvidia` | NVIDIA GTX 16, RTX 20 and newer: NVIDIA's driver (620 series) |
| `oni-blue-dx-nvidia-legacy` | NVIDIA GTX 900, GTX 10 and Titan V: NVIDIA's 580 driver, the last for these cards |

`ujust graphics` shows which one fits your PC and switches to it, keeping your files,
apps and settings. The NVIDIA images haven't been tried on a real NVIDIA card yet.

---

## What you get

<table>
<tr>
<td width="33%" valign="top">

### 🎨 Beautiful
A tiling desktop with a frosted-glass bar, colors that follow your wallpaper, and our own
wallpapers, fonts and comet logo. Hyprland and DMS: bar, launcher, notifications,
control center and lock screen. Press a shortcut and a small glowing *Wisp* tells you
what's opening, so a slow app never feels like a missed key. Touchpad swipes work like
a Mac's, and you pick what each one does in Settings. The **Wallpapers** app sorts your own
pictures for dark and light mode, in groups you make.

</td>
<td width="33%" valign="top">

### 🛟 Can't brick itself
Updates install in the background and apply on reboot. The last version stays in the
boot menu, and a bad boot rolls back on its own. Safe mode at the login screen starts a
clean desktop if your settings ever get in the way.

</td>
<td width="33%" valign="top">

### 🪟 Easy to switch to
Works with just a mouse or touchpad; shortcuts are there when you want them, familiar
from Windows and macOS, and **Your Style** makes keys, gestures and scrolling work like Windows,
a Mac or GNOME with one Save. Press `Super+Space` for our own launcher: apps, files, settings
and a calculator in one search. Quick settings (`Super+A`) has one sound row: volume, a right-click to mute, and
every speaker and microphone a click away. A task manager on `Ctrl+Shift+Esc`, an emoji panel on `Super+.`,
and an interactive welcome guide written for people who've never used Linux. The bar's
microphone and camera icons mute every microphone or turn the camera off (apps see black
and keep running).

</td>
</tr>
<tr>
<td width="33%" valign="top">

### 🧑‍💻 Ready for developers (DX)
Podman, toolbox containers, Homebrew, virt-manager for virtual machines, Node.js, uv and a C/C++ compiler for AI coding tools, and a terminal that's set up properly: Ghostty, fish, starship, zoxide, eza and a comet cursor trail.

</td>
<td width="33%" valign="top">

### 📦 Apps that update live
Bazaar for Flatpaks, Gear Lever for AppImages, Homebrew for CLI tools. Apps update
while you work and never need a full restart.

</td>
<td width="33%" valign="top">

### 🤖 AI-forward, x86 and ARM
The AI Tools app installs Claude Code, Codex, Hermes, Ollama and more, with their
desktop apps and code editors if you want them. One OS for regular PCs and ARM machines.

</td>
</tr>
</table>

---

## Built in: the browser picker

Work, personal, a client, a side project, school. Most of us live in several browser
profiles now, each with its own logins, tabs and history. And every link you click
lands in whichever one happened to be open last.

Oni Blue asks first. Click a link anywhere (chat, email, terminal, a PDF) and the
**browser picker** slides up with a card for every profile in every browser you have:
its own name, color and photo. Pick one with a click or a number key. That's it: the
link opens where it belongs, and the rest of your life stays out of the way.

- **Every browser, every profile.** GNOME Web (it comes with Oni Blue), and any browser
  you add from Bazaar: Firefox, Chrome, Brave, Chromium and more. Native or Flatpak.
  Found automatically.
- **Your web apps too.** Each profile's installed web apps sit under its card. In the
  app launcher they say which profile they open, like "Gmail · Work", so the two Gmails
  don't look the same.
- **Remembers when you want it to.** Press `R` and that site always opens in that
  profile. Press `Shift` with a number for a private window.
- **Or just copy it.** **Copy** (or `C`) puts the link on the clipboard instead of
  opening it. The link shows its site's icon, taken from what your browsers already
  saved, never fetched from the internet.
- **`Super+B` any time** to open a profile without a link.
- **No browser takes over.** When a browser makes itself the default, links still come
  to the picker, and that browser moves to the front. Rather send links straight to one
  browser? Turn off **Keep the picker as the default browser** in the picker's settings.
  Want no question at all? Picker settings → **Never ask**.

It's built for keeping things apart, on screen and in your head.

## How it works (the 60-second version)

Most Linux distros update by changing files on your running system, one package at
a time. If an update breaks halfway, you have a broken system.

Oni Blue is **image-based** (also called *atomic* or *immutable*):

1. Every night, GitHub builds a complete, fresh copy of the whole OS, like a snapshot.
2. Your computer downloads the new snapshot in the background.
3. On your next reboot, you're on the new version. The old one is still kept.
4. If something's wrong, choose the old version from the boot menu (hold Shift
   while the PC starts to see it). Done.

Your files in `/home` are completely normal and are never touched by updates.

---

## The decisions, and why we made them

### 1. Base: Fedora Silverblue, built the Universal Blue way (x86 and ARM)

| Option | What it is | Verdict |
|---|---|---|
| `bluefin-dx` | Bluefin (GNOME) + developer tools | ❌ x86 only. No ARM builds |
| `bluefin-dx:lts` | Bluefin on CentOS | ❌ Has ARM, but no Hyprland packages and an older kernel |
| **Fedora Silverblue + our own layers** | Fedora's atomic GNOME desktop, plus Universal Blue's Homebrew and our own setup | ✅ **Chosen.** x86 and ARM from one recipe |

Fedora Silverblue is Fedora's original atomic desktop: the same image-based updates
and boot-menu rollback as Bluefin (Bluefin is itself built on top of it).

On top, we add Universal Blue's Homebrew layer, **`ublue-os/brew`**: Homebrew set up for
an atomic system, upgrading itself daily. The rest is ours, following Bluefin's example
("build your own Bluefin", see [finpilot](https://github.com/projectbluefin/finpilot)):
our own `ujust` commands, app list, first-boot setup and updaters.

What Bluefin-DX adds, we add ourselves as we need it: Podman, toolbox, QEMU with
virt-manager and Fedora's free media codecs now; Docker and VS Code later. NVIDIA's own
driver comes in two extra x86 images built on DX, the way Bluefin and Bazzite do it:
Universal Blue's signed driver, and its Secure Boot key enrolled once at the first restart.

**The plan: add first, remove later.** GNOME was the fallback session at first. Since
2026-12-01 the login screen is DMS's own greeter (on greetd), and the GNOME desktop is
gone from the image. GNOME's apps and libraries that Oni Blue uses stay.

**About ARM laptops (Snapdragon X Elite and friends):** the image will build and be
tested for ARM from day one. Real hardware support on Snapdragon laptops is still
model by model in Linux (GPU, battery, webcam, sleep), so laptops get supported as
that matures.

**About Macs (Apple M chips):** planned for M1 and M2 Macs once the core is stable, as
separate images for both editions: `oni-blue-dx-asahi` (DX, first) and `oni-blue-asahi`.
Each is our ARM image with the Asahi Linux kernel and
graphics drivers, built on Fedora Asahi Remix (Fedora, like us). M3 and M4 support in
Asahi is still early. Macs install from inside macOS with Asahi's installer, so the
install path needs work first. Macs use a different memory page size than PCs, so a few
things differ there: x86 apps and Steam run through a translation layer.

### 2. Desktop: Hyprland + Dux Modular Shell

- **Hyprland** is the window manager: tiling, smooth animations, keyboard-driven.
- **DMS** is the "shell" on top: the bar, launcher, notifications, settings panels and
  theming. It's built on dux-qt-runtime (a Quickshell fork) and does most of what makes a desktop
  feel polished, in one maintained package.
- We use the **stable** DMS release channel, not the bleeding-edge `-git` one.

### 3. Build tool: a plain Containerfile

| Option | What it is | Verdict |
|---|---|---|
| **Plain Containerfile** | Write every build step yourself | ✅ **Chosen** |
| [BlueBuild](https://blue-build.org/) | Describe the OS in a simple `recipe.yml` | ❌ Dropped (2026-12-04) |

We started with BlueBuild in mind. As Oni Blue grew, most of the build became things
no ready-made module does: compiling Hyprland plugins for the title bars and
touchscreen gestures, our own checks, the live installer image and its ISO.
BlueBuild would still cover the easy parts (packages, repos, files, signing), which
already work. So we kept one plain `Containerfile` with small scripts in
`build_files/`: one tool fewer to break, and errors point straight at our own lines.

### 4. Apps and app stores

| Tool | For | Included? | Why |
|---|---|---|---|
| **Bazaar** | Flatpak apps | ✅ | Light, modern store. Bluefin's choice. |
| **Homebrew** | CLI and AI tools that run as you | ✅ | Runs Claude Code, Codex etc. on the host |
| **Toolbox** app | Building and testing with Fedora packages | ✅ (DX) | A Fedora container that shares your home; apps in it show in the launcher |
| **System Packages** | What you and your apps added with `dnf` | ✅ | `sudo dnf install` works at once and stays after a restart; this lists who added what |
| **Scheduled Tasks** | Commands at login, at start or on a schedule | ✅ | Fedora has no cron: this makes systemd timers, as you or as root, and runs or switches any timer on the PC |
| **Gear Lever** | `.AppImage` files | ✅ | Double-click AppImage downloads to install them |
| GNOME Software | Everything, incl. `.rpm` | ❌ | Heavy, and installing `.rpm` files on an atomic system is discouraged |

**Which kind of app is safest?** Flatpaks run in a sandbox, so they're the safest.
Homebrew tools and AppImages run like normal programs. Layered `.rpm` packages are
the riskiest on this kind of system, so we avoid them.

**What needs root comes from the system.** VPNs, drivers and other system services
run as root, so they come from a `ujust` command (`ujust install-tailscale`) or, if
there isn't one, `sudo dnf install`. Homebrew runs as you: when a formula's service
needs root, `brew` says so and offers the system way, and `sudo brew` explains why it
stops. You can still do it your way; Oni Blue just tells you the safer one first.

### 5. Updates: fresh *and* safe

Security patches come out constantly, so **the OS itself is never frozen**. Every
nightly build pulls the newest Fedora Silverblue, Homebrew layer and packages.

**What floats (always newest):**

| Piece | Source | How often |
|---|---|---|
| Base OS | Fedora Silverblue (`fedora-ostree-desktops/silverblue`) | Every nightly build |
| Homebrew layer | `ublue-os/brew` | Every nightly build |
| Fedora and app packages | Fedora, COPRs | Every nightly build |
| Hyprland, DMS | COPRs | Every nightly build |

**What's locked, and updated by a bot within days:**

| Piece | Why lock it |
|---|---|
| Build tools (GitHub Actions, the base layers we copy in) | Locking them is a *security* practice. It stops a hijacked tool from sneaking into our build. A bot (Renovate) updates them automatically. |
| Fedora major version (e.g. 45 → 46) | Big jumps happen on purpose, in their own tested change |

**How we keep broken builds away from you:**

1. **Tested before publishing.** Each build checks that the key packages and
   services are present and that the image passes `bootc container lint`. If any
   check fails, nothing is published and your PC stays on the last good version.
2. **Two channels.**
   - `:testing` is every passing nightly. For the VM and brave testers.
   - `:stable` is a `:testing` build that also booted in a VM. **Your PC uses this one.**
3. **Signed images.** The build signs each image and installs set up the check: your PC
   refuses an update we didn't sign, so a hacked download can't sneak in.
4. **Boot-menu rollback.** The previous version is always one reboot away.
5. **Automatic rollback.** If a new version fails its health checks on 3 boots in a
   row, your PC goes back to the previous one by itself (greenboot).
6. **Safe mode.** If your desktop settings break something, pick "Oni Blue (safe mode)"
   at the login screen: a clean desktop with Oni Blue's settings, yours untouched.
   `ujust reset-desktop` starts over (it keeps a backup).
7. **Dated versions.** Every build is also saved by date, so you can go back to any day.
8. **Failure alerts.** A failed nightly build sends an email, so nothing breaks silently.

**Why this works:** if a community repo breaks one night, the build simply fails.
You get yesterday's good image, and we get an email. This already happened once:
the very first build caught a retired Hyprland repo before anything was published.

### Apps update live, no restart

Updates come in two kinds:

| Kind | What's in it | How it updates |
|---|---|---|
| **The OS** (image) | Kernel, drivers, Hyprland, DMS, Ghostty, system services | Downloaded in the background, applied on your next restart. Safe to roll back |
| **Your apps** | Every Flatpak app (GNOME Web, Bazaar, Celluloid...), Homebrew tools, desktop apps from AI Tools | **Updated live, in the background. No computer restart.** At most, reopen the app |

**Where each app comes from:**

| App | Source | Updater |
|---|---|---|
| GNOME Web, Firefox, Brave and any other browser you add in Bazaar | Flathub | Our daily Flatpak update, automatically |
| Command-line tools you add with `brew` | Homebrew | Homebrew's daily upgrade, automatically |
| AI agents from the AI Tools app (Claude Code, Codex, Aider...) | Each maker's own installer | Each tool's own updater, or **Update** in the AI Tools app |
| Ollama (AI Tools app or `ujust install-ollama`) | Ollama's GitHub releases, checked against their checksums | Our daily updater, automatically |
| Bazaar, Celluloid, File Roller and every app you get in Bazaar (Steam, Zed...) | Flathub | Our daily Flatpak update, automatically |
| Desktop apps from the AI Tools app (Claude Desktop, ChatGPT, Grok Build...) | Each maker's download: Anthropic's, OpenAI's and Amp's signed packages, GitHub releases, the maker's own feed | Our daily updater, automatically (Factory and Hermes Desktop: their own) |
| Community tools in the AI Tools app, sent in by other people ([submit yours](community/README.md)) | The project's GitHub release, only the file Oni Blue approved | Our daily updater, once Oni Blue approves the new version |

When a running app was updated (for example Firefox), a notification says
*"Firefox was updated, reopen it to finish."* Your work and the computer stay as they are.

The browser was the main reason for this design: browser security fixes reach you
within hours, without ever restarting your computer.

### 6. Installing: a fast, offline ISO

- **Offline ISO.** The whole OS is inside the ISO, so installing is mostly copying
  to disk. No waiting on downloads.
- **Few questions.** Disk, encryption (and how it unlocks: by default your password at
  start-up, through the TPM chip when there is one, and a short PIN at the login screen;
  a recovery key at the end), your account
  and its picture (one of 72, a random one to start), your style (Windows, Mac or GNOME
  keys, and natural scrolling for the touchpad and the mouse apart), which of 53 extra wallpapers in
  seven styles to add (Oni Blue's own always come), Wi-Fi (optional) and your
  privacy: whether the bar shows the weather (find your city once, only when you press
  "Find my city now"; a city you type; or none) and what, if anything, this PC shares.
  Every sharing switch starts off. That's it.
- **No setup wizard.** You land straight in Hyprland + DMS.
- **First-boot downloads in the background.** A few Flatpak apps
  (Bazaar, Gear Lever...). The Wi-Fi you joined in the installer comes along; with no
  internet they wait and start the moment you connect.

The trade-off: the ISO is several GB. That only affects the download, not the install.

### 7. Self-protection: classic Linux problems, prevented

Some classic problems simply can't happen on an image-based system. The rest we guard
against on purpose.

**Already impossible by design:**

| Classic problem | Why it can't happen here |
|---|---|
| An update breaks halfway and the PC won't boot | The new version is prepared on the side and switched in all at once. The old one stays |
| The boot partition fills up with old kernels | Only the current and previous versions are kept, always |
| A bad driver or update ruins the system | Pick the previous version in the boot menu |
| Accidentally deleting system files | The system part is read-only |

**Disk full: four layers of protection**

1. **Emergency reserve.** A few GB of space is set aside in a placeholder file. If the
   disk gets critically full, it's released automatically, so the computer can still
   boot, log in and clean up.
2. **Early warnings.** A notification at 85%, 90% and 95% full, with a "Free up space"
   button that shows what's big (Disk Usage Analyzer / QDirStat) and offers safe cleanups.
3. **Automatic housekeeping.** Capped system logs, capped crash reports, old trash
   emptied after 30 days, and unused Flatpak runtimes, Homebrew downloads and container
   images (DX) cleaned up on a schedule.
4. **Updates check first.** An update is only downloaded if there's room for it, so a
   nearly full disk never leaves a half-prepared update.

**More guards:**

| Classic problem | Guard |
|---|---|
| New version boots but is broken | Health checks after boot. If they fail a few times, the PC rolls back to the previous version by itself |
| System freezes when RAM runs out | The desktop keeps memory of its own, so the pointer moves and `Ctrl+Shift+Esc` opens the task manager. When RAM and compressed swap (zram) are both full, the kernel closes one process within seconds instead of freezing, and the rest of that app keeps running. A notice says which app it was. Nothing is written to the disk |
| Filesystem slowly degrades | Monthly filesystem checkup (Btrfs scrub) runs in the background |
| Dying drive goes unnoticed | Disk health monitoring (SMART) warns you early |
| Power cut during an update | Updates are atomic: you boot either the old or the new version, never a mix. A UPS is supported out of the box |
| Clock wrong when dual-booting with Windows | Handled by the installer's dual-boot option |
| "One command fixes it" | `ujust clean-system` and `ujust check-health` |

---

## Install

> Early: the installer is new.

**New install:** get the ISO from the [download page](https://oniblue.onitsoga.com/download/)
(PCs with AMD, Intel or NVIDIA graphics, and ARM PCs; the newest build of each, with its
checksum), or build it with `scripts/make-iso.sh`. The page asks which computer and which
graphics, and picks the installer. Write the ISO to a USB stick and boot it. The installer asks for your
keyboard, the disk (encrypted by default), your account, extra wallpapers, Wi-Fi
(optional) and your privacy choices (all sharing starts
off). It starts copying the moment
you confirm, so most of the copy is done while you type your name and password. No
downloads. Nothing on your disks changes until you click **Erase and install**.

**Already on Bluefin, Aurora, Bazzite or another bootc system?** Switch over:

```bash
sudo rpm-ostree rebase ostree-image-signed:docker://ghcr.io/onitsoga-labs/oni-blue-dx:stable
```

Reboot, and you're on Oni Blue DX. With an NVIDIA card, use `oni-blue-dx-nvidia` (GTX 16,
RTX 20 and newer) or `oni-blue-dx-nvidia-legacy` (GTX 900 and GTX 10) in place of
`oni-blue-dx`. `ostree-image-signed` makes updates follow the image's signature policy,
which checks our signature. Switching back works the same way.

---

## Testing in a virtual machine

For development: build the image and boot it in a VM before anyone gets it.

**You need:** podman, QEMU/KVM, UEFI firmware, socat and virt-viewer. Oni Blue DX ships all
of them, so you can build and test Oni Blue on Oni Blue. On NixOS, the firmware comes from
nixpkgs automatically; add `virtualisation.podman.enable = true;` and `virt-viewer` (in
`environment.systemPackages`) to your config and rebuild. Without virt-viewer, the VM opens
in QEMU's own window instead.

**No password needed.** Everything runs as you: rootless podman builds the image, and
[bcvk](https://github.com/bootc-dev/bcvk) makes the disk from inside the image itself.

```bash
scripts/test-vm.sh
```

That one command builds the image, turns it into a VM disk
(`output/qcow2/disk.qcow2`), and boots it. To boot the
last disk again without rebuilding, run `scripts/test-vm.sh --boot`.

Test login: `oni` / `oni`. This throwaway account lives in a test-only layer that
`scripts/make-disk.sh` adds for the VM disk (`scripts/vm-test-layer/`). The published
image and real installs never have it. The test VM logs `oni` in to Hyprland by itself;
log out to see the login screen.

The steps also run on their own: `scripts/build.sh`, `scripts/make-disk.sh`,
`scripts/run-vm.sh`. `scripts/build.sh` also repacks the image into package-sized
layers, as CI does before publishing (`scripts/rechunk.sh`; `ONI_RECHUNK=0` skips it,
and `scripts/test-vm.sh` skips it unless you set `ONI_RECHUNK=1`).

**Check everything at once:** with the VM running and `oni` logged in to Hyprland, run
`scripts/vm-check.sh`. It runs the image's self-test (a PASS/FAIL list for boot health,
the splash, self-protection, Homebrew, the emoji picker and more) and saves
screenshots of the desktop, launcher, emoji picker and quick settings to
`output/vm-shots/`. On any Oni Blue PC, `sudo /usr/libexec/oni-blue/self-test` runs the
same checks.

**README pictures:** `scripts/readme-shots/run.sh` retakes every picture in
`docs/images/showcase/` from the test VM at 2560 × 1600 (docs/MAINTAINING.md → README pictures).

**The quick loop.** Most changes never need the installer ISO:

1. Test what you can offline first, in seconds: `scripts/test-gtk/run.sh`,
   `scripts/test-wallpapers/run.sh`, `scripts/test-titlebars/run.sh`,
   `bun scripts/test-launcher.js`.
2. A small fix (a script, a plugin's QML, a config file) goes straight into the running
   test VM: `scripts/vm-push.sh system_files/<path> ...` (or `--changed` for every
   changed file; `--restart dms|hypr|all` to reload). It takes seconds and lasts until
   the VM restarts.
3. Run every VM check with no typing: `scripts/vm-checks/run.sh` first waits for the VM
   step by step (`scripts/vm-ready.sh`), then prints each check as it finishes and one
   PASS/FAIL summary (the slow ones run only by name: the list is at the top of `run.sh`).
   `scripts/vm-stop.sh` stops the VM (forced after 15 s).
4. After a rebuild, update the running VM instead of making a new disk:
   `ONI_RECHUNK=0 scripts/build.sh && scripts/vm-update.sh`. The VM reads only the
   layers that changed and restarts into them, keeping the account and its settings:
   about 3½ minutes from a one-line change to the desktop, where a new disk takes
   about 9 minutes before it even boots.
5. A new disk (`scripts/test-vm.sh`) when you test a first boot or first login, and at
   the end of a batch. Build the ISO only when `installer/` changes, or before writing
   a USB stick.
6. A fresh install with no typing, for installer work:
   `VM_NOGL=1 VM_AUTOINSTALL=scripts/autoinstall.example.json scripts/run-vm.sh`. The
   wizard clicks through with those answers, and the installed test system logs `oni`
   in by itself. Only a VM can pass the answers (QEMU's firmware config), so a real
   install never does this. Offline: `scripts/test-autoinstall/run.sh`.

The VM matches your PC: x86 on Intel/AMD, ARM on ARM (for example an Ampere or
Snapdragon machine). The same scripts work on both.

**Try the installer:** build the ISO, then boot it in a VM with an empty disk:

```bash
scripts/make-iso.sh
```

```bash
scripts/run-vm.sh --iso
```

`make-iso.sh` needs no password either. The image builder needs root, so it runs as
root inside a throwaway VM of the image (bcvk again). The ISO is a live Oni Blue with our
own install wizard; `make-iso.sh --anaconda` builds Fedora's Anaconda installer instead
(settings in `disk_config/iso.toml`). Neither has a test user: you make your account in
the installer. The installed system takes its updates from
`ghcr.io/onitsoga-labs/oni-blue-dx:stable`. The ISO lands at `output/iso/install.iso`. The
test install goes to `output/iso/target.qcow2`; after it, the same `--iso` command boots
the installed disk.

Options for `run-vm.sh`, put before the command:

| Option | What it does |
|---|---|
| `VM_NOGL=1` | No GPU acceleration, so QEMU's `screendump` works |
| `VM_HEADLESS=1` | No window; drive the VM through its monitor socket |
| `VM_RES=2560x1600` | The screen size the VM reports |
| `VM_SOCKETS=output/<name>` | Its own monitor and serial sockets, so two VMs never mix up keys |
| `VM_NONET=1` | No network, like a laptop with no Wi-Fi set up |
| `VM_AUTOINSTALL=answers.json` | A fresh test install from the ISO with no typing (example: `scripts/autoinstall.example.json`) |
| `VM_TPM=1` | A TPM 2.0 chip (swtpm), to test the password through the chip |
| `VM_SECUREBOOT=1` | Secure Boot on, with Microsoft's keys, as on a PC from a shop |
| `VM_ISO=<file>` | Boot that ISO instead of `output/iso/install.iso`, such as one from the download page |
| `VM_ARCH=aarch64` | An ARM PC, emulated on an x86 PC: many times slower, for booting the ARM installer |

The VM opens in virt-viewer's window. Your cursor moves in and out freely, because the
VM gets a USB tablet as its mouse. While the window has focus, every key goes to the VM,
Super shortcuts too; press Ctrl+Alt to get your keys back. **Send key** in its menu sends
Ctrl+Alt+F3 and the like. Closing the window turns the VM off. `VM_GTK=1` uses QEMU's own
window instead (there, Ctrl+Alt+G sends every key to the VM).

**Idle memory:** copy `scripts/vm-mem-report.sh` into `output/vmshare/`, then inside an
installed VM run `sudo mount -t 9p oniout /mnt && sudo bash /mnt/vm-mem-report.sh`. It
writes a report of used RAM and what uses it back to that folder. See
docs/MAINTAINING.md → Idle memory.

**Quick check without a disk (Oni Blue DX):** `bcvk`, the bootc project's VM tool,
boots an image straight from container storage in a few seconds, on x86 and ARM, with
no disk to build and no password:

```bash
ujust test-image localhost/oni-blue-check
```

It opens a terminal inside the running VM. Use it for fast checks of services and
files. Use `scripts/test-vm.sh` when you want to see the desktop.

---

## Repo layout

| Path | What's inside |
|---|---|
| `Containerfile` | The image definition |
| `branding/` | Logo, wordmark, wallpapers and the brand guide (`BRAND.md`) |
| `docs/` | Welcome guide, feature list, releases, branding notes and the maintainer guide (`MAINTAINING.md`) |
| `build_files/` | Build script and package list |
| `system_files/` | Files copied straight into the OS, like the default Hyprland config |
| `nvidia/` | The NVIDIA images: NVIDIA's driver on top of DX, and their own files |
| `installer/` | The live installer: its wizard and the files it adds to the OS image |
| `disk_config/` | bootc-image-builder settings (for ISO and disk builds) |
| `community/` | AI tools other people submitted, and [how to submit yours](community/README.md) |
| `scripts/` | Build, disk and VM test scripts |
| `web/` | The website, [oniblue.onitsoga.com](https://oniblue.onitsoga.com) (docs/WEBSITE.md) |
| `.github/workflows/` | Nightly build automation and the installer ISO upload |

---

## Roadmap

What's being worked on, what's next and what just landed are on the
[public board](https://kanbanmcp.com/p/YNzpQvCO-lysbChy5rZUE2okrL3gRaj9FBRagKDs-Oc?layout=rows&empty=hide): a
read-only copy of the board we work from, with every card and question.

- [x] First scaffold, public repo
- [x] Fedora Silverblue base, Oni Blue DX first
- [x] x86 and ARM builds, every night
- [x] Hyprland + DMS working, GNOME as fallback
- [x] Bazaar, Homebrew, Gear Lever, GNOME Web as the one browser that comes with it
- [x] Join Wi-Fi in the installer (browsers: you add your own from Bazaar)
- [x] Boot test before publishing, `:testing` and `:stable` channels
- [x] Own identity: name, logo, wordmark, splash and wallpapers
- [x] Trim GNOME: DMS's own login screen, no GNOME desktop, safe mode instead
- [x] A short PIN to log in and unlock the screen after the disk password; the password always works
- [x] Image signing
- [ ] Offline installer ISO, with install time measured
- [x] One password for the disk and the account, through the TPM chip, with a recovery key
- [ ] NVIDIA images and an ARM installer, built every night (not yet tried on a real NVIDIA card or ARM PC)
- [ ] Second edition: Oni Blue (no developer tools)
- [ ] Apple M1/M2 Macs via Asahi Linux, both editions (`oni-blue-dx-asahi`, `oni-blue-asahi`)

---

## FAQ

**Is this a new distro?** Sort of. It's Fedora Silverblue underneath. We change
the desktop and defaults, and Fedora and Universal Blue do the heavy lifting.

**Can I install normal Linux apps?** Yes. Flatpaks through Bazaar, AppImages through
Gear Lever, CLI tools through Homebrew, and Fedora packages in a toolbox container (the
Toolbox app). Things that need root, like a VPN, come from a `ujust` command or
`sudo dnf install`.

**What if an update breaks something?** Reboot, hold Shift to see the boot menu, and
pick the previous version. Then tell us in Issues.

**How is this different from other Hyprland setups?** Most are install scripts on a
traditional distro with package-by-package updates. Oni Blue gives you a polished
Hyprland desktop on an image-based system that's much harder to break.

## Credits

<div align="center">

**Oni Blue stands on the work of a lot of generous people.** Thank you. 💙

</div>

#### 🧱 Foundation
| | |
|---|---|
| [Fedora Silverblue](https://fedoraproject.org/atomic-desktops/silverblue/) | The base system: `quay.io/fedora-ostree-desktops/silverblue` and `registry.fedoraproject.org/fedora` |
| [Universal Blue](https://universal-blue.org/) | The image-based way of doing all this, and Homebrew for atomic systems (`ghcr.io/ublue-os/brew`) |
| [Bluefin](https://projectbluefin.io/) | The example we follow, and finpilot, its "build your own" template |
| [bootc](https://github.com/bootc-dev/bootc) and [bcvk](https://github.com/bootc-dev/bcvk) | Bootable containers, and the VM tool our tests use |
| [rpm-ostree](https://github.com/coreos/rpm-ostree) | Repacks each build into package-sized layers, for smaller installs and updates |
| [bootc-image-builder](https://github.com/osbuild/bootc-image-builder) and [Anaconda](https://github.com/rhinstaller/anaconda) | Turn the image into the installer ISO (`quay.io/centos-bootc/bootc-image-builder`), and the installer on it |
| [Universal Blue's akmods](https://github.com/ublue-os/akmods) | NVIDIA's driver for the NVIDIA images, built for Fedora's kernel and signed with Universal Blue's key (`ghcr.io/ublue-os/akmods-nvidia-open` and `ghcr.io/ublue-os/akmods-nvidia-lts`), with their install script and Secure Boot key. We enroll it the way Bazzite and Bluefin do |
| [negativo17's NVIDIA packages](https://negativo17.org/nvidia-driver/) by Simone Caronni | The NVIDIA driver packages inside those images (NVIDIA's own license for the driver; the open kernel modules are MIT/GPL-2.0) |
| [NVIDIA Container Toolkit](https://github.com/NVIDIA/nvidia-container-toolkit) | Lets containers use the NVIDIA card, on the NVIDIA images (Apache-2.0, from NVIDIA's repository) |

#### 🪟 Desktop
| | |
|---|---|
| [Hyprland](https://hyprland.org/) | The window manager, packaged in [nett00n's COPR](https://copr.fedorainfracloud.org/coprs/nett00n/hyprland/). Title bars: hyprbars from [hyprland-plugins](https://github.com/hyprwm/hyprland-plugins), which we build with four small patches |
| [hyprgrass](https://github.com/horriblename/hyprgrass) by Ching Pei Yang, with [wf-touch](https://github.com/WayfireWM/wf-touch) | Touchscreen gestures: three and four fingers on the screen do what they do on the touchpad. We build it for our Hyprland (BSD-3-Clause; wf-touch MIT; parts Apache-2.0 from AOSP) |
| [Dux Modular Shell](https://github.com/duxlabs-dev/dux-shell) | The bar, launcher, notifications and settings, from [Dux Labs' COPRs](https://copr.fedorainfracloud.org/coprs/duxlabs/dms/) ([and this one](https://copr.fedorainfracloud.org/coprs/duxlabs/dux-repo/)) |
| [dux-qt-runtime](https://github.com/duxlabs-dev/dux-qt-runtime) | Dux Labs' Quickshell fork, built as a library: DMS, the login screen and Files run on it (same COPRs) |
| [Dux Files](https://github.com/duxlabs-dev/dux-files) | The file manager, and every app's open and save dialog, from the same COPRs |
| [ImageMagick](https://imagemagick.org/) and [LibRaw](https://www.libraw.org/) | Photoshop, GIMP and camera RAW thumbnails in Files (Fedora packages) |
| [RPM Fusion](https://rpmfusion.org/) | `ujust install-codecs` adds its `libavcodec-freeworld` (H.264 and HEVC) on your PC; never in the image |
| [DMS Greeter](https://github.com/duxlabs-dev/dux-greeter) and [greetd](https://sr.ht/~kennylevinsen/greetd/) | The login screen: DMS's greeter (from the Dux COPR) on greetd, the login manager by Kenny Levinsen (Fedora) |
| [pam-u2f](https://github.com/Yubico/pam-u2f) by Yubico and [fprintd](https://fprint.freedesktop.org/) | Security keys and fingerprints for the lock and login screens (Fedora) |
| [zram-generator](https://github.com/systemd/zram-generator) from systemd and [uresourced](https://gitlab.freedesktop.org/benzea/uresourced) by Benjamin Berg | Compressed swap in RAM, and memory kept for the desktop when RAM runs out (Fedora packages; MIT and LGPL-2.1-or-later) |
| [xembedsniproxy](https://invent.kde.org/plasma/plasma-workspace/-/tree/master/xembed-sni-proxy) from KDE Plasma ([mirror](https://github.com/KDE/plasma-workspace)) | Shows old X11 apps' tray icons (Wine, Java) in the DMS tray; we build just this part of plasma-workspace (GPL-2.0-or-later and LGPL-2.1-or-later) |
| [adw-gtk3](https://github.com/lassekongo83/adw-gtk3) | The GTK 3 theme that makes older apps (virt-manager and others) follow dark and light mode and the DMS colors |
| [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell) | The shell DMS grew from, and its plugin ecosystem |
| [Quickshell](https://quickshell.org/) and [matugen](https://github.com/InioX/matugen) | What our own windows (Wallpapers, Security, the browser picker...) are built with, and wallpaper colors |
| [DMS UPS Monitor](https://github.com/acmagn/DMS-UPS-Monitor) by acmagn | Oni UPS, our battery-backup widget, grew from it and keeps parts of its code (MIT) |
| [Color Picker](https://github.com/bernardopg/color-picker-dms) by bernardopg | The idea behind Oni Color Picker (`Super+Shift+C`) |
| [hyprpicker](https://github.com/hyprwm/hyprpicker) and [OKLab](https://bottosson.github.io/posts/oklab/) by Björn Ottosson | Picking a color from the screen, and the OKLCH color math |
| [slurp](https://github.com/emersion/slurp) by Simon Ser | "Click a window" in the Title bars tab: it outlines the window under the pointer (MIT) |
| [uwsm](https://github.com/Vladimir-csp/uwsm) | Starts the session and every app as systemd units |
| [ddcutil](https://www.ddcutil.com/) by Sanford Rockowitz | Its udev rule (the rule only, not the program) lets the brightness slider reach desktop monitors over DDC/CI |
| [Open-Meteo](https://open-meteo.com/), [BeaconDB](https://beacondb.net/) and [GeoClue](https://gitlab.freedesktop.org/geoclue/geoclue) | The forecast, and where you are for it and for night light's sunset, when you choose that in setup |

#### 🧰 Apps and terminal
| | |
|---|---|
| [GNOME Web (Epiphany)](https://apps.gnome.org/Epiphany/) | The one browser that comes with Oni Blue (from Flathub, so you can uninstall it); any other browser you add yourself from Bazaar |
| [Chromium](https://www.chromium.org/) | The open-source base of Chrome, Edge, Brave and other browsers you may add; the browser picker knows them |
| [Ghostty](https://ghostty.org/) | The terminal. Cursor trail from [ghostty-cursor-shaders](https://github.com/sahaj-b/ghostty-cursor-shaders) by Sahaj Bhatt |
| [xdg-terminal-exec](https://github.com/Vladimir-csp/xdg-terminal-exec) | Opens your default terminal for apps that need one, by Vladimir Kudrya (Fedora package) |
| [fish](https://fishshell.com/), [starship](https://github.com/starship/starship), [zoxide](https://github.com/ajeetdsouza/zoxide), [eza](https://github.com/eza-community/eza), [bat](https://github.com/sharkdp/bat), [fzf](https://github.com/junegunn/fzf), [ripgrep](https://github.com/BurntSushi/ripgrep), [fd](https://github.com/sharkdp/fd), [micro](https://micro-editor.github.io/), [fastfetch](https://github.com/fastfetch-cli/fastfetch), [chafa](https://hpjansson.org/chafa/) (draws the text logo at build time) | The shell and its tools, and the terminal logo |
| [Bazaar](https://github.com/bazaar-org/bazaar), [Gear Lever](https://github.com/mijorus/gearlever), [Homebrew](https://brew.sh/) | Getting apps |
| [PancakeSlicer](https://github.com/ZimengXiong/PancakeSlicer) | A 3D-printing slicer based on OrcaSlicer. Oni Blue doesn't ship it: `pancakeslicer-cli` runs the command line and MCP server inside the AppImage you add, so AI agents can slice with it (AGPL) |
| [spacenavd](https://github.com/FreeSpacenav/spacenavd) by John Tsiombikas | Reads a 3Dconnexion SpaceMouse and hands its moves to Blender, FreeCAD and other 3D apps; starts only when one is plugged in (Fedora package, GPL-3.0) |
| [Solaar](https://github.com/pwr-Solaar/Solaar) by Daniel Pavel, Peter F. Patel-Schneider and contributors | Logitech mouse buttons, thumb-button gestures and settings, from Flathub with `ujust mouse logitech`; the image carries its udev rule (`solaar-udev`, Fedora package, GPL-2.0) |
| [libratbag](https://github.com/libratbag/libratbag) and [Piper](https://github.com/libratbag/piper) | Buttons, DPI and lights of gaming mice: ratbagd in the image (Fedora package, MIT), Piper from Flathub with `ujust mouse gaming` (GPL-2.0) |
| [Blender](https://www.blender.org/), [ROCm](https://github.com/ROCm/ROCm) by AMD, [Intel's compute runtime](https://github.com/intel/compute-runtime) | `ujust blender-gpu`: blender.org's own Blender in a toolbox container with Fedora's HIP runtime (AMD) or Level Zero (Intel), so Blender renders with the graphics card. None of them ship in the image (GPL-2.0+, MIT) |
| [Voxtype](https://github.com/peteonrails/voxtype) | Dictation with `Alt+Space`: Voxtype's own Fedora package, trimmed to its CPU build, turns speech into text on your PC (MIT) |
| [faster-whisper](https://github.com/SYSTRAN/faster-whisper) and [Piper](https://github.com/OHF-Voice/piper1-gpl) | Hermes Agent's voice: the AI Tools app adds them to Hermes when it installs it, through Hermes's own package manager, with a public-domain voice (LJSpeech, or Thorsten for German) |
| [rbw](https://github.com/doy/rbw), [pass](https://www.passwordstore.org/), [gopass](https://github.com/gopasspw/gopass), [lastpass-cli](https://github.com/lastpass/lastpass-cli) | Password managers' command lines for apps and AI agents (Fedora packages). Bitwarden's own polkit file ([bitwarden/clients](https://github.com/bitwarden/clients)) ships unchanged, so its Flatpak can unlock with your system password (GPL-3.0) |
| [Ollama](https://github.com/ollama/ollama) | Runs AI models on your PC: the AI Tools app and `ujust install-ollama` fetch Ollama's own build from its releases (MIT) |
| The AI Tools app's assistants, agents, agent managers, apps and editors: [Hermes](https://github.com/NousResearch/hermes-agent), [OpenClaw](https://github.com/openclaw/openclaw), Grok Bot, Nubo Bot, [ZeroClaw](https://github.com/zeroclaw-labs/zeroclaw), [nanobot](https://github.com/HKUDS/nanobot), [Moltis](https://github.com/moltis-org/moltis), Claude Code and Claude Desktop, [Codex](https://github.com/openai/codex) and ChatGPT, Antigravity and Antigravity IDE, Grok Build, [Copilot](https://github.com/features/copilot), Amp, [OpenCode](https://github.com/anomalyco/opencode), Droid and Factory, [Goose](https://github.com/aaif-goose/goose), [Qwen Code](https://github.com/QwenLM/qwen-code), [T3 Code](https://github.com/pingdotgg/t3code), [Kimi Code](https://github.com/MoonshotAI/kimi-code), [Kilo](https://github.com/Kilo-Org/kilocode), Devin and Devin Desktop, Kiro, [Zed](https://github.com/zed-industries/zed), Muse Code, [Crush](https://github.com/charmbracelet/crush), [Aider](https://github.com/Aider-AI/aider), [Herdr](https://github.com/herdrdev/herdr), [Agent Deck](https://github.com/asheshgoplani/agent-deck), [Claude Squad](https://github.com/smtg-ai/claude-squad), [CCManager](https://github.com/kbwo/ccmanager), [Emdash](https://github.com/generalaction/emdash), LM Studio and [its lms](https://github.com/lmstudio-ai/lms), and Proton Pass's [pass-cli](https://github.com/protonpass/pass-cli) | Each comes from its maker when you pick it; none ship in the image. Their links, licenses and what they need are in the AI Tools app |
| [lobe-icons](https://github.com/lobehub/lobe-icons) by LobeHub, [Simple Icons](https://github.com/simple-icons/simple-icons) | Most of the AI tool logos in the AI Tools app (MIT, CC0); the rest come from each tool's own repository or site. Each logo belongs to its maker ([the list](system_files/usr/share/oni-blue/ai-tools-app/logos/README.md)) |
| [steam-devices](https://github.com/ValveSoftware/steam-devices) by Valve | The rules that let Steam (from Bazaar) use game controllers and VR headsets (Fedora package, MIT) |
| [nftables](https://netfilter.org/projects/nftables/) and [polkit](https://github.com/polkit-org/polkit) | The firewall's rules, and the password prompt the Security app's Firewall page changes them through (Fedora packages) |
| [ZBar](https://github.com/mchehab/zbar), [GStreamer](https://gstreamer.freedesktop.org/) and [PipeWire](https://pipewire.org/) | The installer's Wi-Fi QR scan: PipeWire and GStreamer bring the camera's picture, and ZBar reads the code (Fedora packages, LGPL) |
| [tpm2-tools](https://github.com/tpm2-software/tpm2-tools) | Sets and uses the TPM chip's lockout password, so nobody resets its count of wrong passwords |
| [QEMU](https://www.qemu.org/), [libvirt](https://libvirt.org/), [virt-manager and virt-viewer](https://virt-manager.org/), [SPICE](https://www.spice-space.org/) and [swtpm](https://github.com/stefanberger/swtpm) | Virtual machines in DX, and the window our VM tests open in |
| [Celluloid](https://celluloid-player.github.io/), GNOME's [Image Viewer](https://apps.gnome.org/Loupe/), [Text Editor](https://apps.gnome.org/TextEditor/), [Calculator](https://apps.gnome.org/Calculator/), [Camera](https://apps.gnome.org/Snapshot/), [File Roller](https://gitlab.gnome.org/GNOME/file-roller) and [Disk Usage Analyzer](https://apps.gnome.org/Baobab/), [Akizip](https://github.com/AkiZip/AkiZip), [Impression](https://gitlab.com/adhami3310/Impression), [Flatseal](https://github.com/tchx84/Flatseal), all from [Flathub](https://flathub.org/) | Everyday apps. The installer stick carries them, with their GNOME and Freedesktop runtimes |
| [PDF.js](https://mozilla.github.io/pdf.js/) by Mozilla, inside WebKitGTK | PDF Viewer, Oni Blue's own PDF reader |
| [WebKitGTK](https://webkitgtk.org/) and [libadwaita](https://gitlab.gnome.org/GNOME/libadwaita) | The welcome guide's window: Fedora's own web engine, so it opens before any browser |
| [Unicode emoji data](https://unicode.org/emoji/), [CLDR](https://cldr.unicode.org/) and [wtype](https://github.com/atx/wtype) | The emoji picker: every emoji, everyday search words, and typing them in |
| [QDirStat](https://github.com/shundhammer/qdirstat), [NUT](https://networkupstools.org/), [greenboot](https://github.com/fedora-iot/greenboot) | Disk space, battery backups, boot health |

#### 🎨 Type and art
| | |
|---|---|
| [Outfit](https://github.com/Outfitio/Outfit-Fonts) by the Outfit Project Authors and [Plus Jakarta Sans](https://github.com/tokotype/PlusJakartaSans) by the Plus Jakarta Sans Project Authors | The wordmark: Outfit for the name, Plus Jakarta Sans for the tag (OFL) |
| [Atkinson Hyperlegible Next and Mono](https://www.brailleinstitute.org/freefont/) by the Braille Institute of America | The desktop's text, code and terminal fonts, and the welcome guide's, made for easy reading (OFL) |
| [IBM Plex Sans](https://github.com/IBM/plex) by IBM | Display text such as the clock and the welcome guide's headings, in its Light weight (OFL) |
| [Astro](https://astro.build), [marked](https://github.com/markedjs/marked) and [opentype.js](https://github.com/opentypejs/opentype.js) | The website is built with them; opentype.js draws the text on its link preview pictures (MIT) |
| [Inter](https://rsms.me/inter/), [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Fira Code](https://github.com/tonsky/FiraCode) | Title bar glyphs and the boot menu (Inter), more code fonts |
| [Google Sans Flex and DM Serif Display](https://github.com/google/fonts) | DMS's own default fonts, from Google Fonts (one pick away in DMS Settings) |
| [Bibata cursors](https://github.com/ful1e5/Bibata_Cursor) | The mouse cursor, by Abdulkaiz Khatri |
| [Papirus icons](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme) | App, folder and tray icons: Papirus-Dark in dark mode, Papirus-Light in light mode, by the Papirus Development Team (GPL-3.0) |
| [Material Symbols](https://fonts.google.com/icons) | Icons across DMS and our tools |
| [Phosphor Icons](https://github.com/phosphor-icons/web) | The thin glyphs on the title bar buttons, and the duotone icons in the installer, the Your Style app, the launcher and on the browser picker's buttons, by Helena Zhang and Tobias Fried (MIT) |


<div align="center">
<sub>Oni Blue's own logo, wordmark and wallpapers are made in this repo (<code>branding/</code>).
Each project above keeps its own license. Missing someone? <a href="https://github.com/Onitsoga-Labs/oni-blue/issues">Tell us</a>.</sub>
</div>
