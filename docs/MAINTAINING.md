# Maintaining Oni Blue

How the moving parts are put together, and what to do when one of them changes
upstream. Written for whoever updates Oni Blue next, person or agent.

> **Check before you trust this page.** Hyprland, DMS, Fedora, bootc and Helium all
> change often. Before you follow a step, check it against the current source: the file
> it names, the upstream code, the version in the image. If something here is wrong or
> out of date, fix this page in the same change.

Useful commands:

```bash
scripts/build.sh                 # build localhost/oni-blue-dx:dev
scripts/vm-check.sh              # boot it in a VM and run the self-test
scripts/make-iso.sh              # live installer ISO -> output/iso/install.iso
VM_NOGL=1 scripts/run-vm.sh --iso   # try the installer in a VM
scripts/check-credits.sh         # every upstream credited in README.md
```

Only one build or VM runs at a time on the build machine. When two sessions share it,
give each VM its own socket folder, so keys and screenshots never reach the other VM:
`VM_SOCKETS=output/<name> VM_HEADLESS=1 VM_NOGL=1 scripts/run-vm.sh --iso`
(`VM_HEADLESS=1` opens no window; drive it through `<name>/monitor.sock`).

## DMS (Dux Modular Shell)

**Rule: DMS is never modified.** We change what it reads, never its code
(`.claude/rules/dms.md`). The build fails if `rpm -V dms` shows a change.

What we do instead:

| What | Where | Notes |
|---|---|---|
| Settings, seeded once | `system_files/etc/skel/.config/dms/` | Only keys DMS has. Look each key up in DMS's `Common/settings/SettingsSpec.js` first |
| Our plugins | `system_files/etc/xdg/quickshell/dms-plugins/<id>/` | DMS's system plugin folder. They update with the OS, and DMS skips its git update check there (no "repository does not exist") |
| Which plugins are on | `system_files/etc/skel/.config/dms/plugin_settings.json` | `"<id>": {"enabled": true}` for new accounts. Older accounts switch a new plugin on in Settings → Plugins |
| Plugin policy | `system_files/usr/share/dms/cli-policy.json` | Packager policy DMS reads at `dms run`: home-folder plugins and the plugin browser are off. `ujust dms-plugins on` writes `/etc/dms/cli-policy.json`, which wins. A policy file that fails to parse turns *every* DMS policy switch on, so keep it valid JSON |

**When DMS updates** (new version in the COPR):

1. Get its source (`output/dms-src`, `output/dms-core` for the Go side) at the new tag.
2. Check the plugin API our plugins use: `Modules/Plugins/` (PluginComponent,
   PluginSettings, the setting components), `Quickshell.Hyprland` events, `Theme` colors.
3. Check every settings key in our seeded `settings.json` still exists in `SettingsSpec.js`.
4. Check the policy keys in `core/internal/clipolicy/clipolicy.go`, and that
   `/etc/xdg/quickshell/dms-plugins` is still the system plugin folder
   (`Services/PluginService.qml`, and `HasUpdates` in `core/internal/plugins/manager.go`).
5. Build, then test in the VM: each plugin loads, Settings → Plugins shows no errors.

### Our plugins

| Plugin (id) | What it does | Notes |
|---|---|---|
| Window transparency (`windowTransparency`) | Frosted / solid glass button | |
| Title bars (`titleBars`) | Settings tab for hyprbars: Auto / On / Off per app, buttons | Writes `~/.config/hypr/hyprbars-*.txt` |
| Wisp (`wisp`) | Glowing "Opening …" note when a shortcut opens an app | See below |
| Oni Color Picker (`oniColorPicker`) | `Super+Shift+C` → `dms ipc call oni-color-picker pick`; card, formats, recent colors | Uses hyprpicker, falls back to `dms color pick`. Not DMS's own `color-picker` IPC target |
| Oni Emoji (`oniEmoji`) | Launcher plugin, trigger `:` (`Super+.`) | Data: `unicode-emoji` + `cldr-emoji-annotation`. Recents in `~/.local/state/dms/plugins/` |
| Oni UPS (`oniUps`) | Bar widget + daemon reading NUT (`upsc ups@localhost`) | `oni-setup-ups` sets NUT up and shows the widget |

Third-party ideas we rebuilt as our own get a credit line in README.md → Credits, and keep
the original MIT notice next to any code we kept.

### Wisp

