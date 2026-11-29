# Maintaining Oni Blue

How the moving parts are put together, and what to do when one of them changes
upstream. Written for whoever updates Oni Blue next, person or agent.

> **Check before you trust this page.** Hyprland, DMS, Fedora, bootc and Helium all
> change often. Before you follow a step, check it against the current source: the file
> it names, the upstream code, the version in the image. If something here is wrong or
> out of date, fix this page in the same change.

Useful commands:

```bash
scripts/build.sh                 # build and repack localhost/oni-blue-dx:dev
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

DMS is also the password prompt (its `PolkitService`). Don't add another polkit agent:
the first one to start takes the session, and DMS's prompt then never shows.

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

## Image layers (rechunk)

`scripts/rechunk.sh` repacks the built image with `rpm-ostree compose
build-chunked-oci`, run from the image itself. CI runs it right after the build, and
the boot test and publishing use the repacked image. `scripts/build.sh` runs it too
(about 3 minutes; `ONI_RECHUNK=0` skips it), so local tests match what ships.

- Why: a Containerfile only adds layers. A package that `build.sh` removes stays in
  Silverblue's layers, hidden, so it is still downloaded, copied at install and kept
  on disk. Our own build was one 1.4 GB layer that changed every night, so every
  update downloaded all of it. Repacking writes the image again from its final files,
  with packages grouped into layers.
- Result (2026-11-29): 265 layers and 7.63 GB before, 97 layers and 6.58 GB after.
  The ISO went from 4.63 to 4.06 GB, and the install's copy step from 161 s to 127 s
  (VM, same disk). File capabilities, setuid bits, SELinux labels and `/var` came
  through unchanged.
- Each run removes the previous run's result (tagged `:dev-last-repack`), unless an
  image built on it still exists.
- It runs rootless: a privileged container of the image sees your podman storage at
  its real path. In the image `/home` is a link to `/var/home`, so a home folder is
  mounted under `/var`, and a `storage.conf` names the real path (the storage database
  remembers it and refuses another).
- `--max-layers 96`. Labels (bootc, version) carry over from the built image.
- Not yet: `--previous-build`, which keeps the layer plan the same between builds so
  updates download even less. Add it once a repacked `:testing` is published, then
  compare update sizes.
- If it breaks after an rpm-ostree update, check `rpm-ostree compose
  build-chunked-oci --help` inside the image.
- Identical files become one file. The repack stores each content once, so identical
  files come out as hardlinks (most of `/etc` is linked to its `/usr/etc` copy; that's
  normal). In `/etc/skel` it was a bug: `useradd` keeps the links, so a new account's
  DMS Hyprland files (`colors.lua`, `outputs.lua` and five more, all the same one-line
  comment) were one file under eight names, and DMS writing them at once left broken
  Lua (Hyprland's red "Your config has errors"). Each now has its own first line, and
  the build fails if two files in `/etc/skel` are the same. Keep it that way for any
  file a program rewrites in place.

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
- Steps: Welcome, Disk, Account, Wallpapers, Privacy, Install. One screen per topic;
  page numbers in `shell.qml`: 0 welcome, 1 disk, 2 confirm, 3 account, 7 wallpapers,
  8 privacy, 4 installing, 5 done, 6 error. Account → Wallpapers → Privacy use Next;
  Install is on the Privacy screen.
- After the account page comes the Wallpapers screen (page 7): every picture starts
  picked, with switches for all, the dark ones, the light ones and each style, and a
  tile per picture. At least one stays. `finish` copies the kept ones from the live
  system into the new home folder (see Wallpapers).
- The Privacy screen (page 8) asks about the weather (use my location / type a city / no
  weather; no default, Install stays off until one is picked). `finish` writes the
  answer into the new account's DMS files with jq: `useAutoLocation` or
  `weatherEnabled` in `settings.json`, the city in `session.json`. "Use my location"
  also writes `~/.config/autostart/geoclue-demo-agent.desktop` (the system entry without
  `Hidden=true`), so GeoClue's agent starts at login for that account only.
- The Privacy screen's sharing switches all start off (see Privacy defaults). `finish`
  turns on only what was switched on: `systemctl --root enable rpm-ostree-countme.timer`,
  `/etc/oni-blue/homebrew-analytics-on` (read by `brew-setup` at first boot), and
  `/etc/NetworkManager/conf.d/60-oni-blue-connectivity.conf` (`enabled=true`). The
  install log has a `sharing:` line.
- The wizard's moving mark (`OniMark.qml`) stacks the boot splash's pieces from
  `/usr/share/plymouth/themes/oni-blue/` (made by `build_files/render-plymouth.py`).
  Rename or reshape a piece there and the splash, the installer and the start-up
  screen all change. The file lives in `system_files/usr/share/oni-blue/mark/`; the
  installer and the start-up screen each have a link to it named `OniMark.qml`,
  because Quickshell only loads QML from the program's own folder ("Module path is
  outside of the config folder").
- Test the wizard's look without building an ISO: copy `shell.qml` and `OniMark.qml`
  (the real file, not the link), swap `PanelWindow` for a `FloatingWindow`, and run it
  in the installer image with `QT_QPA_PLATFORM=offscreen qs -p shell.qml` (it has the
  wallpaper list). The window itself can't be grabbed offscreen ("item has no QML
  engine"): `grabToImage` the `header`, `pages` and `footer` items and stitch the PNGs.
  The grab is asynchronous, so wait a second before changing the page again.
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
  - `oni-preload.service` (from the OS image, see First boot and login) reads what
    Hyprland, DMS and the installer load first while the splash plays, so a slow USB
    stick opens the installer sooner. `installer/build.sh` adds the installer's files
    to `/usr/share/oni-blue/preload.list`.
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

## First boot and login

What shows on screen from the boot splash to the desktop, and what keeps first-boot
work out of the way. Each piece is there because of a slow laptop with Secure Boot
(2026-11-28): after logging in, a half-built mark (ring and dots, no comets) stayed
frozen for about a minute, then Hyprland showed no bar for a long time.

- **No wait for the whole boot.** `uwsm start` waits up to 60 s (then 5 s more) for
  `graphical.target` before it starts Hyprland. On a first boot Homebrew's unpacking,
  the man page index and the Flathub apps' wait for the network hold the boot open.
  `build.sh` adds `-g -1` to the Exec line of Hyprland's
  `/usr/share/wayland-sessions/hyprland-uwsm.desktop` (the build checks it). When
  Hyprland's package changes that line, the `sed` stops matching and the build fails:
  fix the pattern.
- **The half-built mark.** Plymouth draws its first frames on simpledrm (the
  firmware's framebuffer) until the real graphics driver loads (Fedora's
  `UseSimpledrmNoLuks=1`; with disk encryption only after `DeviceTimeout`, 8 s).
  Intel graphics keep that firmware framebuffer as the console framebuffer and show it
  whenever no program draws: between the login screen and the desktop, and on logout.
  It still held the splash's frame from about 1.5 s in. Plymouth's own source says so
  (`plymouthd-settings.c`, Red Hat bug 2359283). `oni-boot-backdrop.service` paints
  the splash's last frame (night, whole mark, words; layout as in `oni-blue.script`)
  into every `/dev/fb*` once Plymouth has quit (`/usr/libexec/oni-blue/boot-backdrop`,
  Python with GdkPixbuf, about 0.1 s). It never shows while it paints: another program
  owns the screen then. A VM (virtio-gpu) never kept the old frame, so it never showed
  there; test the backdrop by stopping GDM (`systemctl stop gdm`) from a text console.
- **The start-up screen.** `oni-startup-screen.service` (user, Hyprland only) runs
  `qs -p /usr/share/oni-blue/startup/shell.qml` next to DMS: a night overlay with the
  mark turning (OniMark `cycle`), "Starting your desktop" (first login: "Setting up
  your desktop" and a line about apps being added). The mark fades in after 0.6 s, so
  a quick start shows nothing new. It fades out and quits when `dms.service` is
  active (DMS is `Type=notify`), failed, or after 90 s. First login = no
  `~/.local/state/oni-blue/desktop-started` yet (written once). If DMS changes how it
  signals ready, check that the overlay still leaves on time.
- **First-boot work runs behind the desktop.** Drop-ins give `brew-setup`,
  `fedora-atomic-desktop-mandb-update` and `-appstream-cache-refresh` `Nice=15` and
  idle disk priority. `oni-flatpak-install` already had both.
- **Preload.** `oni-preload.service` reads `/usr/share/oni-blue/preload.list` (made in
  `build.sh`: Hyprland, Quickshell, DMS, uwsm, Python, their libraries, Qt's QML and
  plugins, fonts, our screens; about 200 MB) at low disk priority from early boot, so
  the desktop opens from memory after the login screen. Add a folder there when
  something new loads at login.
- **Helium waits for Homebrew.** `brew` exists before `brew-setup` is done (it still
  sets the owner and turns analytics off), so `helium-setup` waits until the service
  is no longer `activating`.

## Privacy defaults

Owner's rule (2026-11-29): nothing privacy-related (location, data sent to a service,
tracking, sharing) is on or pre-selected by default. Ask in the installer, or leave it
off with an obvious way to turn it on. When unsure, ask the owner.

| What | Default | Where it's set | Turn on |
|---|---|---|---|
| Location (GeoClue's agent) | Off, unless "Use my location" in the installer | `build.sh` (`Hidden=true`), `oni-install` writes the user's autostart file | `ujust location on` |
| Fedora's install count (countme) | Off, unless switched on in the installer | `build.sh`: `systemctl disable rpm-ostree-countme.timer` | `ujust countme on` |
| Homebrew analytics | Off, unless switched on in the installer; set once | `brew-setup.service.d/10-oni-blue.conf`: `homebrew.analyticsdisabled` in Homebrew's own git config, skipped when `/etc/oni-blue/homebrew-analytics-on` exists | `brew analytics on` |
| NetworkManager's connectivity check (fedoraproject.org every 5 min) | Off, unless switched on in the installer | `/usr/lib/NetworkManager/conf.d/50-oni-blue-connectivity.conf` (`enabled=false`, after Fedora's 20-) | `ujust connectivity-check on` (D-Bus property `ConnectivityCheckEnabled`, kept by NetworkManager) |
| DMS screen time log | Off | `/etc/skel` DMS settings | DMS Settings → Digital wellbeing |

`ujust privacy` lists each one with its state. Network protections (private Wi-Fi
address, IPv6 temporary addresses, hiding from the local network) and encrypted DNS are
later work (board cards).

After updates, check:
- **Homebrew.** The build checks that Homebrew's tarball still has
  `Homebrew/.git/config`. If Homebrew renames the setting (`disabled?` in
  `Library/Homebrew/utils/analytics.rb` reads `analyticsdisabled`), fix the drop-in.
  Don't use `HOMEBREW_NO_ANALYTICS`: it would override a person who turns analytics on.
- **New timers.** `systemctl list-unit-files --state=enabled '*.timer'` in the image.
  A new one that sends data is off by default, or a question for the owner.
- dnf's own countme isn't used: `dnf-makecache` never runs on an image system
  (`ConditionPathExists=!/run/ostree-booted`).

## Idle memory (RAM)

Goal (README principle 4): little RAM in use right after login with nothing open.
"Used" means `MemTotal - MemAvailable` (what `free` and DMS show).

**Measure it.** Install from the ISO into a VM, log in, reboot, log in again, wait 3
minutes, then run `scripts/vm-mem-report.sh` as root inside the VM (README → Testing
in a virtual machine shows how; it writes back to `output/vmshare/`). It lists used RAM, each process's private memory, cgroups, kernel
slabs, running services and boot times. Measure after a reboot. Restarting DMS in
place doesn't give a fair reading: Hyprland keeps about 120 MB more after each DMS
restart, and the screen stops updating after you switch to a text console and back.

**Where it goes** (2026-11-29, 8 GB VM, 1280x800, after login):

| | Software drawing (`VM_NOGL=1`) | GPU drawing |
|---|---|---|
| Used | 1241 MB | 1083 MB |
| DMS (`qs`), private | 318 MB | 205 MB |
| Hyprland, private | 123 MB | 75 MB |

- The kernel's share is fixed: about 110 MB of slab, 66 MB `min_free_kbytes` (set by
  the kernel for large pages) and other reserves count as used.
- Screen size barely matters: 2560x1600 used 12 MB more than 1280x800 (`VM_RES`).
- DMS is the biggest part. Its windows load on demand already (LazyLoader). DMS sets
  its own allocator options (`MALLOC_CONF`), so changing them saved nothing.
  `QSG_RENDER_LOOP=basic` saved nothing. Turning off our six DMS plugins made no
  measurable difference.
- DMS's screen frame and background blur (`frameEnabled`, `blurEnabled`) cost about
  48 MB in `qs` and 15 MB in Hyprland, so new accounts start with both off (DMS's own
  defaults). Window blur is Hyprland's and stays.
- Other always-on parts: firewalld 32 MB, GeoClue 21 MB (only for accounts that chose
  "Use my location"; otherwise it stops 60 s after login, checked 2026-11-29), Xwayland 17 MB (Hyprland
  can't start it on demand yet: "TODO: lazy mode" in its `xwayland/Server.cpp`),
  portals, PipeWire and system services under 10 MB each.
- `systemd-homed` is off (about 2 MB; nothing uses it, and PAM doesn't ask it).
  `gssproxy` (about 2.5 MB) stays: `nfs-client.target` starts it, for NFS with Kerberos.
  `QS_DISABLE_FILE_WATCHER` would save almost nothing (DMS's files never change while
  it runs on an image system) and would stop plugin edits reloading, so it isn't set.
- GeoClue: DMS's daemon (`dms`) opens a GeoClue client at every start and keeps it,
  whatever the settings (upstream `core/internal/geolocation`). No DMS setting stops it.
  GeoClue answers only when its agent runs, and the agent is off in the image
  (`Hidden=true` in `/etc/xdg/autostart/geoclue-demo-agent.desktop`, set in
  `build_files/build.sh`). It starts only for accounts that chose "Use my location" in
  the installer, or after `ujust location on`. The owner's rule: nothing
  privacy-related (location, data sent to a service) is on or pre-selected by default.
  GeoClue looks the place up at BeaconDB (nearby Wi-Fi, or the internet address).
- Without a fix from GeoClue, the daemon's `GetLocation()` asks ip-api.com once. It runs
  only when something wants a location: weather with Auto location
  (`Services/LocationService.qml` subscribes only then), or night mode and the automatic
  theme set to follow the location. None of those is on in /etc/skel.
- Weather: /etc/skel has no city (`weatherLocation: ""` in
  `~/.local/state/dms/session.json`; DMS's own default is "New York, NY") and auto
  location off. The installer writes the person's answer (see Installer ISO).
- Leaner Hyprland setups (reported near 800 MB) turn off blur and shadows, have no
  firewall daemon (ufw only loads rules) and no GeoClue. Those are the same parts as
  above; the rest is a similar stack (one quickshell process, Hyprland, Xwayland).
  Window blur, shadows and the dock stay on: the owner's choice (2026-11-29), not a
  place to save RAM.
- Two programs for one job (checked 2026-11-29, every process and service after
  login): only clipboard history was doubled. cliphist kept a second copy next to
  DMS's own (Super+V), and nothing read it; it's gone. The rest each have one job:
  chronyd (systemd-timesyncd off), NetworkManager, PipeWire, firewalld, one password
  agent (DMS), one notification daemon (DMS), screenshots and color picking through
  DMS (grim, slurp and hyprpicker stay as tools, not running). GNOME parts that run
  do jobs DMS doesn't: the GTK portal (file pickers), gvfs (trash, phones, network
  shares), accessibility, dconf, and colord (started by the login screen, about 2 MB).
- The login screen (GDM) exits after login. Its daemon stays, at about 2 MB.

**Cut so far:** tuned (power-profiles-daemon instead), ModemManager, the second
password agent (hyprpolkitagent: about 40 MB, and it blocked DMS's own prompt), DMS's
Digital wellbeing for new accounts (`wellbeingEnabled: false`: it logged app use to
disk every minute), DMS's frame and background blur for new accounts (2026-11-29,
software drawing: 1232 MB used before, 1166 MB after), the second clipboard history
(cliphist, 2026-11-29). Before adding anything that runs at every login, measure it this
way. Differences under about 20 MB are within the noise between two boots.

**DMS settings that don't help at idle** (checked in its source): the audio visualizer
runs `cava` only while music plays; the CPU and RAM bar widgets poll the daemon every
3 s but hold almost nothing; wallpapers are decoded at screen size, so a 4K file costs
no more than a small one.

## Boot splash (Plymouth)

- `system_files/usr/share/plymouth/themes/oni-blue/oni-blue.script` animates pieces
  rendered at build time by `build_files/render-plymouth.py` from the mark. The Boot,
  Shutdown and Needs attention motions follow `branding/BRAND.md`.
- The disk password box is drawn from pictures (`field.png`, `bullet.png`, `caret.png`),
  not text, because the boot font may lack a "●". Each typed character shows a dot and
  the caret blinks.
- When the logo changes, the script's dot positions (`tick_dx`, `tick_dy`) must match
  the new mark. `render-plymouth.py` stops the build if the mark's parts change shape.
- **Real time, not frames.** Plymouth calls the script's refresh 50 times a second at
  best; a slow PC drawing a large screen manages fewer, and frame-counted motions ran
  slower there. The script takes the time from `Plymouth.SetBootProgressFunction`
  (about 30 updates a second, in every mode) and moves on by at least one frame each
  refresh, so it skips frames on a slow PC but never freezes, even if that clock pauses.
- **Shutdown and restart.** `plymouthd --mode=shutdown` is not spared at the end of
  shutdown (only the boot plymouthd is), so the motion must end before systemd-shutdown
  kills it. It lasts 1.7 s (`SHUTDOWN_END`) and ends on an empty night screen.
  `oni-splash-finish.service` runs after `shutdown.target` and waits for whatever is
  left of it, at most 1 s (`/usr/libexec/oni-blue/splash-finish`, from plymouthd's
  start time). Change both if the motion's length changes.

## Wallpapers

- Oni Blue's own set: made by `branding/wallpapers/build_wallpapers.py` (SVG to PNG),
  seven designs, each in a light and a dark look. The image has them in
  `/usr/share/backgrounds/oni-blue/` (`dark/`, `light/`; `all/` is copied into both by
  `build_files/build.sh`).
- The inspired set: 53 pictures in seven styles, on the installer only:
  `installer/files/usr/share/oni-blue/wallpapers/inspired/`. Made for Oni Blue with AI
  image tools, so they're ours and need no credit (owner, 2026-11-29). In git at 4K
  (3840x2400 WebP, quality 82, about 30 MB; the 8K originals stay with the owner).
  Shrink new ones the same way before you add them. The style comes from the
  file name's start (`anime-`, `cinematic-`, `cosmic-`, `painterly-`, `photo-`,
  `pixel-oni-`, `pixel-vivid-`; the list is `STYLES` in `installer/build.sh`).
- `installer/build.sh` writes `/usr/share/oni-blue/wallpapers/index.json` and a
  thumbnail per picture (Pillow, in the OS image). Each entry has a style and a look:
  Oni Blue's by folder, the others by average brightness (light from 0.30, `LIGHT`).
- The installer's Wallpapers screen shows that list, all picked. `finish` copies the
  kept ones into `~/Pictures/Wallpapers/Dark` and `Light` by their look, and points
  DMS there (`wallpaperPath`, `wallpaperPathDark`, `wallpaperPathLight` in
  `~/.local/state/dms/session.json`): Oni Blue's default pair if kept, else the first
  kept one. If only one look is kept, both modes use it. DMS rotates through the folder
  of the current wallpaper, so it shows only what's there. The person can delete or add
  pictures; updates never touch the home folder. The backend copies only ids that are
  in the list.
- WebP needs `qt6-qtimageformats` in the image (Qt's WebP plugin); the build checks for
  `libqwebp.so`.
- Accounts made later (not by the installer) and GNOME use Oni Blue's set in `/usr`, as
  `/etc/skel` and dconf say. It's read-only there.
- **The set in the image is frozen.** Don't add or change wallpapers in
  `system_files/usr/share/backgrounds/oni-blue/`: every PC would download them in the
  next update, and accounts on the `/usr` set would see them. Files that don't change
  cost nothing in updates (they stay in the same image layer). The build checks the
  count (seven of each look).
- New wallpapers go on the installer only: drop them in the inspired folder with a
  style prefix (add a new prefix to `STYLES`, or it shows under its first word). They're
  on the ISO, never in an update. A way for installed PCs to add new ones on request
  (for example a `ujust` download) isn't built yet (board card ONI-109).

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
