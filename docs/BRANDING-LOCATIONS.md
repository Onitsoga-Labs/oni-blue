# Where the logo shows up

Every place a Fedora logo can appear, what Oni Blue puts there, and where it stands.
Which logo file to use where comes from [`branding/BRAND.md`](../branding/BRAND.md).
Update this list whenever a new spot turns up.

Status: ✅ done and checked in the VM · 🟡 done, not checked by eye · ❌ still Fedora · 🎬 animation to build · ➖ leave as is

## Desktop (Hyprland + DMS)

| Place | What it shows now | Source | Our version | Status |
|---|---|---|---|---|
| App launcher (left end of the dock) | Full mark, white knockout, tinted by DMS in the theme's primary color (owner's request, 2026-11-28) | DMS dock settings in skel `settings.json`: `launcherLogoMode: custom`, `launcherLogoCustomPath`, `launcherLogoColorOverride: primary`, `launcherLogoBrightness: 0`. The bar has no launcher button | `/usr/share/oni-blue/logo/oni-blue-mark-white.svg` = `oni-blue-mark-white.svg` | 🟡 |
| Lock screen user card | Solid comets, tinted by DMS | DMS `SystemLogo`, reads os-release | `oni-blue-logo` icon | 🟡 |
| Control center user card (avatar badge) | Solid comets, tinted by DMS | DMS `SystemLogo`, reads os-release | `oni-blue-logo` icon | 🟡 |
| Process list header | Solid comets, tinted with the accent | DMS `SystemLogo`, reads os-release | `oni-blue-logo` icon | 🟡 |
| Wallpapers | Oni Blue scenes; "mark" has the logo | `/usr/share/backgrounds/oni-blue/` | Done | 🟡 |

The DMS spots share one fix at the root, with **DMS left exactly as packaged** (the build checks
`rpm -V dms`): the system says what it is. `/usr/lib/os-release` has `ID=oni-blue`,
`ID_LIKE="fedora"` (as Bluefin does) and `LOGO=oni-blue-logo`, and `oni-blue-logo` is an icon in
the hicolor theme. DMS shows Fedora's glyph only when `ID=fedora`; for any other system it shows
the `LOGO` icon. Anything else that asks for the system logo finds ours the same way. Tools that
need the Fedora family read `ID_LIKE`; toolbox gets `/etc/containers/toolbox.conf` and
`grub2-switch-to-blscfg` keeps the `fedora` EFI folder (`build_files/build.sh`).

**Desktop rule (owner, 2026-11-27):** use full-detail marks only. The simplified `oni-blue-small-*`
files lose the dots and comet cut-outs, so the desktop doesn't use them. Small tinted spots use the
comets mark (`branding/logo/build_comets.py`): the knockout's comets and open centre, no ring or dots.
DMS tints it with one color, so the centre takes the accent too.

**Exception (owner, 2026-11-28):** DMS's small logo spots (13-20 px) use the **solid comets**
(`oni-blue-comets-solid-*.svg`, same generator). The knockout's thin outlines blurred together at
that size; the filled comets stay crisp.

## System apps

| Place | What it shows now | Source | Our version | Status |
|---|---|---|---|---|
| Settings → About ("About this computer") | Oni Blue app icon | `LOGO=oni-blue` in os-release → hicolor `oni-blue` | Full-color app icon | 🟡 |
| App menus, `start-here` icon (hicolor) | Oni Blue app icon | `icons/hicolor/*/places/start-here.*` | Full-color app icon | 🟡 |
| `fedora-logo-icon` (anything that asks by name) | Oni Blue app icon | `icons/hicolor/*/apps/fedora-logo-icon.*` | Full-color app icon | 🟡 |
| Symbolic logo (theme-recolored) | Oni Blue small mark | `icons/hicolor/symbolic/apps/oni-blue-symbolic.svg` | Small mark, one color | 🟡 |
| Old Bluecurve theme menu icons (`start-here`, `kmenu`, `gnome-main-menu`, `icon-panel-menu`) | Oni Blue app icon | `icons/Bluecurve/*/apps/` from `fedora-logos` | Full-color app icon | 🟡 |
| KDE Oxygen `start-here-kde-fedora` | Fedora logo | `oxygen/*/places/` | ➖ KDE only, not shipped as a desktop | ➖ |
| Installer icon `org.fedoraproject.AnacondaInstaller` | Fedora installer | hicolor and oxygen | Only the Anaconda ISO (`make-iso.sh --anaconda`) shows it. Our own wizard uses the mark | 🟡 |
| GNOME Online Accounts "Fedora" provider | Fedora logo | `goa-account-fedora.svg` | ➖ It is the Fedora account service, so the logo is correct | ➖ |
| Software catalog icons (`swcatalog/icons/fedora/`) | Package icons | appstream data | ➖ Icons of other apps, not our logo | ➖ |