- `system_files/usr/share/oni-blue/hypr/general.lua` wraps `hl.dsp.exec_cmd` and `hl.bind`.
  Each exec shortcut writes `<count>\t<keys>\t<description>\t<command>` to
  `$XDG_RUNTIME_DIR/oni-wisp`, then runs as before. Other binds pass through unchanged.
  This only works because general.lua loads before DMS's `dms/binds.lua`.
- The plugin watches that file, shows the pill on the focused screen (layer `oni-wisp`,
  overlay, no input), and closes on the Hyprland events `openwindow`, `openlayer`
  (not `dms*`) or `activewindowv2`.
- "Apps only" means the command contains `uwsm app`, `app2unit`, `gtk-launch` or `flatpak run`.
- **When Hyprland's Lua API changes** (`/usr/share/hypr/stubs/hl.meta.lua`): check
  `hl.bind`, `hl.dispatch` and `hl.dsp.exec_cmd` still look the same. If the wrapper
  fails, it does nothing (pcall), and shortcuts still work.

## Title bars (hyprbars)

- Built from `hyprland-plugins` for the exact Hyprland version in the image, in a
  throwaway stage: `build_files/build-hyprbars.sh`. A plugin loads only in the Hyprland
  version it was built for; the build checks `hyprbars.built-for`.
- Two Oni Blue patches, each guarded by `grep -q` lines, so a changed upstream file stops
  the build instead of building something wrong:
  1. **Auto bars:** no bar on windows that draw their own (xdg-decoration).
  2. **Button feedback:** hover lighten, pressed look, action on release
     (`m_iOniPressed`, `oniButtonAt`).
- Button colors and glyphs: `_hb_style` in `general.lua`. The saved
  `~/.config/hypr/hyprbars-buttons.txt` only picks actions; the style comes from us.
- **When Hyprland updates:** the plugins tag is `v<major>.<minor>.0`. Compile-test the
  patch before a full build:

  ```bash
  podman run --rm -v ./build_files:/ctx:ro,z registry.fedoraproject.org/fedora:45 bash /ctx/build-hyprbars.sh
  ```

  If a guard fails, read the new `barDeco.cpp` and move the patch to the matching code.

## Default apps

- `system_files/usr/share/applications/hyprland-mimeapps.list`. Under Hyprland,
  `XDG_CURRENT_DESKTOP=Hyprland`, so this list applies; GNOME's own list doesn't.
  Without it, files open in whatever app claims the type (Helium claims images).
- A user's choice (`~/.config/mimeapps.list`, Open with → Always use) always wins.
- When an app in `flatpaks.list` changes, update this list to match.

## Browser picker

