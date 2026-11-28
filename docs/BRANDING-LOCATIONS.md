# Where the logo shows up

Every place a Fedora logo can appear, what Oni Blue puts there, and where it stands.
Which logo file to use where comes from [`branding/BRAND.md`](../branding/BRAND.md).
Update this list whenever a new spot turns up.

Status: ✅ done and checked in the VM · 🟡 done, not checked by eye · ❌ still Fedora · 🎬 animation to build · ➖ leave as is

## Desktop (Hyprland + DMS)

| Place | What it shows now | Source | Our version | Status |
|---|---|---|---|---|
| Launcher button (bar, top left) | Comets mark (no ring or ticks), vector, tinted with the DMS accent color | DMS bar widget `launcherLogoCustomPath` + `launcherLogoColorOverride: primary` in skel `settings.json` | `oni-blue-comets-white.svg`, picked from mock-ups on 2026-11-27 | 🟡 |
| Lock screen user card | Comets mark, tinted by DMS | DMS `SystemLogo` (patched at build time, see below) | `oni-blue-comets-white.svg` | 🟡 |
| Control center user card | Comets mark, tinted by DMS | DMS `SystemLogo` (patched) | `oni-blue-comets-white.svg` | 🟡 |
| Process list header | Comets mark, tinted with the accent | DMS `SystemLogo` (patched) | `oni-blue-comets-white.svg` | 🟡 |
| Launcher button in "OS" mode | Comets mark | DMS `SystemLogo` (patched) | `oni-blue-comets-white.svg` | 🟡 |
| Wallpapers | Oni Blue scenes; "mark" has the logo | `/usr/share/backgrounds/oni-blue/` | Done | 🟡 |

The four DMS spots share one fix, done in `build_files/build.sh`: DMS `SystemLogo.qml` is patched at
build time so `LOGO=oni-blue` wins over the Fedora glyph (DMS already does this for CachyOS). The
build fails if a DMS update changes that file. `ID=fedora` stays: toolbox, dnf and app installers check it.

**Desktop rule (owner, 2026-11-27):** use full-detail marks only. The simplified `oni-blue-small-*`
files lose the ticks and comet cut-outs, so the desktop doesn't use them. Small tinted spots use the
comets mark (`branding/logo/build_comets.py`): the knockout's comets and open centre, no ring or ticks.
DMS tints it with one color, so the centre takes the accent too.

## GNOME fallback session and system apps

| Place | What it shows now | Source | Our version | Status |
|---|---|---|---|---|
| Settings → About ("About this computer") | Oni Blue app icon | `LOGO=oni-blue` in os-release → hicolor `oni-blue` | Full-color app icon | 🟡 |
| App menus, `start-here` icon (hicolor) | Oni Blue app icon | `icons/hicolor/*/places/start-here.*` | Full-color app icon | 🟡 |
| `fedora-logo-icon` (anything that asks by name) | Oni Blue app icon | `icons/hicolor/*/apps/fedora-logo-icon.*` | Full-color app icon | 🟡 |
| Symbolic logo (theme-recolored) | Oni Blue small mark | `icons/hicolor/symbolic/apps/oni-blue-symbolic.svg` | Small mark, one color | 🟡 |
| GNOME background | Procession pair | dconf `20-oni-blue-background` | Done | 🟡 |
| Old Bluecurve theme menu icons (`start-here`, `kmenu`, `gnome-main-menu`, `icon-panel-menu`) | Oni Blue app icon | `icons/Bluecurve/*/apps/` from `fedora-logos` | Full-color app icon | 🟡 |
| KDE Oxygen `start-here-kde-fedora` | Fedora logo | `oxygen/*/places/` | ➖ KDE only, not shipped as a desktop | ➖ |
| Installer icon `org.fedoraproject.AnacondaInstaller` | Fedora installer | hicolor and oxygen | Replace when we ship our own installer (ISO) | ❌ |
| GNOME Online Accounts "Fedora" provider | Fedora logo | `goa-account-fedora.svg` | ➖ It is the Fedora account service, so the logo is correct | ➖ |
| Software catalog icons (`swcatalog/icons/fedora/`) | Package icons | appstream data | ➖ Icons of other apps, not our logo | ➖ |

## Before the desktop

| Place | What it shows now | Source | Our version | Status |
|---|---|---|---|---|
| Login screen (GDM) logo | White knockout | `pixmaps/fedora-gdm-logo.png` | White knockout, 64 px | 🟡 |
| Boot splash (Plymouth) | Oni Blue theme on the night background | `oni-blue` script theme in the initramfs; `rhgb quiet` from `/usr/lib/bootc/kargs.d/10-oni-blue-splash.toml` | Built and previewed in a browser, not yet booted | 🟡 |
| Boot animation | Centre opens, ticks fly out, ring draws, ticks light in turn, comets spin up to cruise | `oni-blue.script`, pieces from `build_files/render-plymouth.py` | **Boot** motion from BRAND.md | 🟡 |
| Shutdown / restart animation | Comets land "now" on top, then the mark folds back in | `oni-blue.script` | **Shutdown** motion. Disk passwords use **Needs attention** (brake, ticks lit) | 🟡 |
| Firmware logo during boot | PC maker's logo (TianoCore in the VM) | UEFI firmware (BGRT) | ➖ Belongs to the hardware | ➖ |
| Boot menu (GRUB) entries | "Oni Blue DX (Fedora 45)" text | os-release `PRETTY_NAME` | Done (text only, no theme) | 🟡 |

## Animations (from BRAND.md "Motion")

None are built yet. Each needs its own work in the place that owns it.

| Motion | Where | Owner | Status |
|---|---|---|---|
| Boot, spin-up finish | Boot splash | Plymouth theme (script) | 🟡 |
| Shutdown, needs attention | Shut down, restart, disk password | Plymouth theme | 🟡 |
| Drift, unlock | Lock screen | DMS lock screen (QML) | 🎬 |
| Sleep | Suspend | DMS lock screen | 🎬 |
| Update step, rollback, needs attention | Update notices | Oni Blue update tool (not built) | 🎬 |
| AI thinking | AI assistant | AI tools (not built) | 🎬 |
| Hover | Launcher button | DMS bar (custom widget) | 🎬 |

## Still missing as files

- Wordmark and lockup (logo + "Oni Blue"). Fedora's wide wordmark slots show the square mark until then.
- favicon.ico and social preview image.