## Before the desktop

| Place | What it shows now | Source | Our version | Status |
|---|---|---|---|---|
| Login screen (DMS greeter, greetd) | Oni Blue wallpaper and colors, no logo | DMS's greeter with our seeded look (`/usr/lib/tmpfiles.d/oni-blue-greeter.conf`) | Done; each person can change it in DMS Settings → Greeter | 🟡 |
| Boot splash (Plymouth) | Oni Blue theme on the night background | `oni-blue` script theme in the initramfs; `rhgb quiet` from `/usr/lib/bootc/kargs.d/10-oni-blue-splash.toml` | Built and previewed in a browser, not yet booted | 🟡 |
| Boot animation | Centre opens, dots fly out, ring draws, dots light in turn, comets spin up to cruise | `oni-blue.script`, pieces from `build_files/render-plymouth.py` | **Boot** motion from BRAND.md | 🟡 |
| Shutdown / restart animation | Comets land "now" on top, then the mark folds back in | `oni-blue.script` | **Shutdown** motion. Disk passwords use **Needs attention** (brake, dots lit) with a drawn password box: a dot per character and a blinking caret | 🟡 |
| Firmware logo during boot | PC maker's logo (TianoCore in the VM) | UEFI firmware (BGRT) | ➖ Belongs to the hardware | ➖ |
| Boot menu (GRUB) entries | "ONI BLUE DX 45.YYYYMMDD.N" text, with the build number (the `oni.build` boot option keeps it current) | os-release `PRETTY_NAME` | Done | 🟡 |
| Boot menu (GRUB) look | Night background, mark, words, blue pill, countdown line | `build_files/render-grub-theme.py` → `/usr/share/oni-blue/grub`; USB via `installer/theme-iso.sh`, installed via `/boot/grub2/oni-blue` | Done, VM-tested with and without Secure Boot (with it, installed entries use GRUB's own font) | 🟡 |
| PC boot entry (firmware menu) | "Oni Blue" | shim's `BOOTX64.CSV` (rewritten in `build.sh`) and the installer's `efibootmgr` | Done | 🟡 |

## Animations (from BRAND.md "Motion")

Each needs its own work in the place that owns it.

| Motion | Where | Owner | Status |
|---|---|---|---|
| Boot, spin-up finish | Boot splash | Plymouth theme (script) | 🟡 |
| Shutdown, needs attention | Shut down, restart, disk password | Plymouth theme | 🟡 |
| Boot, progress, spin-up finish, needs attention, drift | Installer wizard (welcome, copy, done, error) | `installer/.../OniMark.qml`, using the splash pieces | 🟡 |
| Drift, spin-up finish | Welcome guide | `guide.css` / `guide.js` (parts from `sync_guide_mark.py`) | 🟡 |
| Drift, unlock | Lock screen | DMS lock screen (QML) | 🎬 |
| Sleep | Suspend | DMS lock screen | 🎬 |
| Update step, rollback, needs attention | Update notices | Oni Blue update tool (not built) | 🎬 |
| AI thinking | AI assistant | AI tools (not built) | 🎬 |
| Hover | Launcher button | DMS bar (custom widget) | 🎬 |

## Still missing as files

- Wordmark and lockup (logo + "Oni Blue"). Fedora's wide wordmark slots show the square mark until then.
- favicon.ico and social preview image.