- `/usr/libexec/oni-blue/browser-picker`. Links go to it (it's the default browser).
- `oni-browser-default.path` watches `~/.config/mimeapps.list`. If a browser makes itself
  the default, `browser-picker --keep-default` puts the picker back, unless the user
  turned off "Keep the picker as the default browser".

## Helium

- First profile seeded from `system_files/etc/skel/.config/net.imput.helium/`
  ("Personal", Compact layout, GTK colors, welcome page seen, no "set as default" bar:
  `browser.check_default_browser = false`). Only for new accounts. Helium's own setup tab
  (`helium.completed_onboarding` in Local State) is left for the person to go through.
- KeePassXC browser link: `NativeMessagingHosts/org.keepassxc.keepassxc_browser.json`.

## Installer ISO

- `scripts/make-iso.sh` builds `installer/` on top of the OS image (live boot plus our
  wizard), then runs bootc-image-builder's `image-builder build generic-iso` inside a
  throwaway VM (it needs real root).
- The wizard is `installer/files/usr/share/oni-blue/installer/shell.qml`; the root
  backend is `installer/files/usr/libexec/oni-blue/oni-install` (disks / start / finish).
  The backend talks to the wizard in lines: `STEP id text`, `DETAIL text`,
  `PROGRESS pct done total` (bytes on the new disk against the image size) and
  `ERROR text`. Any failed command stops it with an ERROR naming the command; tool
  output goes to `/run/oni-install/install.log` (bootc's to `bootc.log`).
- The wizard's moving mark (`OniMark.qml`) stacks the boot splash's pieces from
  `/usr/share/plymouth/themes/oni-blue/` (made by `build_files/render-plymouth.py`).
  Rename or reshape a piece there and both the splash and the installer change.
- Test the wizard's look without building an ISO: copy `shell.qml` and `OniMark.qml`,
  swap `PanelWindow` for a `FloatingWindow`, and run it in the OS image with
  `QT_QPA_PLATFORM=offscreen qs -p shell.qml`; `grabToImage` on a full-window item
  saves each page as a PNG.
- Known traps, already handled:
  - The builder's work folder must be on a real disk
    (`-v …/osbuild:/var/cache/image-builder/store`). Overlay-on-overlay fails when it
    copies the OS image into the ISO.
  - image-builder runs its ISO steps inside the installer image, so that image
    carries squashfs-tools, xorriso and isomd5sum (`installer/build.sh`).
  - `--anaconda` needs `--force-repo` (the builder only knows Fedora's OS names).
  - `bootc install to-filesystem` leaves the new root mounted read-only. The finish step
    remounts it read-write before it adds the account.
  - The installed system is `ostree/deploy/<stateroot>/deploy/<checksum>.<n>`. Look for
    exactly that; a loose "any folder under deploy/" also matches `<stateroot>/var/cache`.
  - `/proc`, `/sys` and `/dev` are bound into the new system with `--rbind` and then
    `--make-rslave`. Without rslave, unmounting them also unmounts the live system's
    `/dev/pts` (sudo then fails with "unable to allocate pty").
  - The live session has no GDM. tty1 logs `liveuser` in (a `getty@tty1` drop-in;
    `kmsconvt@tty1` is masked, because Fedora's kmscon owns tty1 otherwise) and
    `/etc/profile.d/oni-live.sh` starts Hyprland with `uwsm start -g -1` (no
    `uwsm check may-start`: it waits for the whole boot and said no on a laptop,
    leaving a bare login prompt). The script shows "Starting Oni Blue...", starts the
    desktop again if it closes, and after three quick failures prints help (the
    "safe graphics" menu entry) and the log path. With GDM's
    auto-login, GDM holds the boot splash for 10 s before it counts a non-GNOME
    session as started ("Will register display in 10 seconds"), and uwsm waits for
    that. In the live boot GDM then opened its own login screen and Hyprland crashed
    ("CBackend::create() failed"). Starting Hyprland before the splash quits fails
    too (DRM "Permission denied"). Installed systems are fine: they log in at GDM's
    login screen, after the splash.
  - At the end of the live boot the splash's last frame stays up (`plymouth quit
    --retain-splash`, a `plymouth-quit.service` drop-in) until Hyprland draws, so no
    text console shows in between. The `getty@tty1` drop-in sets `TTYReset=no` and
    `TTYVTDisallocate=no`, or getty puts tty1 back in text mode and the login line
    flashes up. Hyprland's background is night until the wallpaper
    loads (`misc.background_color` in `/usr/share/oni-blue/hypr/general.lua`).
  - `oni-live-preload.service` reads what Hyprland, DMS and the installer load first
    (about 200 MB, listed in `/usr/share/oni-blue/installer/preload.list` by
    `installer/build.sh`) while the splash plays, so a slow USB stick opens the
    installer sooner.
  - The ISO carries the OS under `ghcr.io/onitsoga-labs/oni-blue-dx:stable`, so
    installed systems update from there.
- The dracut message "installing '/root' to '/root'" is harmless.
- The backend's `boot_setup` (after the copy, never fatal) puts the boot menu theme in
  `/boot/grub2/oni-blue` and makes the PC's boot entry "Oni Blue" with `efibootmgr`.
  It first removes entries that point at this disk's old or new partitions (their
  PARTUUIDs are saved before the disk is wiped), so reinstalls don't pile up entries.

## Boot menu (GRUB)

- `build_files/render-grub-theme.py` renders a gfxmenu theme (night background, mark,
  words, blue pill for the chosen entry, countdown line, Inter fonts as `.pf2`) into
  `/usr/share/oni-blue/grub`. Fedora's signed GRUB has gfxmenu, png and font built in,
  so it works with Secure Boot.
- **Secure Boot:** Fedora's GRUB is locked down then (`$lockdown` is `y`) and refuses
  every font file, even its own ("prohibited by secure boot policy"). Pictures still
  load. So `theme.cfg` loads the `.pf2` fonts only when not locked down (an error would
  open GRUB's text box over the menu), the key hint is a picture (`hint.png`), and the
  USB stick's two entries show their names as pictures: `theme-iso.sh` gives them the
  classes `oni-install` and `oni-safe`, and `theme-usb.txt` shows `icons/<class>.png` in
  the icon slot while GRUB's text is drawn in the colour behind it. Installed systems'
  entries (names vary) use GRUB's own font with Secure Boot on. Test with Fedora's
  `OVMF_CODE.secboot.fd` (package `edk2-ovmf`): `-machine q35,smm=on -global
  driver=cfi.pflash01,property=secure,value=on`.
- GRUB draws the chosen entry's box from the menu's `item_padding` outward, so the menu's
  `left` is shifted to centre the box, not the menu.
- GRUB layout traps: a position takes one offset after a percentage (`24%+212`, never
  `24%+200+12`). Every Inter weight calls itself "Inter Regular", so each `.pf2` gets
  its own name (`grub2-mkfont -n "Oni item"`); the theme asks for that name.
- **USB stick:** `installer/theme-iso.sh`, run by `make-iso.sh` after image-builder.
  GRUB on a stick reads `EFI/BOOT/grub.cfg` from the small EFI partition appended to the
  ISO, so the script copies that partition out, patches its grub.cfg (and the ISO's two
  copies) to load the theme from `/EFI/BOOT/oni-blue`, and rebuilds the ISO with
  `xorriso … -boot_image any replay -append_partition 2 …`. Safe to run twice. The menu
  entries and the 3 s timeout come from `iso.yaml` in `installer/build.sh`.
- **Installed systems:** bootupd builds `/boot/grub2/grub.cfg` from
  `/usr/lib/bootupd/grub2-static/configs.d/`. Our `05_oni-blue.cfg` sources
  `/boot/grub2/oni-blue/menu.cfg`, copied there by the installer. A normal start skips
  the menu (hold Shift or press Esc to see it). After a start that didn't finish
  (greenboot leaves `boot_success=0`), it shows for 10 s with the theme. The theme is
  copied once at install: updates never rewrite it.
- **Firmware entry name:** shim's `BOOTX64.CSV` (UTF-16) names the entry shim makes
  when the PC has none. `build.sh` rewrites it to "Oni Blue"; the installer also makes
  the entry itself.

## Boot splash (Plymouth)

- `system_files/usr/share/plymouth/themes/oni-blue/oni-blue.script` animates pieces
  rendered at build time by `build_files/render-plymouth.py` from the mark. The Boot,
  Shutdown and Needs attention motions follow `branding/BRAND.md`.
- The disk password box is drawn from pictures (`field.png`, `bullet.png`, `caret.png`),
  not text, because the boot font may lack a "●". Each typed character shows a dot and
  the caret blinks.
- When the logo changes, the script's dot positions (`tick_dx`, `tick_dy`) must match
  the new mark. `render-plymouth.py` stops the build if the mark's parts change shape.

## Welcome guide

- An offline interactive page: `system_files/usr/share/oni-blue/guide/`
  (`index.html`, `guide.css`, `guide.js`, `icon.svg`). No build step, no network.
  `docs/GUIDE.md` is the text version for GitHub; keep the two saying the same things.
- Shortcuts in the guide come from `system_files/etc/skel/.config/hypr/dms/binds.lua`.
  When a bind changes, change the guide's keyboard data in `guide.js` too.
- The guide's mark is split into parts in `index.html` (`#m-frame`, `#m-comets`,
  `#m-center`) so it can move them. When the logo changes, run
  `branding/logo/sync_guide_mark.py` after `build_logo.py`; it also copies the app icon
  to `icon.svg`.
- Wallpapers load from `../../backgrounds/oni-blue/` (that is
  `/usr/share/backgrounds/oni-blue/` in the image).
- Test it by opening `index.html` in a browser from `file://`: no console errors, no
  network requests. Then open it in Helium on Oni Blue.

## Software updates (DMS Settings → System integrations)

- DMS runs `rpm-ostree upgrade --check` / `rpm-ostree upgrade` for the OS and
  `flatpak update` for apps. It never rebases, so it can't move a PC to another image.
  Its "Channel" is a read-only label for DMS's own build.
- DMS updates only with the image: our COPRs ship disabled, `/usr` is read-only, and
  `/usr/share/dms/cli-policy.json` blocks `dms switch` and `dms migrate`.
- **The image must be public on GHCR.** PCs pull with no login. If the package is
  private, every check fails with "rpm-ostree exit status 1". CI's
  "Anyone can pull the image" step fails loudly when that happens.
- **Version label:** CI sets `org.opencontainers.image.version` to
  `<fedora>.<date>.<run>`. Without it two builds look the same and DMS says "Up to date".
- DMS can't show rpm-ostree's error text or offer a reboot for an image update; that
  would need a DMS change. Use `rpm-ostree upgrade --check` in a terminal to see the error.
