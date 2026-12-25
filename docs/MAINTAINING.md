# Maintaining Oni Blue

How the moving parts are put together, and what to do when one of them changes
upstream. Written for whoever updates Oni Blue next, person or agent.

> **Check before you trust this page.** Hyprland, DMS, Fedora and bootc all
> change often. Before you follow a step, check it against the current source: the file
> it names, the upstream code, the version in the image. If something here is wrong or
> out of date, fix this page in the same change.

Useful commands:

```bash
scripts/build.sh                 # build and repack localhost/oni-blue-dx:dev
scripts/test-vm.sh               # build, make the test disk, boot it (oni logs in by itself)
scripts/vm-push.sh <paths>       # small fix into the running test VM, in seconds
scripts/vm-ready.sh              # wait for the test VM, a line per step, fails fast
scripts/vm-checks/run.sh         # every VM check, no typing, live lines, then a summary
scripts/vm-stop.sh               # stop the test VM (forced after 15 s)
scripts/vm-check.sh              # boot it in a VM and run the self-test
scripts/make-iso.sh              # live installer ISO -> output/iso/install.iso
VM_NOGL=1 scripts/run-vm.sh --iso   # try the installer in a VM
scripts/check-credits.sh         # every upstream credited in README.md
python3 scripts/check-translations.py   # every string in every DMS language
python3 scripts/check-build-checks.py   # every build check can fail (no A && B, no bare ! cmd)
```

Build checks run under `set -e`, which ignores a failure in `A` of `A && B` and never
stops on `! cmd`. Write `A; B`, `( ! cmd )`, and `if A; then B; fi` for a step that runs
only sometimes. `scripts/check-build-checks.py` enforces this before every build and in CI:
about 55 checks in build.sh had passed while broken (2026-12-08).

Only one build or VM runs at a time on the build machine. When two sessions share it,
give each VM its own socket folder, so keys and screenshots never reach the other VM:
`VM_SOCKETS=output/<name> VM_HEADLESS=1 VM_NOGL=1 scripts/run-vm.sh --iso`
(`VM_HEADLESS=1` opens no window; drive it through `<name>/monitor.sock`).

The VM window: `run-vm.sh` serves the screen over SPICE on `<sockets>/spice.sock` and
opens virt-viewer's `remote-viewer` on it, when that's installed and QEMU has SPICE
(`-chardev help` lists `spicevmc`); else QEMU's GTK window (`VM_GTK=1` forces it).
Closing the viewer stops QEMU. On x86 the VM gets a USB tablet (the ARM machine already
had one), so neither window grabs the cursor (owner, 2026-11-30: the cursor kept
vanishing in QEMU's window). Screenshots: `screendump` on the monitor still needs
`VM_NOGL=1`, with either window. With GPU acceleration on, the owner's PC once drew
the installer wrong (2026-11-30, QEMU logged `eglMakeCurrent failed: EGL_BAD_ACCESS`);
`VM_NOGL=1` fixed it. Use it whenever the VM's screen glitches.

### The quick test loop (owner, 2026-11-30: "make everything way faster")

A full round (image, ISO, an install typed by hand, checks one by one) took well over
an hour. Now:

- **Offline first.** `scripts/test-*` run in seconds on the host, with fakes for DMS,
  gsettings and the rest. Each new fix that can be tested offline gets one.
- **No ISO for desktop work.** `scripts/test-vm.sh` (build without the ~3 min repack,
  which only published images need; `ONI_RECHUNK=1` keeps it, then `make-disk.sh`, boot) gives a
  test disk whose layer (`scripts/vm-test-layer/`) has the oni / oni login, a serial
  login (`scripts/vm-exec.sh`) and an automatic login to Hyprland (greetd's
  `[initial_session]`, test-only). Build the ISO only when
  `installer/` changes or before a USB write.
- **Small fixes in seconds.** `scripts/vm-push.sh` copies files under `system_files/`
  into the running test VM through the shared folder: `/usr` through a temporary
  overlay (`rpm-ostree usroverlay`, gone at the next restart), `/etc` as is, labels
  restored, `daemon-reload`; `--restart dms|hypr|all` reloads. `/etc/skel` only reaches
  new accounts.
- **A rebuild into the running VM (2026-12-02).** `scripts/vm-update.sh` exports
  `localhost/oni-blue-dx:vmtest` (the test layer on the new build) as an OCI folder in
  the shared folder (`output/vmshare/oci`), then runs `bootc switch --transport oci`
  (first time) or `bootc upgrade` in the VM and restarts it. The VM reads only new
  layers: after a one-line change, 9 of 271 (253 MB, mostly the initramfs that
  `build.sh` remakes). Times: export ~40 s (podman checks every layer), VM update
  ~75 s, restart to the desktop ~40 s. The first switch after a new disk reads all
  layers once (~2½ min): the export's gzip layers have other ids than the disk's.
  Unused layers are deleted from the folder after each export. The VM keeps its
  account and settings, like a real update, so first boot and first login still need
  a new disk (`make-disk.sh`, ~9 min).
- **All checks, no typing.** `scripts/vm-checks/run.sh` copies `check-<name>.sh` into
  `output/vmshare`, starts `in-vm.sh` as a system unit in the VM over the serial login,
  and waits for `vm-checks-summary.txt` (pass and fail counts per check, then every
  FAIL line). It runs `scripts/vm-ready.sh` first (serial console, login, DMS up, oni's
  desktop in front, screens on and unlocked, one screenshot), each step with its own time limit, so a VM that
  isn't ready fails in a minute instead of hanging a check. While checks run it prints
  each result as it lands and, every minute, which check is still running. Each check
  stops after 10 minutes and each screenshot after 30 s (`timeout 30 grim`).
- **Why "unlocked":** a VM left idle for 10 minutes is locked, and its screens are off
  after 5. Checks that press keys then type into the lock screen, and `grim` hangs on a
  screen that's off: a test install left idle for 30 minutes failed half the checks
  (2026-12-09). The step taps Shift through QEMU's monitor and unlocks through DMS's
  `lock unlock` IPC.
- **Why "in front":** GDM 51 opened its login screen on another console after the
  automatic login and switched to it. oni's desktop kept running but drew nothing,
  so `grim` waited forever. `loginctl activate` brings it back (2026-12-01). greetd
  (since 2026-12-01) shouldn't do this; the step stays until a VM run proves it.
- `scripts/vm-exec.sh` types only after it sees each prompt (login:, the password
  prompt in any language, such as Passwort: on a German install, the shell) and returns when the command ends, so a slow getty can't turn the password
  into the user name. A check writes `check-<name>.txt` with lines starting `PASS` or `FAIL`.
  Boot the VM with `VM_RES=2560x1600` first: the title bars check needs a wide screen.
  Add a new check there, in that form. Keys go through `press.py` (a real uinput
  keyboard): Hyprland 0.57 runs no binds for wtype's virtual keyboard. A check that edits
  `plugin_settings.json` restarts `dms.service`: DMS keeps plugin settings in memory.
  `check-i18n.sh` switches DMS's Language to German, then Arabic, for screenshots.
- **Is a DMS popout open?** Since DMS 2.2 every popout (quick settings, a plugin's) draws
  on one shared layer, `dms:popout`, so `hyprctl layers` can't say which one is open. Ask
  DMS: `dms ipc call screenshot getSurfaces` lists the open ones, a plugin's as
  `dms:plugins:<id>` (`check-privacy.sh`). Modals and the overview keep their own layers.
- **Downloads retry.** `build-packages.sh` wraps `curl` (`--retry 4 --retry-all-errors`), and
  `build-hyprbars.sh` retries its `git clone`: a GitHub HTTP 618 stopped a build on
  2026-11-30. Release downloads are pinned with a sha256 (Bibata `BIBATA_VER`, Papirus
  `PAPIRUS_VER`, Phosphor `PH_VER`, Starship's own .sha256): to update one, change the
  version and the sum together. Google Fonts' DMS fonts still come from `main` (OFL, fonts only).
- **Fast rebuilds (2026-12-02).** A local rebuild reuses everything its change didn't touch.
  Before this, every build downloaded ~630 MB and redid every step, even for one QML line.
  - Each build step sees only its own scripts (`hyprbars-ctx`, `icons-ctx`,
    `packages-ctx` in the Containerfile). Editing `build.sh` no longer recompiles the title
    bars or redraws the logo.
  - `build-packages.sh` holds the packages, the package removals and the pinned downloads
    (Bibata, Papirus, fonts, Phosphor, Starship). It runs before `COPY system_files`, so
    editing system files or `build.sh` reuses that layer. It sees only
    `/etc/sysusers.d` and `/etc/greetd/config.toml` from system_files: a new file the
    package install needs goes in the Containerfile's COPY lines above it.
  - RPMs stay in the build cache `/var/cache/libdnf5` (`keepcache=1`). The main stage has
    one cache, and each throwaway stage its own (`id=dnf-hyprbars`, `dnf-xembed`,
    `dnf-icons`): they build at the same time (`podman build --jobs=0`), and two dnf runs
    must never share a cache. Never add `dnf5 clean all`: it empties the cache. The cache is
    never in the image.
  - `scripts/build.sh` skips the PIN test when nothing it tests changed since it last
    passed (`output/.test-pin-passed`: its files, the image's packages and PAM config).
  - CI starts from an empty cache each run, so published builds still download everything.
- **Papirus icons (2026-12-02).** From upstream's release tag, not Fedora's package
  (`papirus-icon-theme` in Fedora 45 is 20250501, over a year behind). Papirus releases
  every month or two with icons for new apps: check
  [its releases](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme/releases),
  set `PAPIRUS_VER` and the sum of `archive/refs/tags/<tag>.tar.gz`. We copy
  `Papirus`, `Papirus-Dark` and `Papirus-Light` (what upstream's `install.sh` copies),
  build each icon cache and keep its LICENSE in `/usr/share/licenses/papirus-icon-theme/`.
  DMS picks the mode's theme (`iconThemeDark`/`iconThemeLight` in skel `settings.json`)
  and writes it to GTK (`icon-theme`, `settings.ini`), Qt (`qt5ct`/`qt6ct`) and the
  portal, but only when the setting is set (its `onChange`), never for a seeded value: at
  startup it only checks drift once it has applied something (`lastAppliedIconTheme`).
  So `gtk-first-apply` (first login) sets `iconThemePerMode` to the value it already has
  through `dms ipc call settings set`, and DMS applies the person's own choice once
  (2026-12-03: before this, Qt apps showed plain icons and light mode kept Papirus-Dark).
  Qt apps read GTK's theme through `QT_QPA_PLATFORMTHEME=gtk3` (`/etc/xdg/uwsm/env-hyprland`,
  the value DMS's own setup uses; qt6ct isn't installed). The DMS launcher and bar don't
  need either: DMS's `IconThemeService` reads its setting directly. If a theme
  name changes upstream, change skel and `90_oni-blue.gschema.override` too: the build
  checks both name themes that exist. The cursor (Bibata) is separate and stays.

### README pictures (`scripts/readme-shots`, 2026-12-04)

The README showcase (`docs/images/showcase/*.webp`) comes from the test VM, never a real
machine. Retake it after a visible change: `scripts/readme-shots/run.sh` (all scenes) or
`scripts/readme-shots/run.sh launcher lock` (some).

- `run.sh` (host) uses the running test VM, or boots one headless at 2560 × 1600 and stops
  it afterwards. It stages `scenes.sh`, the stand-in backend, the colorful wallpapers the
  scenes use and the installer wizard into `output/vmshare/shots`, runs the scenes as root
  in the VM, and saves full-size WebP pictures (ImageMagick on the host).
- `scenes.sh` (VM): one shell function per picture. Each sets dark or light and a
  wallpaper (mostly the colorful inspired set, a few Oni Blue ones), opens what it shows
  and takes the picture with `grim`. Add a scene: a function, its name in `ALL`, a line in
  the README.
- Size: DMS's saved monitor layout (`~/.config/hypr/dms/outputs.lua`) comes back at every
  Hyprland reload, and a theme change reloads. So `shot` sets 2560 × 1600 at scale 1.6
  (and hides the pointer) again whenever the size changed, and skips a picture that still
  isn't full size.
- Light or dark first, then the wallpaper: with a wallpaper per mode, a wallpaper set
  before the mode switches lands on the other mode.
- Installer pages: the real wizard on the desktop, with `fakebin/sudo` answering
  `sudo -n oni-install` with a stand-in disk and a copy stuck at 46 %. It never runs the
  real backend. The wallpaper list and thumbnails come from the local installer image
  (`localhost/oni-blue-installer:dev`, made by `scripts/make-iso.sh`); without it that page
  is empty. The welcome page isn't shot: it opens with its language list showing.
- Lock screen: a real lock (`lock lock`, then `lock unlock`). DMS's `lock demo` shows its
  edit bar and stays up until DMS restarts; IPC can't close it.
- Steam: installed from Flathub on first run and shown at its sign-in window, never signed
  in. While Flathub fails, the scene skips with a note in `scenes.log`.
- The test VM should be a plain install: apps added while testing show in the launcher.
- Security and AI Tools float and open centered on the screen as it is at that moment, so
  `fit` gives the screen its picture size first and `center` centers the window again.
- Dictation: the first `Alt+Space` question, over a note in Text Editor (floating, so the
  corner shows). If a test left dictation on, the scene turns it off for the picture and
  on again after. A question left open from an earlier press holds dictation's lock and
  the press then does nothing, so the scene closes any first.
- Blender: installed from Flathub on first run (about 1.3 GB). `blender-scene.py` builds
  the scene in the background and saves Blender's preferences with the splash off, so the
  window opens straight to it. It runs on Mesa's software OpenGL in the VM.
- No overview picture: in the VM, Hyprland's window capture (`hyprland_toplevel_export`)
  fails ("Ending recording due to screencopy failure" in DMS's log), so the overview shows
  only app icons. Shoot it on real hardware, or add a scene once the VM captures windows.
- Blur: Hyprland's blur radius counts screen pixels, so at scale 1.6 the glass would blur
  less than on a normal screen and look blotchy. `screen` sets DMS's radius times the scale
  (8 → 13) for the pictures and puts it back at the end.
- The board picture (`docs/images/board-{dark,light}.svg`) is drawn by hand from the
  board: update its cards with the README's "Built in the open" list.

## DMS (Dux Modular Shell)

**Rule: DMS is never modified.** We change what it reads, never its code
(`.claude/rules/dms.md`). The build fails if `rpm -V dms dms-cli dux-qt-runtime` shows a
change.

**Pinned at 2.2.1** (2026-12-20, `build_files/packages.txt`): `dms` and `dms-cli` 2.2.1,
`dux-qt-runtime` 0.4.88, `dux-greeter`, `dux-files` and `dux-search` 2.2.1. Move them
together with the `oni-update-dms` skill. How DMS 2.2 is put together:

- **The shell is inside the program.** `/usr/bin/dms` (the `dms-cli` package) carries
  DMS's QML. At each login `dms run` unpacks it to `/run/user/<uid>/dms-shell/<rev>` and
  names that folder in `/run/user/<uid>/dms.path`. That costs about 53 MB of memory per
  logged-in user (Idle memory). No package ships these files on disk, so nothing sets
  `DMS_SHELL_DIR` (build.sh fails if our files or the session's environment set it:
  `.claude/rules/dms.md` → Checks). If `/usr/share/quickshell/dms` comes back, build.sh
  fails too: point `DMS_SHELL_DIR` at it again. The owner's approval covers that path
  only; any other path needs the owner.
- **dux-qt-runtime instead of Quickshell.** The shell runs as `dms qs -p <folder>`: dms
  loads `libdux-qt-runtime.so.0`, a Quickshell fork, into itself. The greeter and Dux
  Files load it too. It uses Qt's private API, so it must be built against the exact Qt
  in the image: upstream asks packagers to rebuild it at every `qt6-qtbase`,
  `qt6-qtdeclarative` or `qt6-qtwayland` update (DMS 2.2.0's release notes). Its pin
  names the version only (`dux-qt-runtime-0.4.88`), so the COPR's rebuilds come in by
  themselves. `quickshell` (`qs`), which stays for our own windows and greenboot's
  check, is the same, unpinned. build.sh fails while either was built against another
  Qt than the image's (`--version --verbose` says `Qt: 6.12.1 (built against 6.12.1)`):
  Fedora moved Qt and a COPR hasn't rebuilt yet. Wait for the rebuild; published images
  stay on the last good build meanwhile. If it never comes, ask the owner.
- **The build reads DMS's files from DMS's own unpacking.** build.sh runs `dms doctor` as
  nobody with `XDG_RUNTIME_DIR` in `/tmp` (any command that looks for the shell unpacks
  it), and calls that folder `$DMS_QML`. It's never shipped and nothing runs from it: the
  greeter colors use its matugen templates, our icon font is copied from it (below), and
  the checks grep its QML. For the same files on your PC, read `dms.path`.
- **Our windows' icon font** (Material Symbols Rounded, Apache-2.0) is copied from DMS's
  unpacking to `/usr/share/oni-blue/fonts/` with its license, because DMS's own copy is
  only in memory while DMS runs.
- **A polkit rule ships in the dms package** (`/usr/share/polkit-1/rules.d/dev.duxlabs.shell.rules`):
  a wheel user in an active local session sets the time zone, and runs
  `dms browser-policy` (Chromium's theme color policy), without a password. It's DMS's
  file and stays as it is; a stricter rule of our own in `/etc/polkit-1/rules.d` is the
  owner's call (none yet).

DMS is also the password prompt (its `PolkitService`). Don't add another polkit agent:
the first one to start takes the session, and DMS's prompt then never shows.

What we do instead:

| What | Where | Notes |
|---|---|---|
| Settings, seeded once | `system_files/etc/skel/.config/dms/` | Only keys DMS has. Look each key up in DMS's `Common/settings/SettingsSpec.js` first |
| Our plugins | `system_files/etc/xdg/quickshell/dms-plugins/<id>/` | DMS's system plugin folder. They update with the OS, and DMS skips its git update check there (no "repository does not exist") |
| Plugins page shows all | nothing (DMS's default) | DMS's `pluginViewFilter` (`Common/CacheData.qml`) is "all" since DMS 2.2, so the list shows plugins that are switched off too (owner, 2026-11-30). `build.sh` fails if DMS goes back to "enabled", which hides a plugin once it's switched off: then seed `system_files/etc/skel/.cache/dms/cache.json` again with `pluginViewFilter: "all"` and DMS's `configVersion` (the rules allow that file) |
| Which plugins are on | `system_files/etc/skel/.config/dms/plugin_settings.json` | `"<id>": {"enabled": true}` for new accounts. Older accounts switch a new plugin on in Settings → Plugins |
| Plugin policy | `system_files/usr/share/dms/cli-policy.json` | Packager policy DMS reads at `dms run`: home-folder plugins and the plugin browser are off. `ujust dms-plugins on` writes `/etc/dms/cli-policy.json`, which wins. A policy file that fails to parse turns *every* DMS policy switch on, so keep it valid JSON |

**When DMS updates** (a new version in the COPR reaches the image only when you move its pin, above):

1. Get its source at the new tag: `output/dms-src` (QML in `quickshell/`, Go in `core/`).
   `quickshell/DCommon` is a git submodule: clone it too, or read the unpacked shell
   (`dms doctor` as above), which has everything the program carries.
2. Check the plugin API our plugins use: `Modules/Plugins/` (PluginComponent,
   PluginSettings, the setting components), `Quickshell.Hyprland` events, `Theme` colors.
3. Check every settings key in our seeded `settings.json` still exists in `SettingsSpec.js`.
   If DMS's `settingsConfigVersion` (`Common/SettingsData.qml`) moved, move the seed with
   DMS's own code: load `Common/settings/SettingsStore.js` with `loadScript` from DMS's
   `quickshell/tests/qml-script.mjs` in node, run `migrateToVersion(seed, <new version>)`,
   keep the key order and read the diff (2.2.1, 42 to 52: `animationDuration` 139 became
   `motionDuration` 0, the fastest step; the CPU and memory widgets became `sysmon`).
4. Check the policy keys in `core/internal/clipolicy/clipolicy.go`, and that
   `/etc/xdg/quickshell/dms-plugins` is still the system plugin folder
   (`Services/PluginService.qml`, and `HasUpdates` in `core/internal/plugins/manager.go`).
5. Build, then test in the VM: each plugin loads, Settings → Plugins shows no errors.
6. The lock screen after a DMS restart: `lock isLocked` and `lock lock` still exist in
   `Modules/Lock/Lock.qml`'s IPC, and `scripts/vm-checks/run.sh relock` passes. If DMS
   always locks again by itself at start (`followLoginctlLock`), `oni-dms-relock.service`
   can go (Sleep and battery).

### Our plugins

DMS 2.1.2 renamed its widgets: `DankIcon` is now `DIcon` from `qs.DCommon.Widgets`
(`DankButton` → `DButton` and so on). The old names still work but log a deprecation
error for the plugin each time DMS loads it, so our plugins use the new names. When DMS
renames more (`Common/Deprecation.qml` lists them), follow it (`oni-update-dms`).

| Plugin (id) | What it does | Notes |
|---|---|---|
| Window transparency (`windowTransparency`) | Quick settings tile and bar button: solid windows, or DMS's Window opacity. Right-click opens DMS Settings at Window opacity | Only sets DMS's `hyprlandWindowOpacity` (100, or the value it remembers in its plugin data). Never Hyprland itself. The tile's right-click: see Oni Audio below (same `PluginInstanceHost` parent); it opens `compositor_layout` and `SettingsSearchService.navigateToSection("hyprlandWindowOpacity")` |
| Oni Audio (`oniAudio`) | Quick settings row: speaker and volume slider; click for outputs and inputs, right-click to mute | See Oni Audio below |
| Light or Dark (`oniLightDark`) | Quick settings tile and bar button for DMS's light / dark mode | `Theme.setLightMode`, like DMS's Dark mode tile. DMS has no bar widget for it (2.1.2, 2.2.1) |
| Title bars (`titleBars`) | Dash tab for hyprbars: Auto / Show / Hide per window, All windows, buttons, Undo | Runs `hyprbars-toggle`, which writes `~/.config/hypr/hyprbars-*.txt` and runs `hyprctl reload`. See Title bars below |
| Bring apps forward (`oniNotifyFocus`, "Notification buttons" until 2026-12-20) | Brings an app forward right after you click a button on its notification, when Hyprland only marked it urgent, or its tray icon while its window is open elsewhere | See Notifications |
| Lid (`oniLid`) | What closing the lid does, per account, on battery and plugged in: Sleep or Keep running. Turns the laptop's screen off (or away, with another screen) while the lid is closed | Holds logind's lid lock; see Sleep and battery → Lid and keys |
| Wisp (`wisp`) | Glowing "Opening …" note when a shortcut opens an app | See below |
| Oni Color Picker (`oniColorPicker`) | `Super+Shift+C` → `dms ipc call oni-color-picker pick`; card, formats, recent colors | Uses hyprpicker, falls back to `dms color pick`. Not DMS's own `color-picker` IPC target |
| Oni Emoji (`oniEmoji`) | Launcher plugin, trigger `:` (`Super+.`) | Data: `unicode-emoji` + `cldr-emoji-annotation`. Recents in `~/.local/state/dms/plugins/` |
| Oni UPS (`oniUps`) | Bar widget + daemon reading NUT (`upsc ups@localhost`), or UPower for a USB UPS with no NUT set up (charge, wall or battery, time left; no load or power use; only for the default `ups@localhost`) | `oni-setup-ups` enables `nut.target` too: each NUT service is `WantedBy=nut.target` only, so without it NUT stopped at the first restart and the widget hid itself (found 2026-12-15). `oni-ups-boot.service` finishes setups made before that, once. Starts off (no `upsc` polling without a UPS); the bar entry is on, so a plugin that is off shows nothing. `oni-setup-ups` sets NUT up and turns the plugin on: through `dms ipc call plugins enable\|disable oniUps` while DMS runs (DMS owns both files and could overwrite a `jq` edit; its IPC can't set the bar list, so it only checks the entry and says how to turn it on), with `jq` on the files only when DMS isn't running |
| Gestures (`oniGestures`) | Settings page for touchpad swipes and pinches | See below. Writes nothing; DMS saves its choices |
| Web apps (`oniWebApps`) | Daemon: labels web apps in the launcher by browser and profile, or hides them | See below. Changes DMS only through `SessionData`'s own per-app functions |
| Launcher (`oniLauncher`) | Oni Blue's launcher: the keys, the gesture and its dock button open it through `oni-launcher` | See Launcher below. Runs DMS's own launcher engine; `ujust launcher oni\|dms` |
| Privacy controls (`oniPrivacy`) | Bar: microphone, camera and screen share, a popout to mute, turn the camera off, stop a share | In the bar instead of DMS's `privacyIndicator` for new accounts. Reads DMS's `PrivacyService` and Quickshell's PipeWire; see Privacy controls below |
| What's new (`oniWhatsNew`) | Window with the release notes: waiting for a restart, then the newest 5 builds | Opened only through its IPC (`dms ipc call oniWhatsNew open`) by `/usr/libexec/oni-blue/whats-new show`: the notification's button, the launcher entry, the plugin's settings page. It reads `~/.cache/oni-blue/whats-new.json`, which `whats-new` writes. When it's off (accounts older than it), a click switches it on through DMS's `plugins enable` IPC. [RELEASES.md](RELEASES.md) → Release notes |
| Your Style (`oniPresets`, once "Presets") | Dash tab and launcher entry: keys, gestures and scrolling like Windows, Mac or GNOME | See Presets below. All changes go through `/usr/libexec/oni-blue/presets`, which uses DMS's own CLI and IPC |

Third-party ideas we rebuilt as our own get a credit line in README.md → Credits, and keep
the original MIT notice next to any code we kept.

### Updates never rewrite DMS settings

Owner rule (2026-11-29): a choice made in DMS stays. DMS's files
(`~/.config/dms/settings.json`, `plugin_settings.json`, `~/.local/state/dms/session.json`)
are seeded once from `/etc/skel` when the account is made, and the installer writes the
new account's choices once. Nothing at login or after an update writes them. Plugins
change DMS only through DMS (`SettingsData.set`, `savePluginData`), and only on a click.
The build fails if any file in `/usr/bin`, `/usr/libexec/oni-blue`, systemd, profile.d,
autostart or our just files names those files, except `oni-setup-ups` (writes, only when
the user runs it) and `self-test` (reads). Adding one means adding it to that check on
purpose, and it must never run by itself. A new default goes in `/etc/skel` and reaches
new accounts only.

### Known DMS and Dux Files bugs (not ours to patch)

**Settings → Network → Firewall reads only firewalld and ufw** (DMS 2.2). DMS shows that
page whenever the `firewalld` or `ufw` program is there (`core/internal/server/firewall/types.go`,
`Installed()`; `SettingsTabs.qml` hides `firewallOnly` pages otherwise). With firewalld
installed but off, it said "no rules apply" while ours were on, and its hint would have
put Fedora's zone (SSH open) in charge. No DMS setting or policy key hides the page, so
firewalld left the image (owner, 2026-12-20; no upstream request, owner's call): the
page is gone, and `build.sh` fails if firewalld or ufw comes back. Someone who installs
firewalld with rpm-ostree gets the page back, which is right then. Check on each DMS
update that `Installed()` still looks only for those two.

The 2.2.1 releases fixed the three we tracked before (checked in their source,
2026-12-20): Super+E jumping to another workspace
(https://github.com/duxlabs-dev/dux-files/pull/118), overview previews turning into
icons (https://github.com/duxlabs-dev/dux-shell/issues/4514) and Software updates
offering an installed update again (our https://github.com/duxlabs-dev/dux-shell/pull/4555).
A new one goes here: what happens, where in DMS's source, how to reproduce, the upstream
link, and "check on each DMS update".

### Where DMS has a setting, the default goes in DMS's setting

If we set a Hyprland key ourselves that DMS also has a setting for, DMS Settings shows
one thing while ours does another, or the user's change does nothing. So the default
goes in DMS's own key (seeded in skel `settings.json`, or by the installer), and our Lua
leaves it alone. Found and fixed on 2026-11-29:

| What | DMS key | Was |
|---|---|---|
| Num Lock at startup | `keyboardNumlock: true` | `numlock_by_default` in `general.lua`: DMS's switch showed off and turning it off did nothing |
| Tiling layout | `hyprlandTilingLayout: "dwindle"`, `hyprlandDwindlePreserveSplit: true`, `hyprlandDwindleSmartSplit: false`, `hyprlandDwindleForceSplit: 2` (Right) | DMS showed Layout "Off". Our dwindle values stay in `general.lua` for older accounts; DMS's file wins once Layout is set |
| Keyboard layout from the installer | `keyboardLayouts` (installer `setjson`) | A `kb_layout` line at the end of `hyprland.lua`, after DMS's file, so DMS Settings → Keyboard couldn't change it |
| Cursor | DMS's "System Default" reads gsettings `cursor-theme`: `/usr/share/glib-2.0/schemas/90_oni-blue.gschema.override` makes that Bibata | "System Default" meant Adwaita, so changing only the size switched the cursor to Adwaita |
| DMS's own title bars | `floatingWindowTitleBars` is read (never written) | Our no-bar rule left DMS windows with no title bar when that setting was off |

Still ours, with no DMS setting: window corner shape (`rounding_power`), dwindle
`precise_mouse_move`, `hover_icon_on_border`, the 1x scale for unknown screens (DMS's
`outputs.lua` replaces it once Displays is saved).

Animations are DMS's own "DMS" style (owner, 2026-12-20, after a side-by-side video of
the four styles in the VM). DMS 2.2's Animations page (`compositorAnimationPreset`,
`compositorAnimationSlowdown`, `compositorAnimationOverrides`) writes `animations.lua`
only once something there changes, and that file then wins. Until then the page shows
its default style, so ours must be that same style: `build.sh` runs DMS's own generator
(`Common/CompositorAnimations.js`, `generate("hyprland", {})`, unchanged, with node,
from the shell DMS unpacked at build) into `/usr/share/oni-blue/hypr/animations-dms.lua`,
and `general.lua` loads it. A new DMS brings its new style along; the build fails if the
default preset stops being "dms" or the output loses its usual lines. Oni Blue's slide
style (slide from the bottom, `slideSmooth`) ran until then; DMS can't express it (no
slide style, no custom curve), which is why it went.

Default browser: the picker keeps links (owner, 2026-11-30). Browsers make themselves
the default (a browser's "Make default", Chromium's `xdg-settings`, Firefox through GIO),
and that showed in DMS Settings → Default apps and took links from the picker. So "Keep
the picker as the default browser" starts on again (it was off from 2026-11-29, when DMS
won). `oni-browser-default.path` puts the picker back and shows that browser first in
it, with a notice saying how to turn this off. A pick in DMS Settings can't be told
apart from a browser's own (Firefox writes the same four types DMS does), so it's
treated the same; the person turns the setting off (or `ujust browser-picker off`) to
let another default stay. Accounts whose picker settings were saved with the old
default keep their saved value (we don't rewrite them).

### GTK 3 apps in light and dark (DMS's GTK colors)

- GTK 3 apps read gsettings `gtk-theme`, not `color-scheme`. Our gschema override starts
  it at `adw-gtk3-dark`. DMS switches it between `adw-gtk3` and `adw-gtk3-dark` with the
  mode only after "Apply GTK colors" (DMS Settings → Wallpaper & colors → App theming)
  has run once: that makes DMS's own copies of adw-gtk3 in `~/.local/share/themes/`
  (with `.dms-copy`) and the `dank-colors.css` imports. Without it, DMS's `gtk.sh patch`
  exits 2 and never touches `gtk-theme` (ONI-167: a new account stayed dark in light mode).
- DMS has no setting or IPC for that button. `oni-gtk-first-apply.service` (user,
  global, Hyprland only, `ConditionUser=!greeter`, never on the live USB) runs
  `/usr/libexec/oni-blue/gtk-first-apply` at a new account's first login, while the
  `/etc/skel` marker `~/.local/state/oni-blue/gtk-apply-pending` is there. It removes
  the marker first, waits up to 3 minutes for DMS's first `dank-colors.css` (GTK 3 and
  4), then runs DMS's own `scripts/gtk.sh` (in the folder the running DMS names in
  `$XDG_RUNTIME_DIR/dms.path`) `apply` and
  `patch`, unchanged, and sets `gtk-theme` the way DMS's `refreshGtkTheme` does. It
  does nothing when the person already has a `dank-colors.css` import or another GTK
  theme. Accounts made before an update have no marker and stay as they are.
- This calls a DMS script by its path, not a setting (DMS rule: allowed, since nothing
  in DMS changes; the owner was told). **When DMS updates:** compare `gtk.sh` (its
  `apply`/`patch` modes and exit codes 0, 2, 3) and `Theme.qml`
  (`applyGtkColors`, `patchGtk3colors`, `refreshGtkTheme`) with `gtk-first-apply`.
  The build checks the script is still there. Offline test:
  `scripts/test-gtk/run.sh [path/to/gtk.sh]` (18 checks; fakes gsettings, dms and the running DMS's `dms.path`).

### Night light and the brightness slider

Owner, 2026-11-30: brightness in quick settings, right of the volume slider, and night
light on, timed by the place from setup. All DMS keys (looked up in DMS 2.1.2):

- Quick settings: `brightnessSlider` next to `plugin_oniAudio` (our sound row, which took
  `volumeSlider`'s place on 2026-12-03) in skel `controlCenterWidgets`, the owner's
  layout (7 columns, `controlCenterColumns`). `build.sh` checks both are there.
- Night light, skel `session.json` (`Common/settings/SessionSpec.js`):
  `nightModeEnabled` and `nightModeAutoEnabled` true; temperature, hours and transition
  left to DMS (4500 K at night, 6500 K by day, 18:00 to 06:00, 60 minutes, starting at
  sunset). Until 2026-11-30 skel set 5300 K; the owner saw almost no difference.
  `nightModeAutoMode` and `latitude`/`longitude` come from the installer (Installer ISO).
  `nightModeUseIPLocation` stays off: it asks ip-api.com over plain http.
- Brightness devices (DMS's own backend, `core/internal/server/brightness`, no
  ddcutil): a sysfs backlight (laptops, through logind), DDC/CI for monitors (it opens
  `/dev/i2c-N` read-write itself), and "software" dimming through gamma for any other
  output (monitors without DDC/CI). With none, the slider shows greyed out. A QEMU VM
  (virtio-gpu) has no gamma table, so Hyprland refuses gamma there: no software dimming,
  and night light shows no tint. `check-nightlight.sh` notes it instead of failing.
- DDC/CI needs `i2c-dev` (`/usr/lib/modules-load.d/oni-blue-i2c-dev.conf`; fwupd loads
  it too) and access for the person at the computer:
  `/usr/lib/udev/rules.d/60-oni-blue-ddc.rules` tags graphics cards' I2C buses (PCI
  class `0x03*`) `uaccess`. It is ddcutil's own `60-ddcutil-i2c.rules`, without the
  ddcutil package (1.6 MB and i2c-tools, which DMS doesn't use). No service, no RAM.
  Upstream ddcutil notes that `uaccess` can briefly fail after resume; DMS rescans then.
- Update: after a DMS update, check that `SessionSpec.js` still has these night mode
  keys and `SettingsSpec.js` still has `brightnessSlider`; check ddcutil's rule for
  changes (`dnf download ddcutil`, `/usr/lib/udev/rules.d/60-ddcutil-i2c.rules`).
- Accounts made before 2026-11-30 keep their own quick settings and night light (seeded
  once). DMS's quick settings Edit adds the slider; Gamma control sets the rest.

### Oni Audio (`oniAudio`, ONI-210)

Owner, 2026-12-03: one quick settings row for sound in place of DMS's volume slider and
its output and input tiles, which split the job and hide the devices behind a click. The
owner chose one widget in one row: the speaker and the slider. Click the speaker for the
devices, right-click to mute; the plugin's settings swap the two (`click`: `devices` or
`mute`). Named Oni Audio so it reads apart from DMS's own audio widgets.

- How: a `control-center` plugin (`PluginComponent`'s `cc*` properties, DMS 2.1.2
  `PLUGINS/README.md`). DMS draws the tile (`PluginTile` → `CcTile`). A plugin tile only
  shows its own content (`ccExpandedContent`) under a header, so one row needs more:
  DMS makes the plugin's instance inside the tile (`PluginInstanceHost.create()` →
  `createObject(root)`, and the host is a child of `PluginTile`). So `parent.parent` is
  the tile, and the plugin fills its `bodyContent` slot ("Replaces the icon and labels
  inside the body; the chrome, focus and activation stay") with the row, and sets `bare`
  (no pill behind it, like DMS's own slider). Found once, not as a binding (that loops).
  No DMS file changes.
- The devices: `ccDetailContent` (a list of outputs, then inputs, in DMS's `CcListRow`).
  Above the inputs, the mic's level: DMS's own `AudioSliderRow` with `isInput` (owner,
  2026-12-25: there was no mic slider to find). `micHeight` makes room for it.
  The speaker calls the tile's `clicked()`; with `ccWidgetIsToggle: false` and a detail,
  `PluginTile` opens DMS's detail band under the row. A click on the slider sets the
  volume (and unmutes).
- Audio goes through DMS's `AudioService`, like its own `AudioSliderRow` and
  `CcAudioDevices`: `AudioService.sink.audio.volume` / `.muted`,
  `setDefaultSinkByName` / `setDefaultSourceByName`, the device filter (`node.audio`, not
  a stream, not in `SessionData.hidden*DeviceNames`), `displayName`, `volumeIconName`.
- Window transparency's tile uses the same parent to add a right-click (`MouseArea`,
  right button only, so left clicks reach the tile).
- New accounts: the owner's layout in skel `controlCenterWidgets` (`plugin_oniAudio` w
  3.5, h 1, where `volumeSlider` was), no `volumeSlider`, `audioOutput` or `audioInput`,
  and `"oniAudio": {"enabled": true}` in skel `plugin_settings.json`. `build.sh` checks
  both. Older accounts keep their layout: turn the plugin on in DMS Settings → Plugins,
  then add it with quick settings' Edit.
- Words: all from DMS's own translations, except "Input" where DMS has none, "Output" in
  ru and zh_CN (DMS's word means a monitor), and the settings page's four lines.
- Test: `scripts/vm-push.sh system_files/etc/xdg/quickshell/dms-plugins/oniAudio`, then
  `scripts/vm-checks/run.sh audio-widget`. It makes two null sinks and two null sources,
  clicks the real row (right-click mute, slider, the speaker's device list) and reads the
  result back with `pactl`. It changes only oni's `controlCenterWidgets` and puts that
  key back after.
- Update: after a DMS update, check that these still exist: `PluginInstanceHost` making
  the instance with the host as parent, inside `PluginTile`; `CcTile.bodyContent`, `.bare`,
  `.clicked`, `.expandClicked`; `PluginTile`'s `cc*` names and its click → detail rule;
  `CcListRow`, `CcGroup`, `CcSectionLabel`, `DSlider` (`valueOverride`, `isDragging`,
  `sliderValueChanged`) and the `AudioService` names above. Then run the VM check.

### Moving DMS settings to another computer

`dms backup create -o file.tar.gz` saves `~/.config/dms` (settings, plugin settings,
themes, plugins); `dms backup restore file.tar.gz` puts it back and moves the current
one aside. It leaves out `~/.local/state/dms/session.json` (wallpapers, light or dark,
night light) and the Hyprland files DMS writes (`~/.config/hypr/dms/`, including
your keybinds in `binds-user.lua`). Copy those by hand. To turn someone's settings into
Oni Blue defaults: diff them against `system_files/etc/skel/.config/dms/settings.json`,
take only the keys we mean to change, and drop personal ones (weather location,
wallpaper paths with a user name, recent items).

### Gestures

- DMS has no touchpad gesture settings for Hyprland (checked in 2.1.2 and upstream,
  2026-11-29: "Pinch sensitivity" is niri-only; still none in 2.2.1), and no plugin in DMS's registry does
  it. So the owner asked for our own plugin; DMS itself isn't changed.
- `oniGestures` is a daemon plugin with a settings page (DMS Settings → Plugins →
  Gestures). A plugin can't add its own item to the Settings sidebar; its page sits
  under Plugins, and Settings search finds it. DMS saves the choices in
  `~/.config/dms/plugin_settings.json`; after a change the page runs `hyprctl reload`.
- `/usr/share/oni-blue/hypr/gestures.lua` (loaded from `general.lua`) reads that file
  (never writes it) and calls `hl.gesture`. Defaults are in both `gestures.lua` and
  `GesturesSettings.qml`: keep them the same. No `oniGestures` entry (accounts made
  before the plugin): it does nothing, and the old lines in `dms/binds.lua` work.
- It wraps `hl.gesture`: later 3- and 4-finger lines from `dms/binds.lua` are skipped
  (older accounts have copies of the defaults there), and lines from anywhere else
  (`binds-user.lua`, `hyprland.lua`) unset ours and win. Two gestures on the same
  fingers and direction make a Hyprland config error, which this avoids.
- Hyprland 0.57's Lua has no `dispatcher` gesture action: commands are Lua functions.
  `hl.gesture` returns nothing and `unset` needs the same fingers, direction and mods.
- Test without a VM: `Hyprland --i-am-really-stupid --verify-config -c test.lua` in
  the image, with a test `HOME` and a `test.lua` that wraps `hl.gesture` to log calls,
  then `dofile`s `general.lua`, `dms/binds.lua` and `binds-user.lua`. Note
  `debug.getinfo` levels: called through `pcall` adds one.
- **Switch apps** (`switchApps`, sideways swipes only; the Windows preset's four
  fingers since 2026-12-03, three switch desktops): two gestures, left →
  `hl.dsp.window.cycle_next({ next = false })`, right → `cycle_next()`.
- **Show the desktop** (`desktop`) closes DMS's overview instead when it's open (its
  layer `dms:workspace-overview` is in `hyprctl layers -j` only while open; DMS's IPC
  has no getter). So three fingers down in the Windows preset leave the overview, as
  in Windows. Check the namespace in `Modules/WorkspaceOverlays/HyprlandOverview.qml`
  after a DMS update.
- **Touchscreens and tablets mirror the touchpad** (owner, 2026-12-04). Hyprland has
  no touchscreen gestures of its own (only `workspace_swipe_touch`, an edge swipe), so
  the image builds [hyprgrass](https://github.com/horriblename/hyprgrass)
  (`build_files/build-hyprgrass.sh`, in the hyprbars stage, pinned in
  `hyprland-pins.sh`). The top of `gestures.lua` loads it and adds, for 3 and 4 fingers,
  a swipe (any direction) and a pinch with the `emulate_touchpad` action. In Lua that
  action replays the touch as a touchpad gesture with the same fingers, so the screen
  does whatever the touchpad does and nothing is set twice. It runs before the early
  return, so older accounts' `dms/binds.lua` gestures are mirrored too. One and two
  fingers stay the app's. hyprgrass also holds touches for 40 ms
  (`hold_touches`), and three fingers or more never reach the app.
  - Our one patch (`build-hyprgrass.sh`, guarded): `emulate_touchpad` passed a pinch's
    movement but not its `scale` or `rotation`, so Hyprland never saw a pinch. If the
    guard fails after an update, check whether upstream fixed it, then drop or port it.
  - One screen width of finger travel is one `workspace_swipe_distance`: the desktop
    follows the finger 1:1, and less than half a screen (the cancel ratio) springs back.
  - No touchscreen in the test VM: `output/vmshare/touch.py` makes a uinput
    touchscreen (`INPUT_PROP_DIRECT`, multitouch slots) and swipes with N fingers.
  - Not checked on real hardware yet (2026-12-04): how far a finger moves for one
    desktop. `workspace_swipe_distance` is the touchpad's; hyprgrass's `sensitivity` or
    the gesture's `scale` tune the screen if it feels off.
- **IPC for the Your Style app.** The daemon (`Gestures.qml`) answers
  `dms ipc call oniGestures ping | get <key> | set <key> <value>`. `set` accepts only the
  keys and values the settings page offers, saves through `PluginService.savePluginData`
  (as the page does) and runs `hyprctl reload`. Keep its `allowed` table the same as
  `GesturesSettings.qml`, `gestures.lua` and `GESTURES` in the presets helper.

### Wisp

- `system_files/usr/share/oni-blue/hypr/general.lua` wraps `hl.dsp.exec_cmd` and `hl.bind`.
  Each exec shortcut writes `<count>\t<keys>\t<description>\t<command>` to
  `$XDG_RUNTIME_DIR/oni-wisp`, then runs as before. Other binds pass through unchanged.
  This only works because general.lua loads before DMS's `dms/binds.lua`.
- The plugin watches that file, shows the pill on the focused screen (layer `oni-wisp`,
  overlay, no input), and fades out on the Hyprland events `openwindow`, `openlayer`
  (not `dms*`) or `activewindowv2`.
- Calm on purpose (owner, 2026-11-29): it says "Opening <app>" and nothing else, no
  "Still starting…" and no check. The surface is a full-width strip, so it never
  resizes; a second shortcut fades the words over and eases the pill's width.
- The window is a `LazyLoader` (`active: shown`): built on a press, destroyed 380 ms after
  the fade-out, so nothing stays in memory at idle. Its look flips on in
  `Component.onCompleted` (`win.on`), so the first note still animates in. The words' fade
  is `root.wordsOpacity` (the window may not exist). A press during the fade-out keeps the
  window (`unmapTimer.stop()`); a press on another screen, or a screen change, moves it.
  The color picker card (`oniColorPicker/ColorCard.qml`) works the same way.
- "Apps only" means the command contains `uwsm app`, `app2unit`, `gtk-launch` or `flatpak run`.
- **When Hyprland's Lua API changes** (`/usr/share/hypr/stubs/hl.meta.lua`): check
  `hl.bind`, `hl.dispatch` and `hl.dsp.exec_cmd` still look the same. If the wrapper
  fails, it does nothing (pcall), and shortcuts still work.

### Web apps

- A daemon plugin (`OniWebApps.qml`) plus a settings page. It finds web apps in DMS's own
  list (`DesktopEntries.applications`, entries whose `Exec` has `--app-id=`), and gets the
  browser and profile names from `browser-picker --web-apps-json` (one parser for the
  browsers' files). It joins them by desktop id, or by app id + profile folder.
- **Labeled** writes an override per app: `comment` "Chrome · Work", and `name`
  "Gmail · Work" when the same name shows in 2+ profiles. **Hidden** hides the raw entry.
  The real entries stay, so grid, list, search, pins and usage history keep working.
- It writes only through DMS's functions, never `session.json` (DMS keeps that file in
  memory and its next save would undo an outside edit): `SessionData.setAppOverride`,
  `getAppOverride`, `clearAppOverride`, `hideApp`, `showApp`, `isAppHidden`. It waits for
  `SessionData._hasLoaded` (and no `_parseError`), because DMS drops saves before that.
- What it set is in plugin state (`~/.local/state/dms/plugins/oniWebApps_state.json`):
  `owned` (per app: the override it wrote, whether it hid it), `releasedName` and
  `releasedHide`. If an override no longer equals what we wrote, or an app we hid is shown,
  the person took over: that app goes on a released list and is never renamed or hidden
  again. An override or hide we didn't make is never touched.
- It runs again when DMS reloads menu entries (`DesktopEntries` `applicationsChanged`), when
  `appOverrides` or `hiddenApps` change, when a setting changes, and every 5 minutes while
  there are web apps (profile renames change no file DMS watches). It shares each scan as
  its plugin global `scan`; the launcher uses that and runs `browser-picker --web-apps-json`
  itself only while this plugin is off. No `launcher` capability in `plugin.json`: DMS
  reloads such plugins on every settings save. Switching the plugin off (Settings → Plugins sets
  `enabled: false`, then destroys the daemon) undoes what it set; a shell restart doesn't.
- `dms ipc call oniWebApps status` prints what it owns and sees; `refresh` scans again.
- **When DMS updates**, check in the source: those six `SessionData` functions and the
  `appOverrides` / `hiddenApps` keys (`Common/settings/SessionSpec.js`); that the launcher
  still uses the override's `name` and `comment` (`transformApp` in
  `Modals/DLauncherV2/ItemTransformers.js`, `applyAppOverride` and the search index in
  `Services/AppSearchService.qml`); that DMS still doesn't reload `session.json` from disk;
  and that `PluginService.disablePlugin` still saves `enabled: false` before unloading.

### Toolbox and distrobox apps (2026-12-05)

An app installed with `dnf` inside a toolbox lands in the container's own
`/usr/share/applications`, which the launcher never sees. So the launcher didn't list it,
and a dock pin had no entry to match the window to.
`/usr/libexec/oni-blue/container-apps` (user timer `oni-container-apps.timer`, 30 s after
login, then every 2 minutes) copies those entries into `~/.local/share/applications`.
The timer starts only when a container exists (its `ConditionPathExists`), so
`oni-container-apps.path` starts it when the first one appears during a session
(2026-12-05: before, apps in a first toolbox showed only after logging in again).

- Containers: `podman ps -a` with the label `com.github.containers.toolbox=true` or
  `manager=distrobox`. Only the container's upper dir (what was added after it was made)
  counts, so the base image's own entries never show up. The upper dir belongs to a
  subuid with mode 0700, so it reads it through `podman unshare`. It reads a container's
  files again when its app folder's time changed, or when one of its copies is gone or
  now belongs to another container, so a copy you delete by hand comes back while the app
  is there. It writes its state (`~/.local/state/oni-blue/container-apps.json`) only when
  something changed, to a `.tmp` file it renames over the old one.
- A copy keeps the entry's own file name, which is the app id its window reports, so
  the dock (Quickshell's `DesktopEntries.heuristicLookup`: id, then `StartupWMClass`)
  matches the window and the pin. When that name is taken (a system app, a Flatpak, a file
  of your own, or the same app's copy from another container), it becomes
  `<container>-<name>.desktop` with a `StartupWMClass` and " (container)" after the name.
- `Exec` goes through `toolbox run -c <name>` or `distrobox-enter -n <name> --`, desktop
  actions too. `TryExec`, `DBusActivatable` and `X-Flatpak*` are dropped. Icons are copied
  to `~/.local/share/oni-blue/container-apps/icons/<container>/` and named by path.
- Copies carry `X-Oni-Container=<name>`, and each container changes or removes only its
  own: after `toolbox rm` of one container, or removing the app inside it, the same app
  from another container keeps its entry. Hidden, terminal and `OnlyShowIn` entries are
  skipped.
- Offline test: `scripts/test-container-apps/run.sh` (folders stand in for containers,
  `bin/podman` for podman; CI runs it) must end with `failed 0`.
- No toolbox made ahead of time (owner, 2026-12-05): `toolbox create` downloads about
  390 MB (`fedora-toolbox:45`, x86, 2026-12-05) and most people never need one. The
  Toolbox app (below) opens the one you have, or offers to make one. Desktop apps come
  from Bazaar; Helium and other browsers that ship for Fedora can go in a toolbox and
  show up like any app.
- Checked in the VM (2026-12-05): an app in a toolbox shows in the launcher and the dock
  with its icon, its dock menu has its actions, Pin to Dock works, and the pin starts it
  again.
- Containers that stopped starting after a restart (ONI-230) were a test-disk fault:
  see the next section.

### Toolbox after a restart (ONI-230)

Fixed 2026-12-05. On test VM disks, toolbox and distrobox containers stopped starting after
the first restart ("must be superuser to use mount", "failed to bind /etc/machine-id"), new
ones too. Real installs don't have the rule that caused it.

- **Cause:** the test login layer (`scripts/vm-test-layer/oni-test-user.conf`) had
  `Z /var/home/oni - oni oni -`, which gave every file in the home to oni at each boot.
  Rootless podman keeps container files owned by the account's subuids. For
  `--userns keep-id` (toolbox, distrobox) it makes a shifted copy of the image's top layer
  (`overlay/<id>/diff1`), where root's files belong to the first subuid. After the chown
  they belonged to oni, which keep-id shows as uid 1000 inside the container, so the
  setuid `mount` ran as a normal user.
- **Fix:** `C /var/home/oni 0700 oni oni - /etc/skel` copies `/etc/skel` as oni, and only
  while the home is missing or empty. `build.sh` fails on any tmpfiles `Z` rule under
  `/home` or `/var/home`.
- **Not upstream:** stock Fedora 45 (podman 6.2.1, toolbox 0.4) has no such rule, and
  `oni-install` makes the home once with `useradd -m`.
  [containers/toolbox#1512](https://github.com/containers/toolbox/issues/1512) shows the
  same error from another cause (fuse-overlayfs missing, 2024).
- **Checked in the VM (2026-12-05):** on fresh storage, `toolbox create` and
  `toolbox run true` work before and after a restart, and the shifted copy keeps its
  owners (`podman unshare stat` on `diff1/usr/bin/mount` gives 1:1). Running the old rule
  by hand (`systemd-tmpfiles --create` with the `Z` line) brings the error back.
- **Older test disks** get the new layer with the next `vm-update.sh` or `make-disk.sh`,
  but their podman storage stays broken: run `podman system reset` (it deletes every
  container and image), then `toolbox create`.
- Over the serial console (`scripts/vm-exec.sh`), give toolbox `</dev/null`. With a
  terminal, `podman exec --tty` hangs there and holds the console until you kill it.

### Where software comes from (owner, 2026-12-05)

One order for any software, the same in the guide, the docs, the website and the
messages below. The owner's rule: people may do anything that doesn't break the
system, and the system explains the better way at the moment it matters.

1. Desktop apps: Bazaar (Flatpak). AppImages: Gear Lever.
2. Command-line tools and services that run as you: Homebrew.
3. Building and testing with Fedora packages: the Toolbox app (a toolbox container).
4. Anything that runs as root (VPNs, drivers, system services): the system. A `ujust`
   command when there is one, otherwise `sudo dnf install` (dnf on ONI BLUE, below).

Where it's written: the guide's "What do you want to install?" (four answers), its app
list and demo terminal (`guide.js`: `initApps`, `HAVE`, `CMDS`), docs/GUIDE.md, README
(Getting apps, FAQ), docs/FEATURES.md, and the website (`web/src/lib/faq.js`,
`web/src/pages/features.astro`). Change them together.

**Say how it installs** (owner, 2026-12-10: "Why are we installing it this way? Let's be
clear... This is something we should always do, not just for this one app"). Everything
that installs software says so before it does, in plain words:
- where it comes from (the maker's repository, download or installer, Flathub, Fedora);
- what's checked (a signature, a checksum, or nothing, and whose);
- where it goes: your home folder, or added to the system;
- how it updates, and what it does to system updates. Home-folder and Flatpak installs
  leave them alone. A package added with rpm-ostree is installed again at every update,
  so updates take a little longer, and when its repository can't be reached that night's
  update stops (`oni-packages` says so when a package holds updates back);
- why this way and not another.

Where it's done: AI Tools (each form's "How it installs" and Details, and `ujust ai info
NAME`; below), the `ujust install-*` commands (a How it installs, Why and System updates
line before the password), and Security → Saved passwords (each manager's line). A new
install screen or command does the same, in the same words.

**Bazaar hides duplicates** (owner, 2026-12-08: "we could block all the tools from Bazaar
that are in there... Not everything should be blocked in Bazaar"). Where the Security app
or AI Tools installs a better copy, Bazaar doesn't list Flathub's, so nobody installs the
one that half works. Better means the maker's own build with what Flathub's lacks:
- `com.onepassword.OnePassword`: 1Password's own package has the SSH agent ssh can reach,
  the CLI's app integration and system unlock (Saved passwords → `sandbox`).
- `me.proton.Pass`: not Proton's (unverified); `ujust install-proton-pass` is.
- `ai.opencode.opencode`, `ai.lmstudio.lm-studio`: unverified; AI Tools installs each
  maker's app with its command line and updates it daily.

Bitwarden, KeePassXC and GNOME Secrets stay listed: the Security app installs those same
Flathub builds. Checked 2026-12-08 against all 3430 Flathub apps (`/api/v2/appstream`)
for every AI Tools and Saved passwords entry: no other has a Flathub copy.

How: Flathub's Bazaar is built with `-Dhardcoded_blocklist_path=/run/host/etc/bazaar/blocklist.txt`,
so the list is `/etc/bazaar/blocklist.txt` (one app id per line, `#` comments; no
patterns in a .txt list). Bazaar sees the host's /etc only with the `host-etc` permission,
which Flathub's build doesn't have. Flatpak reads system-wide overrides only from
`/var/lib/flatpak/overrides`, so `/usr/lib/tmpfiles.d/oni-bazaar.conf` links our
`/usr/share/oni-blue/flatpak-overrides/io.github.kolunmi.Bazaar` (`filesystems=host-etc:ro;`)
there, the way Aurora and Bluefin do (`L`, not `L+`: an override written by hand stays).
Bazaar's docs say what a blocklist does: blocked apps don't show in search or browse;
installed ones stay in the library and keep updating, and the `flatpak` command is
unaffected. Bazaar runs in the background, so a changed list counts from the next login.
Add an id when Security or AI Tools starts installing something Flathub also has; the
build checks the list and that Bitwarden isn't in it.

### dnf on ONI BLUE (owner, 2026-12-09)

The owner: AI tools must be able to install things and work, and "the less modification
that has to happen through a user or through an app would be the best". Hermes Agent's
screen (`hermes computer-use`, its Bot Desktop) runs `sudo dnf install` for Xvnc and Xfce
parts, and plain dnf5 can't change this system: /usr is read-only, and dnf5's own
`--transient` stops working once rpm-ostree has layered a package (it asks `bootc status`,
whose `.spec.image` is null on a layered system). So `/usr/bin/dnf` and `yum` point at
`/usr/libexec/oni-blue/dnf`, a front door; `dnf5` stays Fedora's.

- **The shim** (`/usr/libexec/oni-blue/dnf`, bash) runs `dnf5` as is in a container
  (toolbox, distrobox, the image build), with no `/run/ostree-booted`, without python3, or
  with `ONI_DNF_DOOR=0`. Otherwise `dnf-door`.
- **Install** (`dnf-door`, Python): `ostree admin unlock --transient` (a layer over /usr,
  kept under /var until the next boot), then dnf5 with /usr remounted read-write in a
  private mount namespace (`unshare -m`), the way dnf5's own transient mode does it. So
  the program works at once, and dnf5's output, questions and exit code are what the
  caller sees. What was asked for (dnf5's reason User or Group in
  `/usr/lib/sysimage/libdnf5/packages.toml`, not the dependencies) goes into
  `/var/lib/oni-blue/packages/queue.json`, and `oni-packages-keep.service` layers it with
  `rpm-ostree install --idempotent --allow-inactive` once dnf has been quiet for 10 s, in
  one transaction for a burst. `.rpm` files and URLs are copied to `packages/local/` so
  rpm-ostree has the same file. `--transient` keeps the old meaning: until the next boot.
- **Remove** takes only what was added: `build.sh` writes every package in the image to
  `/etc/dnf/protected.d/oni-blue.conf` (`base-packages`, last step, also in
  `nvidia/build.sh`), and dnf-door refuses those by name before dnf5 would. It runs with
  `clean_requirements_on_remove=False`: some of the image's own packages have nothing
  that needs them, and they're protected. rpm-ostree drops the request at the next boot.
- **Nothing to do / refused:** upgrade, autoremove and mark print "Nothing to do." (the
  image updates as a whole; a note names `ujust update`). Downgrade, swap, distro-sync,
  offline and system upgrades and `history undo/redo/rollback` explain why and exit 1.
  copr, config-manager and versionlock only change /etc: dnf5 as root.
  `dnf copr enable` failed before (`ID=oni-blue` made it look for `oni-blue-45`):
  `/usr/share/dnf/plugins/copr.vendor.conf` says `distribution = fedora`.
- **Not root:** the admin password through polkit (`com.onitsoga.oniblue.packages.policy`,
  `auth_admin_keep`, so DMS's prompt asks once for a burst), then dnf-door again as root.
  No desktop and no terminal to ask in, or the window was closed in the last 2 minutes:
  dnf5's own "requires superuser privileges", exit 1, so a tool that loops doesn't stack
  password windows.
- **sudo without a terminal** (`etc/pam.d/sudo`): an app passing the password to `sudo -S`
  has no TTY, and the security key and fingerprint lines could wait for a touch nobody
  sees. `pam_succeed_if tty !~ /dev/*` skips both then.
- **Hermes's app asks for the password itself** (Bot Screen → Install): its own masked
  card, not the system's dialog, and it hands the answer to `sudo -S`. On 45.20261210.111
  the owner typed it and got "install cancelled: no sudo password provided". That's
  Hermes: its gateway dropped the card's answer, waited 300 s and read an empty
  password, before running sudo at all (hermes-agent #161877, fixed on main 2026-12-10 in
  a174da77; in canary from canary.20261210T065530Z, not yet in a stable release that day).
  AI Tools installs Hermes with no channel, so people get stable. Until stable has it:
  `hermes computer-use screen install -y` in a terminal asks through sudo there and works
  (tested below); the app's screen is ready after it. To try canary once:
  `hermes update --channel canary` (`--set-channel` would keep it there).
- **Who asked:** the nearest known program up the process tree (`AGENTS` in dnf-door:
  Hermes Agent, Claude Code, Codex and 20 more), "you" when a terminal comes first,
  else the program's name. Each change is a line in `packages/history.jsonl` (trimmed past
  2 MB).
- **Tips** for a person in a terminal, before dnf asks: a `ujust install-NAME`, the same
  app on Flathub (`flatpak search`, local catalog, 4 s at most), a Homebrew formula
  (Homebrew's cached name list), NVIDIA's driver → `ujust graphics`. Three lines at most,
  none with `-y`.
- **A restart before keeping** (`oni-packages-boot.service`, only with a queue): what's
  missing goes back into the layer, then keep runs. A package rpm-ostree couldn't keep is
  marked failed; after an image update it's tried again by itself (a newer base often
  has what it needed). **Try again** in System Packages starts
  `oni-packages-retry.service` (a polkit rule lets the active session start it).
- **Updates held back:** a drop-in on `rpm-ostreed-automatic.service` runs
  `oni-packages update-check` after each nightly update. On failure it looks for an added
  package's name in the error and writes `packages/update-blocked.json`; a good update
  removes it.
- **Notifications** (`oni-packages notify`, a user service started by a path unit on the
  `packages/` folder): one per app per action, updated in place (`notify-send -r`) while a burst
  goes on, so 1,000 packages are one notification. Nothing for what you typed (the
  terminal said it), nothing for a quiet restore at boot. Couldn't keep: one notice with
  **Try again**. Updates held back: once per cause, again after a week. It runs only when
  there's history, looks for a few seconds at login, and stays 10 minutes after showing
  something so its buttons work. The path unit watches the folder, not `history.jsonl`:
  dnf-door writes `queue.json` next to it first, systemd re-arms its watch on that
  change in the parent folder, and the history line written a moment later was missed
  (the VM test caught every agent install after the first going unnoticed).
- **ujust and the keep step:** rpm-ostree runs one change at a time and the next one
  fails at once with "Transaction in progress". `/usr/libexec/oni-blue/rpm-ostree-idle`
  waits (20 minutes at most) and every rpm-ostree change in `oni-blue.just` calls it
  first. `--apply-live` works on a system dnf has unlocked; both kinds stay after a
  restart.
- **System Packages** (`/usr/libexec/oni-blue/packages-app`, Quickshell, like AI Tools):
  `oni-packages status` (JSON) every 5 s while open, redrawn only when it changed (focus
  and hover stay); Remove runs dnf-door through pkexec.
  Testing: `scripts/test-packages-app/run.sh [OUT]` in the dev image (as for AI Tools):
  seven states with a stand-in `oni-packages`, German and Arabic too.

Tested 2026-12-09 in the VM: install (works at once, rpm-ostree kept it in about a
minute), remove, a restart before keeping (restored and kept), refusing `bash`,
`upgrade`, `history undo`.

Tested 2026-12-10 on the built image (45.20261210.dev0006): `sudo -S` with no terminal
in 0.08 s; a stand-in agent named `hermes` installing one package at a time (credited to
Hermes Agent, one notice that grows); Hermes's real `hermes computer-use screen install
-y` (30 packages in 19 s, then "Bot Desktop: ready", still installed after a restart);
Remove from a desktop session through DMS's password dialog; `dnf copr enable`; a
blocked update (notice and the window's banner); nothing shown at login. Hermes's Xfce
brings Thunar, which also offers `org.freedesktop.FileManager1`: dbus-broker keeps the
first service file by name and logs "Ignoring duplicate name" for Thunar's, so DMS's
file manager (`dev.duxlabs.files…`) still opens folders, after a restart too. In a VM
where `scripts/vm-push.sh` had run (it uses `rpm-ostree usroverlay`), the next deployment
failed to finalize at shutdown ("Remounting /boot read-write: Invalid argument") and the
restart came back on the old one; test anything that must survive a restart on a VM
with no push since it started.

### AI tools (owner, 2026-12-07)

The owner asked that every current AI coding tool installs with its own official command,
with nothing missing. DX ships what they need (`build_files/packages.txt`):
- **make, gcc, gcc-c++, cmake.** Hermes Agent's desktop app (`hermes desktop`) builds
  node-pty with node-gyp and stops without make and g++; its command-line install works
  without them. Python 3.15 is new, so many pip packages have no wheel for it yet and
  build from source: python3-devel has the headers.
- **Node.js 26** (`nodejs26`, `nodejs26-bin`, `nodejs26-npm-bin`): node, npm and npx in
  /usr/bin, on every PATH (Claude Desktop's MCP servers find them too). Fedora 45's plain
  `nodejs` is 22, and OpenClaw needs 24.16 or newer (the MCP filesystem server 24). Only
  one `-bin` package can own /usr/bin/node: when the next LTS comes, change all three
  names, and the docs package in `build-packages.sh`. The build checks for 24.16 or newer.
- **`/etc/npmrc`** sets `prefix=${HOME}/.local`. Fedora's npm puts `-g` installs in
  /usr/local, which only root can write here, so `npm install -g` failed for everyone. Now
  packages go to `~/.local/lib/node_modules` and commands to `~/.local/bin`. It's /etc,
  not `~/.npmrc`, because Qwen Code's old installer deletes `prefix` lines from `~/.npmrc`.
  A person's own `~/.npmrc` still wins.
- **uv and uvx** for Python tools and MCP servers. Fedora's `/etc/uv/uv.toml` says
  `python-downloads = "manual"`, so `uvx` stopped at any tool that doesn't run on Python
  3.15 yet. `build-packages.sh` sets `"automatic"`: uv fetches the older Python that tool
  asks for. The system Python stays the default (`python-preference = "system"`).
- **python3-pip:** `pip install NAME` installs for you (pip falls back to a user install).
- **What agents and dev tools commonly reach for** (owner, 2026-12-07: "prerequisites that
  are very common across other AI tools and other developer tools"), about 70 MiB: gh
  (pull requests, issues), tmux (Claude Code's agent teams), git-lfs (Hugging Face model
  repos), podman-compose (`podman compose`), sqlite3, patch and ninja (llama.cpp,
  whisper.cpp and pip source builds), libffi, OpenSSL and zlib headers (cffi,
  cryptography and Pillow from source), strace, tesseract (OCR), sox (`rec` and `play`)
  and vulkaninfo (does Ollama see the GPU).
- **A screen for agents** (owner, 2026-12-09: include what agents install, if it adds no
  RAM at startup), about 10 MiB, none of it starts by itself: Xvfb (a virtual screen, as in
  Anthropic's computer-use container), xdotool, wmctrl, xwininfo and xrandr (how agents
  drive X11), scrot (screenshots), python3-tkinter (pyautogui), xsel (Hermes's clipboard
  fallback) and clinfo. Hermes's Bot Desktop still adds its Xvnc and Xfce parts with
  `sudo dnf install` (dnf on ONI BLUE): they're bigger, and only Hermes uses them.
- **git, set up system-wide** in `build.sh`: `git lfs install --system`, so large files
  check out without a step per account, and `credential.helper libsecret`, so HTTPS
  tokens go into the keyring, as macOS and Windows keep them in theirs. Once someone runs
  `gh auth setup-git`, gh's helper wins for github.com (it writes a per-site helper to
  `~/.gitconfig`).
- Already in the image: git, curl, ripgrep, fd, jq, ffmpeg, bubblewrap and socat (the Claude
  Code and Codex sandboxes), podman, libatomic (the Node that Hermes
  and LM Studio bring), zstd, bzip2, xdg-utils and fuse-libs (AppImages).
- Size: about 480 MB installed, 147 MB to download. Node's HTML docs (76 MB) are removed.

Tested 2026-12-07 in containers from the dev image, as a normal user: Hermes's install with
and without the compiler; `hermes desktop --build-only` (node-pty fails without make and
g++, builds with them); a native npm module from source (better-sqlite3); a pip package
from source (markupsafe's C part); a cmake C++ build; `uv venv --python 3.12`; `uvx
mcp-server-fetch`; `npx -y @modelcontextprotocol/server-filesystem`; `npm install -g` as a
user; and the `engines.node` of every npm-packaged AI CLI against Node 26.

Ollama's own `install.sh` stops here: it makes a service account with its home in
/usr/share, which is read-only. Ollama comes from our updater instead (below). Claude
Code's and Crush's dnf repositories need root; their other official commands install into
your home folder.

#### The AI Tools app and `ujust ai`

`/usr/libexec/oni-blue/ai-tools` (Python) knows the tools and does every install, removal
and update. Two ways in:
- **The AI Tools window**, from the launcher entry (`com.onitsoga.OniBlue.AiTools.desktop`).
  Owner (2026-12-07): no numbers to pick from; type names to filter, and click. Below.
- **`ujust ai`**: the numbered list in the terminal you're in. `ujust ai install codex
  chatgpt`, `ujust ai remove codex` and `ujust ai list` skip the list. `ujust ai setup
  hermes` runs a tool's extra setup again (only Hermes has one: its voice). `ujust ai
  info NAME` prints what the window says about a tool (links, license, what you need, and
  how each form installs), in the window's words and translations. `ai-tools` with no
  arguments and no terminal opens the window.

Each row is one maker's tool, in up to three forms, the ones its maker makes for Linux:
a **command line**, a **desktop app** (its own window: Claude Desktop, ChatGPT, Grok Bot)
and a **code editor** (an editor with the AI built in: Antigravity IDE, Devin Desktop,
Kiro, Zed). The owner asked (2026-12-07) for the choice of command lines alone or with the
apps, and that a desktop app always comes with its command line; and (2026-12-09) that
bots like Hermes sit apart from the coding tools, that Antigravity offers its app and its
IDE, and that the tools be easy to find under their old names:
- Four groups, in this order: **Assistants** (agents that do everyday work and that you
  can message from chat apps: Hermes, OpenClaw, Grok Bot, ZeroClaw, nanobot, Moltis),
  **Coding agents**, **Agent managers** (2026-12-10, below) and **Run AI models on this
  PC** (Ollama, LM Studio). Password managers are rows too, but only the Security app
  shows them.
- In the window, each form has its own card with Install, Open, Update and Remove (once
  installed, Open, Update and Remove sit on their own line under the name), and a line
  saying what it is ("Works in a terminal.", "Works in its own window.", "A code editor
  with the AI built in."). The desktop app's card comes first (owner, 2026-12-10: "the
  desktop client should be the one on top"), then the command line's, then the editor's,
  and Install is the main button on the first that isn't installed, so on the desktop
  app when there's one for this PC. The app's card says it comes with its command line;
  the command line's says removing it removes the app. The list's small icons follow the
  same order.
- **What each page tells** (owner, 2026-12-10: "a lot more information... official
  links, GitHub links... how it installs... how it affects the system"). Under the name:
  one line on what it does, Website, Source code and Docs buttons (`xdg-open`), the
  license (open source with its name, source available, partly open, or closed), and
  "To use it:" what you need (an account, a plan, a key, or nothing). These come from
  `ai-tools-app/facts.json`, one entry per row id, from each maker's own pages (checked
  2026-12-10; every link answered 200 that day). Each form's card ends with "How it
  installs", one line (from whom, into your home folder, how it updates), and Details:
  Comes from (the address), Checked (signature, whose checksum, or not checked and why),
  Goes to (the folders), Updates (the command, or daily by Oni Blue, or itself), Good to
  know (the form's `note`) and Why this way. The facts come from `how()` in `ai-tools`
  (`method`, `src`, `check`, `by`, `where`, `updates`, `note`), worked out from each form's
  install and remove commands and its `updates`, `checks`, `origin` and `more` fields.
  Below the cards, "What installing does to your PC": no admin password, system updates
  stay the same, removing keeps settings and sign-ins, and each tool runs as you.
- An assistant's page says where it runs (`runs`): on this PC with the model you pick, or
  (Grok Bot) on a computer in the cloud that keeps going while the PC is off and gets
  what you give it. When it has a background service (`bg`), the page names the command
  that turns it on: nothing of theirs starts at login until you run it.
- In the terminal list, `3` installs row 3's command line, `3+` its desktop app (with its
  command line), `3e` its code editor. A row without that form takes its first one (Zed:
  `3` is its editor). `all` installs every command line not installed yet, `all+` the apps
  too; editors only by name. `r 3` removes the app, then the command line; `r 3+` only
  the app; `r 3e` only the editor.
- Installing an app installs its command line first; removing a command line removes its
  app first. A code editor stands on its own: it installs without the command line and
  stays when the command line goes. `ai-tools install` and `remove` take any form's id
  (`codex`, `chatgpt`, `antigravity-ide`).

The window (2026-12-07), our own Quickshell app like Security; it runs only while open:

| Piece | Where |
|---|---|
| The window | `system_files/usr/share/oni-blue/ai-tools-app/shell.qml` (`FloatingWindow`, title `AI Tools`, never translated, app id `com.onitsoga.OniBlue.AiTools`). The search and the list on the left, the picked tool on the right. Floats in the middle (`oni-ai-tools-app` in `hypr/rules.lua`), no title bar (`hypr/hyprbars-defaults.txt`), its own maximize and close (`OniWindowButtons.qml`). Colors and font from DMS's cache, icons from DMS's Material Symbols font, as in Security. Words in `translations/<lang>.json` through `OniI18n.qml`; tool names and makers stay as they are |
| Launcher | `/usr/libexec/oni-blue/ai-tools-app`: focuses the open window (`hyprctl clients -j`, title and class), else `exec qs -n -p …/shell.qml` |
| The list | `ai-tools list --json` (after `remove_old_entries`, like the terminal list): one object per row with `id` (its first form's: the command line's, else the app's or editor's), `name`, `by`, `group` (`assistants`, `coding`, `managers` or `local`), `site`, `code`, `docs`, `license`, `kind` (`open`, `source`, `mixed`, `closed`), `about` and `needs` (from `facts.json`, `ONI_AI_FACTS` for another copy; `about` and `needs` are translated, `scripts/check-translations.py` checks them), `runs` (`pc`, `cloud` or null), `bg` (the command that starts its background service, or null), `also` (old and other names for search), `logo` (its file in `ai-tools-app/logos`, or empty), `letters` and `color` (the tile for a tool with no logo, from `LOOKS`), `cli` {`id`, `name`, `cmd`, `ok` (made for this PC), `installed`, `open` (Open starts it in the terminal), `how`} or null, and `app` and `editor`, each {`id`, `name`, `ok`, `installed`, `own`, `open`, `how`} or null. A row with no form made for this PC is hidden |
| A tool's page | Its tile, name and "AI assistant / Coding agent / Agent manager / AI models on this PC, by" its maker; what it does, its links and license; "To use it"; for an assistant the `runs` and `bg` lines; then one card per form (app, command line, editor), each with How it installs; then "What installing does to your PC". In the list each row shows one small icon per form (window, terminal, code), filled and in the accent color once installed |
| Search | Every word typed must be in the name, maker, command, a form's name, the old names in `also` (Cursor, Windsurf, Gemini, Clawdbot, Cowork…), the group's name, or a kind word: "terminal", "cli", "app", "desktop", "editor", "ide", "bot", "assistant", "agent", in English and in the person's language (accents ignored), so "chatgpt" finds Codex and "ide" the editors. The pick follows the typing: a name or command that starts with the first word, else the first match. Arrows move through the list, Enter goes to the tool's first button, Escape clears the search, then closes. Typing anywhere goes to the search. All, or Installed only |
| Updates | Owner (2026-12-20): the window checks for updates and installs them. **Update** on an installed form, and **Update all** above the list under Installed (one job per tool, its installed forms together), run `ai-tools update ID...`: a downloaded app or editor goes through `update_app` (the daily timer's check: "is up to date", or the new version); anything else runs `update_script()`: its maker's update command from `updates`, Oni Blue's `ollama-update` for Ollama (`daily`), else (`self`, `web`, `reinstall`, none) its install command again, which fetches the newest version and keeps its settings, as at install. A desktop app and its command line that share one command (Hermes) run it once. `ai-tools update` with no names stays the daily timer's (downloaded apps only): command lines aren't updated unattended, since some makers' updaters restart services or ask questions. `scripts/test-ai-tools/run.py` checks the choice; the VM check `aitools` updates Claude Code and Claude Desktop for real |
| Changes | One at a time: `bash -c 'ai-tools install\|remove\|update ID 2>&1 \| stdbuf -oL tr "\r" "\n"'`, so a progress bar's redraws arrive as lines. A line that's only a bar and a percentage moves the bar (`line()`); the others show under the tool, the last 300, selectable, without color codes. More clicks wait in line (`queue`). The exit code says done or not, then the list is read again. Closing while one runs asks once more, Super+Q too: the window comes straight back with the warning (VM test: `scripts/vm-checks/run.sh closeback`) |
| Open | An agent's command line: `ai-tools run ID`, in the default terminal. A desktop app: `ai-tools open ID` starts its menu entry with `gio launch` (found in the app's `files` list), else our launcher script in `~/.local/bin`, else (Hermes Desktop) the program itself. Factory gets no Open button: its own installer writes its entry, which the launcher shows |
| Testing | `scripts/test-aitools-app/run.sh [OUT]`, in the dev image (it needs python3, and DMS's icon font for the real look): `podman run --rm -v "$PWD:/repo:z" -w /repo -e HOME=/tmp/h -e XDG_RUNTIME_DIR=/tmp/xdg localhost/oni-blue-dx:dev bash -c 'mkdir -p /tmp/h /tmp/xdg && chmod 700 /tmp/xdg && scripts/test-aitools-app/run.sh output/aitools-shots'`. Twenty-seven states with a stand-in `ai-tools` (`bin/`, with the repo's `facts.json`): start, a search, Installed only, installing with its bar, a failure, done, no match, models, German, Arabic, an assistant in the cloud (Grok Bot), three forms (Antigravity), a search for "ide", an old name ("windsurf"), an assistant on this PC (ZeroClaw), an editor only (Zed), the desktop app first (Hermes), Details open (Claude), a search for "herder", Emdash's Details, German Details (Ollama), updating (Claude Desktop), Update all in German, Nubo Bot, and a community tool (`community/demo-tool.json`) in English, German and Arabic. `ONI_AI_TOOLS_CMD`, `ONI_AI_SEARCH`, `ONI_AI_FILTER`, `ONI_AI_PICK`, `ONI_AI_DO`, `ONI_AI_HOW` (Details open), `ONI_AI_SHOT` |

The list (2026-12-07, groups and editors 2026-12-09): command line, then desktop app or code
editor (where from, how it's checked).

Assistants:

| Row | Maker | Command line | Desktop app or code editor |
|---|---|---|---|
| Hermes | Nous Research | `hermes` | Hermes Desktop: built on the PC by `hermes desktop --build-only`. Runs on this PC; `hermes gateway install` |
| OpenClaw | OpenClaw | `openclaw` | OpenClaw: GitHub release, SHA-256 (x86 only). Runs on this PC; `openclaw gateway install` |
| Grok Bot | SpaceXAI | none | Grok Bot: the feed xAI's deployment guide names for scripted installs, AppImage (HTTPS only). Runs in xAI's cloud |
| Nubo Bot | Siteglade | none | Nubo Bot: the feed its own updater reads (`siteglade.com/desktop/updates/linux/latest-linux.yml`, `-arm64` for ARM), AppImage, SHA-512. Closed source. Runs in Siteglade's cloud; work on this PC and starting at login stay off until the person sets that up in the app (read in 1.0.34, 2026-12-22) |
| ZeroClaw | ZeroClaw Labs | `zeroclaw` (and `zerocode`, `zerorelay`): the release's tarball, checked against its `SHA256SUMS` | ZeroClaw: GitHub release, SHA-256 (x86 only). Runs on this PC; `zeroclaw service install` |
| nanobot | HKU Data Intelligence Lab | `nanobot`: `uv tool install nanobot-ai` | none for Linux. Runs on this PC; `nanobot gateway install-service --manager systemd` |
| Moltis | Moltis | `moltis`: its installer with `--method=binary` (SHA-256) | none. Runs on this PC; `moltis service install` |

Coding agents, and models:

| Row | Maker | Command line | Desktop app or code editor |
|---|---|---|---|
| Claude | Anthropic | `claude` | Claude Desktop: Anthropic's apt repository (signed, below) |
| Codex | OpenAI | `codex` | ChatGPT: OpenAI's apt repository (signed) |
| Antigravity | Google | `agy` | Antigravity: newest link on its download page (HTTPS only), tar; its program is `antigravity-app` since 2.42.0 (`antigravity` before). Editor: Antigravity IDE, the feed its own updater reads, with the SHA-256, tar |
| Grok Build | SpaceXAI | `grok` | Editor: Grok Build (`cursor`), cursor.com's latest-download API (HTTPS only), AppImage |
| Copilot | GitHub | `copilot` | GitHub Copilot: `github/app` release, GitHub's SHA-256 for the file |
| Amp | Amp | `amp` | Amp Desktop: Amp's apt repository (signed) |
| OpenCode | Anomaly | `opencode` | OpenCode Desktop: its updater's `latest-linux.yml`, SHA-512 |
| Droid | Factory | `droid` | Factory: Factory's own installer, which updates itself |
| Goose | Agentic AI Foundation | `goose` | Goose: GitHub release .deb, SHA-256 |
| Qwen Code | Alibaba | `qwen` | Qwen Code Desktop: its updater's `latest-linux.yml`, SHA-512 (x86 only) |
| Kimi Code | Moonshot AI | `kimi` | none for Linux |
| T3 Code | Ping | `t3` | T3 Code: `pingdotgg/t3code` release, SHA-256 |
| Kilo | Kilo | `kilo` | none for Linux |
| Devin | Cognition | `devin` | Editor: Devin Desktop (Windsurf until June 2026), Cognition's apt repository, still named for Windsurf (signed, x86 only) |
| Kiro | Amazon | `kiro-cli`: its installer with `--no-modify-path` (SHA-256) | Editor: Kiro, the feed its updater reads (the release's `.tar.gz`; the certificate and signature beside it aren't checked), tar |
| Zed | Zed Industries | none | Editor: Zed, GitHub release, SHA-256, tar with its own menu entry. Started with `ZED_UPDATE_EXPLANATION`, so it leaves updates to `ai-tools` instead of rewriting its own folder |
| Muse Code | Meta | `muse` | none for Linux |
| Crush | Charm | `crush` | none |
| Aider | Aider | `aider` | none |
| Ollama | Ollama | `ollama` | none (its server runs as a user service, below) |
| LM Studio | Element Labs | `lms` | LM Studio: lmstudio.ai's latest link (HTTPS only), AppImage |

Agent managers (owner, 2026-12-10: "include other tools that people are using... like
Herder... to manage their AI"): run several coding agents side by side, each in its own
terminal or git worktree, and show which one is working, waiting or done. They work with
the agents you have.

| Row | Maker | Command line | Desktop app |
|---|---|---|---|
| Herdr | herdr.dev | `herdr`: `herdr.dev/install.sh` (SHA-256 from its manifest, only `~/.local/bin/herdr`); `herdr update` | none |
| Agent Deck | Ashesh Goplani | `agent-deck`: its install.sh with `--non-interactive --skip-tmux-config` (asks nothing, leaves `~/.tmux.conf` alone; SHA-256 from `checksums.txt`); updates itself | none |
| Claude Squad | smtg-ai | `cs`: its install.sh with `BIN_DIR` and `SHELL=/bin/bash` (no checksum; tmux and gh are in the image, so it installs nothing with sudo). It stops for a shell it doesn't know and adds a PATH line to `.bashrc` unless `~/.local/bin` is on PATH, which `run()` puts first: it writes no shell file (tested 2026-12-10). No updater: install again | none |
| CCManager | kbwo | `ccmanager`: npm (no tmux needed) | none |
| Emdash | General Action | none | Emdash: GitHub release `.deb`, SHA-256. Not its AppImage: that one's old launcher doesn't start with Fedora 45's glibc ("ELF file ABI version invalid", 1.2.19). Started with `TELEMETRY_ENABLED=false`: its usage reports are on by default otherwise (privacy is never on by default) |

Agent managers looked at on 2026-12-10 and left out: Paradev, formerly Superset (usage
reports on by default with no switch, and they include your user name), Sidecar (its
setup installs more tools and may write to /usr/local/bin), Vibe Kanban (being shut
down), Crystal (deprecated), Opcode, Container Use, Uzi and Toad (no recent work),
Conductor and cmux (Mac only), Omnara and Happy (through their own cloud or relay),
Sculptor (no Linux download confirmed), Orchestrator (its usage reports may carry your GitHub
name; not confirmed, so left out). Jean may come later (a tar.gz that needs WebKitGTK, which the image has).

Not in the list, and why (2026-12-07):
- **Gemini CLI.** Google retired it for personal accounts on 2026-06-18; Antigravity CLI
  (`agy`) replaced it.
- **Cursor CLI.** Cursor became Grok Build; its command line is now `grok` from x.ai.
  The desktop app is still Cursor's AppImage, so its launcher command stays `cursor` and
  its menu entry `cursor.desktop`.
- **Ollama's desktop app.** None for Linux.
- **Smaller agent tools** (Oh My Pi, Ori, Freebuff, DeepSeek Harness, MiniMax Code): left
  out until one has an official Linux install that works as a normal user. Herdr has one
  now and is in Agent managers (2026-12-10).
- **Assistants looked at on 2026-12-09:** IronClaw (no work on it since September),
  NanoClaw (its install needs sudo and Docker, and it sends usage data to PostHog),
  Agent Zero (runs only in Docker), QwenPaw (always edits `.bashrc`, and `init
  --defaults` accepts its telemetry for you), NemoClaw and PicoClaw (left out for now).
  Manus, Perplexity, Kimi and Microsoft Copilot have no assistant app for Linux.
- **Editors looked at on 2026-12-09:** Trae (no checksum for its downloads), Qoder
  (.deb and .rpm only, at fixed addresses with no version feed), Kilo Desktop (new,
  1.0.1, .deb and .rpm only). VS Code isn't an AI tool of its own: `ujust install-vscode`
  layers Microsoft's signed package.

Command lines:
- Each installs with its maker's documented Linux command, as you, into your home folder:
  no sudo, nothing layered. Each keeps its own way of updating. `run()` starts every
  installer in a new empty folder (Goose's writes into the folder it starts in) with
  `~/.local/bin` first on PATH.
- Remove deletes only what the installer wrote (read from each script on 2026-12-07).
  Settings, sign-ins and chats stay (`~/.claude`, `~/.codex`, `~/.hermes` and so on), so
  a reinstall picks up where it was. Hermes and OpenClaw get `gateway uninstall` first,
  ZeroClaw and Moltis `service uninstall`, in case their background service was set up.
- ZeroClaw's own installer isn't used: when any download fails it builds ZeroClaw from
  source instead, installing Rust first. `ai-tools` takes the release's tarball, checks it
  against `SHA256SUMS`, and puts the programs in `~/.local/bin` and the web dashboard
  where ZeroClaw looks (`~/.local/share/zeroclaw/web/dist`). `zeroclaw update` updates it
  in place. nanobot comes from PyPI through uv, as its own installer does when uv is
  there; Moltis's installer gets `--method=binary`, else it uses `sudo dnf`.
- Shell files stay as they were. OpenCode, Qwen Code, Kimi Code, Kilo, Muse and LM
  Studio's `lms` get their no-modify-path option and a link in `~/.local/bin`, which bash
  and fish both have on PATH. Antigravity's `agy install` has no such option and always
  edits `.bashrc` and `.bash_profile`, so its bootstrap runs with `HOME` set to the
  throwaway folder and `--dir` pointing at the real `~/.local/bin`. The one exception is
  Hermes: its installer always adds a guarded line ("# Hermes Agent command", which adds
  `~/.local/bin` only when it's missing) to `.profile` and `.bash_profile`, skipping a file
  that already puts `~/.local/bin` on PATH. On Oni Blue the line changes nothing, and it
  has no option to skip it.
- Hermes installs with `--no-gateway-service`, so its messaging gateway doesn't start at
  login until you run `hermes gateway install`. Hermes 0.23.6 prints "unrecognized
  arguments: --decline" there and still installs (2026-12-07). Its installer then runs
  `hermes setup` on `/dev/tty` when there is one: from `ujust ai` the wizard asks its
  questions (with `~/.claude` present, first "Import your setup from Claude Code?"); from
  the window there's no terminal, so it skips that and says to run `hermes setup` later.
- **Hermes's voice.** Without a speech engine Hermes says "no STT provider available" for
  dictation and voice chat (owner, 2026-12-07). After the install, `HERMES_VOICE` in
  `ai-tools` runs `hermes pm install --extra voice --extra piper` (faster-whisper and
  Piper, in Hermes's own Python, so `hermes update` keeps them) and fills in only the
  settings that aren't in `~/.hermes/config.yaml` yet: `stt.provider local`,
  `stt.local.language` (DMS's language, then `LANG`), `tts.provider piper` and a
  public-domain voice (LJSpeech; Thorsten for German). Hermes's default voice, Edge,
  sends the text to Microsoft, so it stays only where the person picked it. It reads the
  file because `hermes config get` prints built-in defaults. Size: about 640 MB, then
  Whisper's base model (142 MB) and the voice (61 MB) on first use, from Hugging Face.
  A failure doesn't fail the install, and `ujust ai setup hermes` (`ai-tools setup
  hermes`) runs it again, also for a Hermes installed before this. Its output (with `bash
  -x`) goes to `~/.local/state/oni-blue/ai-tools/hermes-setup.log`.
  **A Hermes that came without it** (installed with its own command in a terminal, or
  before AI Tools had this; the owner still saw "no STT provider" on 2026-12-09): the
  daily `oni-ai-apps-update` timer runs `finish_setups()`. `HERMES_VOICE_MISSING` says
  whether it's needed: `hermes pm status` lists no `voice` feature, and `stt.provider`
  is unset or `local` (someone who picked a cloud service doesn't get the download). Not
  on a metered connection (NetworkManager's `Metered`), and once a week at most (the
  log's age). Hermes's own fallback doesn't cover this: its lazy install is off unless
  `security.allow_lazy_installs` is on, and a new dependency set only counts after
  Hermes restarts. Tested with Hermes
  0.23.6 in the dev image: a new account, a second run (nothing changes), a person's
  `tts.provider: edge` kept, `hermes update`, and an offline round trip (Piper speaking,
  Whisper hearing it back). Better recognition: `hermes config set stt.local.model small`
  (484 MB).
- Devin's installer ends with `devin setup`, a sign-in wizard that would stop `all`
  halfway. It runs under `setsid`, with no terminal, so that step ends at once ("Login
  canceled", filtered out) and the install stands. `devin setup` signs in later.
- If an installer moves its files, `ai-tools remove` says it couldn't remove the tool.
  Read that installer again and fix the line. A tool installed some other way (Homebrew,
  a package) shows as installed too; remove then names where it is and leaves it alone.

Desktop apps (`update_app` and friends in `ai-tools`):
- Each goes into `~/.local/share/oni-blue/apps/<id>/<version>`, with `current` pointing at
  the one in use; Claude Desktop keeps its older place, `~/.local/share/claude-desktop`.
  The previous version stays until the next update, so an update never pulls files from
  under a running app.
- From the package: a .deb's files are unpacked (no maintainer scripts run). An AppImage
  stays one file, and only its .desktop file and icons are pulled out
  (`--appimage-extract`, including what top-level links point at). A tar is unpacked; its
  own menu entry and icons under `share/` are used (Zed's `dev.zed.Zed.desktop`, so the
  dock matches its window), else `ai-tools` writes one. Antigravity's icon comes out of
  its `app.asar`; Antigravity IDE's and Kiro's are `resources/app/resources/linux/code.png`.
  An app's `env` (Zed's `ZED_UPDATE_EXPLANATION`) goes in front of its `Exec=` and its
  launcher script as `env NAME=value`.
- The menu entry goes to `~/.local/share/applications` with `Exec=` pointing at
  `current/...`, icons to `~/.local/share/icons` (an `Icon=` with a path into the package
  is copied there too), and a launcher script to `~/.local/bin/<command>` unless that name
  is taken by something that isn't ours. Every file written outside the app's folder is
  listed in its `files`; remove deletes exactly those. Menu entries are written before
  `current` switches, and a first install that fails deletes the folder.
- **Sign-ins in the keyring.** An Electron or Chromium app picks where to keep its
  sign-ins by the desktop's name, and Hyprland isn't one it knows, so it fell back to
  "basic text": saved on disk under a fixed key, not in the keyring. `ai-tools` adds
  `--password-store=gnome-libsecret` to the menu entry's `Exec=`, the launcher script and
  `ai-tools open` for an app whose files include `chrome-sandbox`,
  `v8_context_snapshot.bin` or `chrome_crashpad_handler` (`chromium()`). The flag changes
  only the store; `GNOME_DESKTOP_SESSION_ID` works too but makes Chromium take the desktop
  for GNOME everywhere. Tested 2026-12-07 with Claude Desktop 18.35363 and
  `--enable-logging=stderr --v=1`: "BASIC_TEXT" without the flag, "GNOME_LIBSECRET" with
  it. Flathub's Signal and Slack, and VS Code: Saved passwords → Browsers and Electron apps.
- Apt repositories are read the way apt does: the key is imported into a throwaway GnuPG
  home and its fingerprint pinned, `InRelease` is used if it checks out, else `Release`
  with `Release.gpg` (each against the pinned key; neither good: nothing installs), and
  the package's SHA-256 comes from the signed `Packages` list. On 2026-12-07 Anthropic's
  repository had only `Release` and `Release.gpg`; from 2026-12-18 its `InRelease` had a
  bad signature while `Release.gpg` was good, which stopped Claude Desktop's updates until
  the fallback (2026-12-20).
- GitHub releases use the checksum GitHub keeps for each file (`digest`). The `yml` feeds
  are the ones each app's own updater reads, with a SHA-512 per file. A `json` feed names
  its fields, or finds them with a function (Kiro's lists three files per release), and
  may name a SHA-256 (Antigravity IDE's `sha256hash`); its version may come from the
  download's path (`path_version`). Antigravity, Grok Build, Grok Bot, Kiro and LM Studio
  publish no checksum: their download is checked only by HTTPS from the maker's own
  site, the same trust as the makers' own install scripts.
- Factory and Hermes Desktop have their own installers (`own_app`), which `ai-tools` runs
  and checks by the file they leave. Factory's updates itself; Hermes Desktop is rebuilt
  by `hermes update`.
- `oni-ai-apps-update.timer` (every account, at midnight, or within 10 minutes of signing
  in or waking the PC when that run was missed) runs `ai-tools update`, which updates the
  apps installed in that account and skips the ones with their own installer. It does
  nothing for an account with no apps, and skips the run with no network (`nm-online` in
  `ExecCondition`). An app that's running keeps the old version until it's restarted, and
  the timer sends a notification saying so. One app's failure is one line in the journal
  (`<app>: <why>`) and never stops the others.
- Downloads give up when they stay under 1 KB/s for a minute, so a stalled server never
  holds an app's lock. GitHub's API answers 60 requests an hour per internet address
  without a sign-in; past that, `ai-tools` says to try again in an hour.
- Offline test: `python3 scripts/test-ai-tools/run.py` (a fake `curl` serves the feeds
  from a folder; CI runs it) must end with `failed 0`.
- To add an app: an `app(...)` in its row with where it comes from (`apt`, `github`,
  `yml`, `json`, `page` or `redirect`) and its format, and test install, update and remove
  in a container (below). To add a row: `row(...)` with a `cli(...)` that has the install
  command, the command it adds and what to delete. Read the installer to see where it
  writes. Words `ai-tools` prints go through `tr()`: add them to
  `/usr/share/oni-blue/i18n/translations` in every language. The window's own words are
  in `ai-tools-app/translations`. A new row needs nothing in the window; give an agent a
  logo with `scripts/update-ai-logos.py` (below), or letters in `LOOKS`.

Command lines start from a terminal, by name (owner, 2026-12-07: "don't have it so
terminal versions are added to the app launcher. They can summon terminal versions from
the terminal"):
- No launcher entry and no icon for a command line. On the images of 2026-12-07 and
  2026-12-08 each agent got one (`com.onitsoga.OniBlue.AiTools.<id>.desktop` with a letter icon);
  `remove_old_entries()` deletes those when the list opens and at the daily update (a
  `shortcut:`, only entries with our `X-Oni-AI-Tools=` line).
- The window's **Open** for an agent runs `ai-tools run <id>`: the program found at that
  moment, in `xdg-terminal-exec` (the default terminal, DMS Settings → Default apps →
  Terminal) in the home folder. When the agent ends, the person's shell stays open there.
- Desktop apps keep their maker's own menu entry and icon, from the download (a tar with
  none, Antigravity, gets an entry with the icon from its own `app.asar`). An update writes
  the menu entries again before `current` switches, so `Exec=` stays the same and the
  reread (Dock pins after app updates) picks it up. An entry the new version no longer has
  (renamed) is deleted, and `dock-pins` moves a pin that used it.

Logos (owner, 2026-12-07: "the actual icons and logos so they're friendly to the eye and
immediately understandable"): the window shows each tool's own mark, as its maker drew it,
on a light tile (dark marks need the light ground; OpenAI and LM Studio ask that theirs
not be recolored). Only in the window: launcher icons are the makers' own (above).
- `system_files/usr/share/oni-blue/ai-tools-app/logos/<command line id>.svg`, with a
  `README.md` naming each file's source and license. The marks stay their makers'
  trademarks, used only to say which tool is which, as icon themes such as Papirus do.
- `scripts/update-ai-logos.py` fetches them again and cleans them for Qt's SVG renderer
  (SVG Tiny 1.2): it skips a nested `<svg>` (the opencode and Factory files wrap theirs in
  one), styles and filters. Look at every logo on its tile afterwards (the window's
  offscreen test, `1-start.png`).
- A tool with no file there shows its letters on its color (`LOOKS` in `ai-tools`): Aider,
  whose logo is a word in a font embedded in the SVG, which Qt can't draw.

Tested 2026-12-07 in the VM, while command lines still had launcher entries (the
`aitools` check then had `PHASE=2` and `PHASE=3` for dock clicks; Hyprland 0.57.2, DMS
2.1.2, 18 checks):
Claude Code installed through AI Tools got its entry and icon, and the entry passed
`desktop-file-validate`. Its name typed in the launcher and Enter opened it in Ghostty, in
the home folder, under its own window id. Pinned, the dock showed its icon, and a click
opened it with the window grouped under the pin. With the program copied to a new version
folder and the link moved, as its updater does, the same pin started the moved copy.
Claude Desktop, pinned, set back to a fake older version and updated with `ai-tools
update`, kept the same entry file and the same pin, with no second entry, and the pin then
opened the new version. `ai-tools remove claude-code` took both entries, the icon and
Claude Desktop away. Claude Desktop asked to unlock the "Login" keyring: the test disk logs
in with no password, so nothing unlocks it; a password or PIN login does (`oni-greetd`).
The daily update, run once by `oni-ai-apps-update.service` with Claude Desktop set back to a
fake older version, brought it back in 9 seconds with the same single entry.

Tested 2026-12-07 in containers from the dev image with the DX packages, as a normal user,
through `ai-tools` (scratch test `apps.sh`): every command line and every desktop app in
the list installed and was found again. Each app's menu entry pointed at a program that
exists, its icon was found, `ai-tools update` said it was up to date, and remove left
only `mimeinfo.cache` behind. Removing a command line left only its settings. `.bashrc`
and `.bash_profile` stayed as they were, apart from Hermes's line (above). Downloads took
4 to 90 seconds each. Unpacked sizes run from 145 MB (Qwen Code Desktop) to 1.5 GB
(ChatGPT). Hermes Desktop built in about two minutes. Not yet tested: starting each app
other than Claude Desktop on a desktop.

#### Ollama

Ollama's Linux build is a tarball with no updater, so `/usr/libexec/oni-blue/ollama-update`
does for it what `ai-tools update` does for the desktop apps:
- It takes the newest GitHub release (the `releases/latest` redirect, so no API limit),
  checks it against the release's `sha256sum.txt` (Ollama doesn't sign its builds) and
  unpacks it into `~/.local/share/ollama/<version>`. `current` points there and
  `~/.local/bin/ollama` links to it. Ollama finds its libraries next to the real file, so
  the link works.
- CUDA (`lib/ollama/cuda_v12` and `cuda_v13`, 2.6 GB) is unpacked only when NVIDIA's driver
  is loaded (`/proc/driver/nvidia/version`); that copy is named `<version>-cuda`, and
  switching to an NVIDIA image fetches it on the next run. Without CUDA a copy is about
  100 MB. AMD and Intel cards use Vulkan, which every copy has. ROCm (a separate 1 GB
  download) isn't fetched. Built-in graphics stay off, as Ollama ships it.
- `oni-ollama.service` (a user unit) runs `ollama serve` on 127.0.0.1:11434. `--install`
  enables it for that account only. `oni-ollama-update.timer` is on for every account and
  does nothing without `~/.local/share/ollama/current`. It runs at midnight like the AI
  apps' timer and skips the run with no network.
- Cloud models and web search send prompts to ollama.com, and the server asks ollama.com
  for model suggestions every 4 hours. `--install` writes `~/.ollama/server.json` with
  `"disable_ollama_cloud": true` if the file doesn't exist, which stops all three (privacy
  rule). The person can set it to `false`.
- An update waits while a model is loaded (`ollama ps`) and switches on a later run, so it
  never cuts someone off. Only the copy in use is kept.
- `--remove` stops the service and deletes the program. Models stay in `~/.ollama`, and the
  message gives their size and how to delete them.
- Why this way: Fedora's ollama package is older (0.24) and would be layered. Homebrew's
  `ollama` formula is CPU-only, and its `ollama-binary` cask is this same tarball without a
  service, in one account's Homebrew. Ollama's container image is 3.5 GB. Bluefin removed
  `ujust ollama` in 2024 ("Too many support footguns") and points to Alpaca. The tarball is Ollama's own build, with every GPU backend.

Tested 2026-12-07 in containers from the dev image, as a normal user, through `ai-tools`:
Ollama 0.40.21 installed (the 1.7 GB download took 50 s; 120 MB unpacked without CUDA),
`gemma3:270m` answered on the CPU, the server log said "Ollama cloud disabled: true", an
update waited while a model was loaded and switched once it was idle, and remove kept the
models. Claude Desktop installed, found itself up to date and was removed with nothing
left behind. Messages showed in German. Not yet tested: the user service and timer in a
VM (a container has no user systemd), and a GPU.

How others do it (2026-12-07): Bluefin ships gcc, gcc-c++, make and pip, and lists AI tools in a
Homebrew Brewfile (`ujust bbrew`).

### Community tools (owner, 2026-12-22)

People submit AI tools on GitHub, one JSON file each in `community/tools/`, and the owner
approves each one, and each new version, by merging it. The guide for them is
`community/README.md`. Parts:

| Part | Where |
|---|---|
| The rules for a file, and installing one | `ai-tools` → "Community tools": `FIELDS`, `community_bad()`, `community_rows()`. A file is data, never commands. The address is built from `repo`, `tag` and `file`, always a GitHub release; it installs only with the approved SHA-256 |
| In the image | The Containerfile copies `community/tools/` to `/usr/share/oni-blue/ai-tools-app/community/`. A file that breaks a rule, uses a command the system or another tool has, or lacks a language isn't listed; the rest still are |
| The checker | `scripts/community.py` (`check`, `report`, `try`, `start`, `updates`). It loads `ai-tools` itself, so both use the same rules |
| `community.yml` | On each pull request in `community/`: a report as a comment. `pull_request_target`, so a submission can't change its own check. **Never check out or run anything from the pull request there** |
| `community-try.yml` | Installs it in a container and lists the files; starts a command with no network. It runs the submitted program, so it has no secrets and a read-only token |
| `community-updates.yml` | Daily: a pull request per tool with a newer release (branch `community/<id>`). Its first job only reads; the second writes and takes only finished files. The Actions setting "Allow GitHub Actions to create and approve pull requests" must stay on |

To review one:
1. Read the comment. "Must be fixed" is red until it's done; "Look at this" is your call.
2. Open the `community-try` check: which files did it make? A menu entry with another app's
   name is a no. For a first-time submitter GitHub waits for **Approve and run**; look at the
   changed files first, and approve only when it's one file in `community/tools`.
3. Translate `about` and `needs`: add `"translations": {"de": {"about": "…", "needs": "…"}, …}`
   with all 23 languages. `scripts/community.py check community/tools/<id>.json` says what's missing.
4. Squash and merge to approve, or close it. It ships with the next nightly.

To take one off the list, set `"withdrawn": true`; don't delete the file, or PCs that have
the tool can't remove it from the app. It reaches PCs with their next update, and doesn't
uninstall anything by itself.

Limits: a virus scan finds known malware only, and `--version` isn't real use. A desktop app
is installed but not started. Checked offline: `scripts/test-ai-tools/run.py`, with 29 bad
submissions, and `scripts/test-community.py` (the report and new versions, on an invented project).

### Dictation (owner, 2026-12-07)

The owner asked for it only after a full test on our Hyprland and DMS ("these things can
have trouble with hyperland"). Press `Alt+Space`, talk, press `Alt+Space` again, and the
words are typed where the cursor is. Speech becomes text on the PC (whisper.cpp); nothing
is sent.
- Voxtype (MIT, peteonrails/voxtype), from its author's own Fedora RPM, pinned by version
  and SHA-256 in `build_files/build-packages.sh` (the RPM has no signature). The RPM holds
  every build (1 GB); the build keeps the CPU (AVX2) one and leaves out CUDA, ROCm, ONNX,
  AVX-512, Vulkan, the pre-2013 build and a plugin for another desktop with `--excludepath` (about
  62 MB left). `/usr/bin/voxtype` runs the AVX-512 build only if it's there, so those PCs
  run AVX2. x86 only: there is no ARM package yet.
- `/usr/libexec/oni-blue/dictation` (and `ujust dictation on|off|status|settings`): off
  until the person turns it on. The first `Alt+Space` asks; yes downloads the model and
  enables `voxtype.service` for that account. English gets `/etc`'s `tiny.en` (75 MB);
  other languages get the multilingual `base` (142 MB) set to the account's language,
  written to the account's own `~/.config/voxtype/config.toml` (tiny's multilingual model
  gets other languages wrong too often).
  **Dictation** in the launcher (`com.onitsoga.OniBlue.Dictation.desktop`, `dictation
  open`) asks the same, or says how it works once it's on; ARM images hide it.
- Older accounts: their `dms/binds.lua` came from `/etc/skel` before dictation existed,
  so `Alt+Space` did nothing (owner, 2026-12-07). `general.lua` binds it while none of
  `binds.lua`, `binds-user.lua` and the person's own `hyprland.lua` has an
  `"ALT + SPACE"` bind (binds on one key add up: a launcher of theirs on Alt+Space would
  also start dictation). Turning dictation on adds the line to `binds.lua` after the same
  check (`add_key`), and from then on the account's own line is the only one. A
  person who moves the key in DMS Settings → Keybinds gets an unbind line there, so ours
  steps aside too. Lua binds show in `hyprctl binds -j` as a function: check the
  description (`Dictation (talk to type)`).
- Voxtype's own launcher entries are hidden (`build-packages.sh`): its settings app
  ("Voxtype Configuration") saves through `pkexec` to swap its program files, which
  fails on the read-only `/usr` ("pkexec exited with exit status 1"), and Meetings needs
  Voxtype running.
- Voxtype's own hotkey stays off: it reads `/dev/input`, which needs the `input` group.
  Hyprland's bind runs `voxtype record toggle` instead. Its DMS widget isn't used (it asks
  for the state twice a second); its tray icon and its Quickshell waveform are.
- The Hyprland trap: Voxtype types with wtype, a virtual keyboard that gives each new
  letter in the text a low key number. Hyprland reads shortcuts with the real keyboard's
  layout, so with Alt still held from `Alt+Space`, the 15th new letter (key 15, Tab)
  became Alt+Tab and the rest of the text went to another window. Alt+F4 was a few
  letters away. Voxtype's fix, its `pre_output_command`/`post_output_command` hooks, runs
  `dictation typing` and `dictation typed`: Hyprland goes into the `oni-dictation` submap
  (`/usr/share/oni-blue/hypr/general.lua`) while it types, where no other shortcut runs,
  and back after, or after 60 seconds if Voxtype never says it's done (a
  `systemd-run --user` timer: anything the hook starts itself sits in Voxtype's cgroup and
  would go down with it). A submap needs one bind to exist: Super+Alt+F12 leaves it by
  hand. The build sets the hooks in
  `/etc/voxtype/config.toml` (Voxtype's examples use Hyprland's old `dispatch` syntax).
- No notification after each dictation (owner, 2026-12-08: "every time I complete a
  dictation, it gives me a notification, and that is not necessary"): the build sets
  `[output.notification] on_transcription = false` in `/etc/voxtype/config.toml`. "No
  speech heard" (`on_no_speech`) still shows: without it a silent recording just ends.
  Accounts that got their own copy of the file (any language but English, before that
  day) still have it on, so `voxtype.service.d/oni-blue.conf` runs `dictation prepare`
  before Voxtype starts: it turns the key off in that copy once
  (`~/.local/state/oni-blue/dictation-quiet`), so turning it back on sticks.
- The lighter English model (owner, 2026-12-08: "it would be great if I could see the
  typing happen as I talked... A lighter mode or a faster mode would be better too for
  default, as long as it's easy for the user to change the settings or download whatever
  models"). The build sets `model = "tiny.en"` in `/etc/voxtype/config.toml`. On
  whisper.cpp's 11 s sample it typed every word in 4 of 4 runs, done 0.5 s after the stop
  press against `base.en`'s 0.95-1.0 s on the build PC (`base.en` once wrote "asked"). It
  leaves out more commas.
- Live typing (`[whisper] streaming = true`) stays off. Voxtype 1.3.2 types the words
  it has settled while you talk, then drops the ones it hasn't when you press stop: in the
  VM, typing into a window, the sentence's last one to three words were missing in every
  run that stopped right after the speech (6 of 6, at intervals of 0.8 and 1.5 s). With
  3 s of silence before the stop press nothing was lost, and a file as the output kept
  them too, so it's the typing step. Upstream: issues #1202 and #933, PR #1195
  (`streaming_final_pass`). Live, `tiny.en` also dropped or changed a word ("so my"
  became "so am I") in about half its runs at every interval from 0.8 to 2 s; `base.en`
  at 1.5 s was right in 3 of 3. So someone who wants it turns it on in Dictation
  settings, best with `base.en`. Check again when Voxtype updates.
- Changing it: **Dictation** in the launcher has a **Dictation settings** action (also in
  the "Dictation is on" notification, and `ujust dictation settings`). It opens Voxtype's
  own settings screen, `voxtype configure`, in a terminal: the model (it downloads it),
  live typing, language and sounds. The account gets its own copy of the settings first,
  since `voxtype config set` writes to the file in use and `/etc` is root's; Voxtype
  restarts after. Voxtype's graphical settings app stays hidden (above).
- Live typing and the submap, once someone turns it on: words typed mid-speech go
  through the same hooks, but `dictation typing` skips the `oni-dictation` submap while
  Voxtype's state file (`$XDG_RUNTIME_DIR/voxtype/state`) says `streaming` (live typing's
  word for recording). Alt isn't held then, and the submap would swallow the `Alt+Space`
  that stops it. The rest, typed after the stop press with Alt maybe still down, still
  goes through the submap.
- Voxtype stops a capture that gives nothing but exact digital silence for 5 seconds
  (`audio.dead_input`): a muted microphone. A real microphone always hears some noise.
  The VM check's virtual microphone is silent until the speech plays, so it plays at once.
- Older accounts: `tiny.en` became the English model on 2026-12-08, and Voxtype can't
  type without the model it's set to ("whisper model 'tiny.en' is not downloaded"). So
  `dictation prepare`, run before Voxtype starts, downloads it once when only another
  model is on disk (`nm-online -t 30`, then up to 60 s; `TimeoutStartSec=120` in the
  drop-in). Offline, it writes the account's own settings with the model it has, so
  dictation keeps working; **Dictation settings** changes it later.
- To update: version and checksum together, the exclude list against `rpm -qpl`, then
  `scripts/vm-checks/run.sh dictation`.

Tested 2026-12-07 in the VM on a built image (`check-dictation.sh`, 31 checks, Hyprland 0.57.2,
DMS 2.1.2):
a recording of a known sentence played into a virtual microphone while `Alt+Space` went in
through a real (uinput) keyboard, and the sentence came out word for word, with capitals
and commas, in Ghostty, a GTK 4 text box and a GNOME Web page, about 3 seconds after the
second press. With Alt held 6 seconds, so the whole text typed under it, it still all went
to the right window and shortcuts came back after. The keyboard layout and the clipboard
were untouched, the microphone was closed while idle, idle CPU stayed under 1% of a core
(Voxtype about 175 MB, its waveform about 130 MB), the tray icon came back after DMS
restarted, and `off` stopped it and kept it from starting at login. With the typing hook
left on and Voxtype restarted under it, as after a crash, shortcuts came back after 60 seconds.
Again 2026-12-08 on 45.20261208.dev1750 (44 checks): `tiny.en` typed the whole sentence,
last words included, in every run, about 2.4 s from the stop press to idle in the VM. An
account with only `base.en` on disk got `tiny.en` before Voxtype started, and offline it
kept typing with `base.en`.

### 3D printing and maker boards (owner, 2026-12-08)

"Can this system handle 3D printing software without a problem? Like slicers and 3D
rendering things." What each kind needs, and where it comes from:
- **Slicers** (PrusaSlicer, OrcaSlicer, Bambu Studio, Cura, SuperSlicer) and **3D apps**
  (Blender, FreeCAD, OpenSCAD) are on Flathub, so Bazaar: each brings its own libraries,
  OpenGL comes from the Mesa GL extension Flatpak installs, and they update daily.
  Several makers also ship AppImages (Gear Lever): those need FUSE 2's `fusermount`
  and `libfuse.so.2` (`fuse` and `fuse-libs`, packages.txt).
- **Opening a downloaded AppImage from a browser** (owner, 2026-12-14). Helium, like most
  apps, hands the file to `xdg-open`. On Hyprland, xdg-utils has no desktop of its own, so
  `xdg-mime` reads the type with `file`, which says `application/x-pie-executable`. Nothing
  opens that, so `xdg-open` fell through to its browser list and opened GNOME Web. The file
  manager was fine: GIO goes by the name, `application/vnd.appimage`, which Gear Lever
  opens. `xdg-mime` uses `mimetype` first when it's installed, and that goes by the name
  too (`perl-File-MimeInfo`, packages.txt; the build checks it). Check after an xdg-utils
  update: `xdg-mime query filetype` on any `.AppImage` says `application/vnd.appimage`.
- **Printers over the network** (Bambu, Prusa Connect and PrusaLink, OctoPrint, Klipper
  with Mainsail or Fluidd): the slicer talks to the printer on the local network. The
  firewall only filters what comes in, and replies to the slicer's own connections pass.
  Bambu Studio finds printers with SSDP (UDP 2021 in, from the printer): that's in the
  open 1025-65535 range (Firewall: Fedora's default). LAN-only mode works the same.
- **Printers over USB** (Marlin and Prusa boards, most older printers, and Klipper's own
  board flashing): a USB serial port, `/dev/ttyACM*` or `/dev/ttyUSB*`, which the kernel
  makes group `dialout`. Fedora's usual answer is `usermod -aG dialout`, which fails on an
  image like this one (`dialout` lives in `/usr/lib/group`, which usermod doesn't read),
  and systemd's own list (`70-maker-tools.hwdb`) names only a few boards.
  `/usr/lib/udev/rules.d/70-oni-blue-serial.rules` tags every USB serial port `uaccess`, so
  the person at the computer gets it (systemd adds an ACL for the active local session;
  someone logged in over SSH doesn't). It must sort before `73-seat-late.rules`, which
  turns the tag into the ACL; the build checks both. Built-in serial ports (`ttyS*`)
  stay `dialout`. The same covers Arduino, ESP32, Raspberry Pi Pico, CNC and laser
  controllers. A Flatpak slicer reaches the port when it has `--device=all`, as
  PrusaSlicer's, Bambu Studio's and Cura's do (their Flathub manifests, 2026-12-08).
- **ModemManager** probes new serial ports for modems and can send a printer stray
  `AT` commands. Fedora runs it with its default strict filter, which leaves ports that
  don't say they're modems alone.
- **Blender rendering with an AMD or Intel card:** `ujust blender-gpu` (3D modeling, below).
- Bazaar's **Curated** tab lists the slicers and 3D apps (Work apps, below).
- **AI agents, MCP servers and scripts** (owner, 2026-12-08: "the ai agents installed the
  way they are … cli or mcp no matter the situation?"). Fedora's Flatpak puts no app on
  PATH, so an agent that types `prusa-slicer` found nothing. `/usr/libexec/oni-blue/bin`
  (last on PATH, for shells and for desktop apps, see Saved passwords) has `prusa-slicer`,
  `orca-slicer`, `bambu-studio`, `CuraEngine` and `openscad`. Each links to
  `/usr/libexec/oni-blue/flatpak-cli`, which runs the app's Flatpak, or says how to get the
  app and exits 127 when it isn't installed. What it handles:
  - **Folders.** The slicers' Flatpaks see the home folder, `/media` and `/run/media`
    (Flathub manifests), never `/tmp`, where agents like to work. The wrapper also shares,
    for that run only, the folder it starts in and the nearest existing folder of every
    path in its arguments (`-o /tmp/x.gcode`, `-o/tmp/x.gcode`, `--outputdir=/tmp/o`, Orca's
    `"a.json;b.json"`), skipping the home folder and Flatpak's reserved ones (`/usr`,
    `/etc`, `/app` and so on). It shares each folder as the arguments name it (`/mnt/data`,
    not `/var/mnt/data`): `/mnt`, `/opt` and `/srv` are links into `/var`, and the app only
    finds `/mnt/data` when that's the path shared.
  - **Stopping.** `flatpak run --die-with-parent`: Flatpak hands over to bwrap, so an
    agent's timeout kills only bwrap's first process; this flag ends the app with it.
  - **PrusaSlicer** runs `--command=prusa-slicer`. The Flatpak's default command starts the
    slicer in the background, so it would return before the G-code exists.
  - **CuraEngine** sits inside Cura's AppImage bundle (`/app/cura`). Its loader is a path
    relative to the current folder, and the bundle's glibc is older than the engine needs
    (`GLIBC_2.38 not found`). The wrapper runs it with the runtime's
    `/lib64/ld-linux-x86-64.so.2 --library-path /app/cura` and sets
    `CURA_ENGINE_SEARCH_PATH` to Cura's printer and extruder definitions. If a Cura update
    moves the engine, this is the part to check.
  - **In a toolbox** the commands aren't on PATH: the container has its own `/usr`. An
    agent working there runs `flatpak-spawn --host prusa-slicer …`. That uses the host's
    PATH, which has them, and a toolbox's `/tmp` is the host's. The wrapper also works
    from `/run/host/usr/libexec/oni-blue/bin` (with no `flatpak` it goes through
    `flatpak-spawn --host`). Both tested 2026-12-08 in a `fedora-toolbox:45` container.
  - **MCP servers** run as the agent's child, so they find the same commands. Node (`npx`)
    and `uv` (`uvx`) are in the image. mcp-3d-printer-server wants `SLICER_PATH=prusa-slicer`
    (or `orca-slicer`, `CuraEngine`); bambu-printer-mcp `BAMBU_STUDIO_PATH=bambu-studio`;
    Kiln finds `prusa-slicer` on PATH by itself. OrcaSlicer's own MCP server (its `--mcp`
    options, after 2.5.3) listens on 127.0.0.1, which the Flatpak shares with the host.
  - **Each slicer's own needs** (the apps, not the OS): PrusaSlicer slices with its
    defaults and takes settings as options (`--layer-height 0.3`) or `--load file.ini`.
    Bambu Studio slices with its defaults. OrcaSlicer refuses its bare defaults and wants
    a printer file and a process file (`--load-settings "process.json;machine.json"`):
    `orca-slicer --export-settings x.json model.stl` writes a complete one to start from,
    or export your presets from the app. CuraEngine wants a printer and an extruder
    definition (`-j …/creality_ender3.def.json -e0 -j …/creality_base_extruder_0.def.json`)
    and a few settings Cura's window would fill in (`-s roofing_layer_count=0 -s
    flooring_layer_count=0` for the Ender 3).
  - **PancakeSlicer** (an OrcaSlicer-based app, github.com/ZimengXiong/PancakeSlicer, AGPL)
    ships only as an AppImage, which Gear Lever keeps as `~/AppImages/pancakeslicer.appimage`.
    Its CLI and MCP server are bundled inside (`resources/engine/orca-webapp-server`).
    `/usr/libexec/oni-blue/bin/pancakeslicer-cli` finds the AppImage (Gear Lever's folder,
    `~/Applications`, or `PANCAKESLICER_APPIMAGE`), mounts it with
    `--appimage-mount` and runs the CLI from the mount. Then it becomes the CLI (`exec`),
    so MCP's stdin and signals reach it directly. `setpriv --pdeathsig TERM` ends the
    mount when the CLI ends, even after `kill -9`. `pancakeslicer-cli mcp` talks to the open
    app (it reads `~/.config/PancakeSlicer/local-connection.json`). `pancakeslicer-cli mcp
    --local` runs its own engine with no app open: the wrapper adds the engine, resources,
    the app's preset folder and the two manifest variables, the same ones the app passes
    its server. It never looks in `~/Downloads` and never makes a file executable, because
    a web page can drop a file with that name in Downloads. To add it to Claude Code:
    `claude mcp add pancakeslicer -- pancakeslicer-cli mcp`.
    Tested 2026-12-08 in the VM with the 0.5.14 AppImage (`scripts/vm-checks/run.sh pancake`):
    - the app opens, and `mcp` reaches it;
    - `mcp --local` lists 18 tools, slices a cube on "Prusa MK4S 0.4 nozzle" and downloads
      293 KB of G-code;
    - nothing stays mounted afterwards, even after `kill -9`.

Tested 2026-12-08 in the VM (`check-maker.sh`, 14 checks). Before the change, an
AppImage with the old runtime stopped with "fuse: failed to exec fusermount", and a USB
serial port (a `usb-serial` device hot-plugged through QEMU's monitor) opened only for
`dialout`. After it, old and new AppImages ran and mounted as the person, and the port
opened for oni without the group.

### 3D modeling (owner, 2026-12-09)

"Can this OS handle, meaning has the prerequisites, if there are any, to handle 3D modeling
software and the like? If not, build that in too." What 3D apps need, and where each comes from:
- **Drawing with the card** (the viewport, Eevee, FreeCAD, OpenSCAD, game engines, Onshape
  in a browser): OpenGL and Vulkan. Mesa in the image and the GL extension in every Flatpak
  have them for AMD and Intel; the NVIDIA images have NVIDIA's driver.
- **Rendering with the card** (Blender's Cycles):
  - NVIDIA: CUDA and OptiX. Blender from Bazaar has them through Flathub's NVIDIA GL
    extension, which Flatpak installs to match the driver (Graphics -> Steam after a driver
    update). Nothing to add.
  - AMD: HIP, which needs ROCm's runtime (`libamdhip64.so.7`) and `/dev/kfd` (systemd
    opens it to everyone, `0666`). Flathub's Blender has neither: the Freedesktop runtime
    carries no ROCm, and its `--device=dri` doesn't include `/dev/kfd` (Blender issue
    120451). In Fedora 45, `rocm-hip` requires `hipcc`, which requires `rocm-device-libs`,
    which requires `rocm-llvm-static`: 3 GB installed for a 30 MB library, so it can't go
    in the image.
  - Intel: oneAPI, which needs Intel's compute runtime and the Level Zero loader
    (`libze_loader.so.1`), about 470 MB with LLVM 22. The Flatpak has no Level Zero either
    (Freedesktop's GL extension carries only Mesa's OpenCL, rusticl, checked in 25.08 and 26.08).
- **`ujust blender-gpu`** (`/usr/libexec/oni-blue/blender-gpu`) puts that weight only on
  the PCs that ask:
  - a toolbox container `oni-blender` from Fedora's toolbox image (same release as the
    image, `/etc/containers/toolbox.conf`). In it: the libraries blender.org's build needs
    and Fedora's toolbox image lacks (from `ldd` on Blender 5.3.1 and the Wayland and X11
    libraries Blender opens itself: libglvnd, Mesa's GL, EGL and Vulkan drivers, libXi,
    libXfixes, libXrender, libXxf86vm, libxkbcommon, libdecor, Wayland's client, cursor and
    EGL), then `rocm-hip` for AMD (the container's `/usr` comes to 4 GB) or
    `intel-compute-runtime` and `oneapi-level-zero` for Intel. Weak dependencies stay out;
  - blender.org's newest Linux build, found in `download.blender.org/release/` (the newest
    `BlenderX.Y/` folder that has a `-linux-x64.tar.xz`, looking back two series, since a
    new series' folder can appear before its Linux build), checked against the release's
    `blender-X.Y.Z.sha256` list, unpacked into `~/.local/share/oni-blue/blender/<version>`
    with `current` pointing at it;
  - its entry, written inside the container (`/usr/share/applications/blender.desktop`
    and Blender's icon), which container-apps turns into the launcher's "Blender (GPU
    rendering)" with `toolbox run -c oni-blender` in front. Blender's window class (its
    Wayland app id) is `blender`, the entry's id too, so the dock matches it. The entry
    starts Blender with `--gpu-backend opengl` (Vulkan, below);
  - at the end it runs Blender headless (`-b --factory-startup`) and prints the cards
    Cycles lists for HIP or oneAPI, or says the card is too old: Blender's HIP needs RDNA
    (Radeon RX 5000, Ryzen 6000 graphics) or newer, its oneAPI needs Arc (also Core Ultra's
    built-in Arc).
  - The daily `oni-blender-gpu-update.timer` (enabled for everyone, runs only once
    `current` exists) gets a newer release (never an older one) and runs
    `dnf upgrade` in the container. Old versions are deleted only while no Blender from
    `~/.local/share/oni-blue/blender` is open (`pgrep -f` on that folder; toolbox shares the
    PC's process list). Blender starts as `current/blender`, so a check for the version's own
    folder alone misses it; `remove` refuses while it's open, for the same reason.
  - `remove` deletes the container and the program files; `.blend` files and
    `~/.config/blender` stay. NVIDIA cards and PCs without AMD or Intel graphics get a
    message and exit 3: Blender from Bazaar is the answer there.
  - Offline test: `scripts/test-blender-gpu/run.sh` (in CI too).
  - VM test, 2026-12-09 (`scripts/vm-checks/run.sh blender`, the Intel path, 22 checks):
    install in 45 s once Fedora's toolbox image is there; the container takes 3.1 GB with
    that image, Blender 1.3 GB. Cycles renders a frame, the window opens from the launcher
    entry, `remove` refuses while it's open, `update` and the daily service run, and
    `remove` leaves `~/.config/blender`. The first run found that toolbox's helpers
    (its `p11-kit server`) inherited the lock file and held the lock until a restart:
    `flock -o` now keeps the lock out of everything the script starts.
  - Tested 2026-12-09 on the owner's PC (Radeon 780M, gfx1103) in a `fedora-toolbox:45`
    container with `rocm-hip` 7.2.2 and Blender 5.3.1: Cycles lists "AMD Radeon 780M
    Graphics" under HIP and renders a 640x360 frame with 64 samples on it in 1.4 s.
- **Blender's Vulkan backend doesn't start on Hyprland** (Blender 5.3.1 and Mesa 26.2,
  2026-12-09; Blender issue 167536, open). A `WAYLAND_DEBUG=1` trace shows Blender give its
  window a `wp_color_management_surface_v1`, then Mesa's Vulkan code give the same surface a
  second one. The protocol forbids that, and Hyprland closes the connection ("CM Surface
  already exists"). Any Mesa driver hits it, and so does Blender from Bazaar. OpenGL, still
  Blender's default, works, and Cycles renders on the card with either. Two ways to land on
  Vulkan anyway:
  - choosing it in Preferences → System. Blender then closes at every start; from a
    terminal, `flatpak run org.blender.Blender --gpu-backend opengl` opens it again, and
    the preference can go back to OpenGL. `ujust blender-gpu`'s entry always passes
    `--gpu-backend opengl`;
  - an OpenGL Blender can't use. Blender then falls back to Vulkan by itself. The test VM
    does this: its virtual GPU (virgl) gives Blender `EGL_BAD_MATCH`, so
    `scripts/vm-checks/check-blender.sh` uses Mesa's software OpenGL
    (`LIBGL_ALWAYS_SOFTWARE=1`). There both Blenders open (tested 2026-12-09).

  When the upstream issue is fixed, drop `--gpu-backend opengl` from `entry()` in
  `blender-gpu` and this note.
- **3D mice** (3Dconnexion SpaceMouse and the older ones Logitech made): apps talk to
  spacenavd over `/run/spnav.sock`; Flathub's Blender and FreeCAD bind that socket into
  their sandbox (`--filesystem=/run/spnav.sock:ro`, `SPNAV_SOCKET`). spacenavd (Fedora
  package) isn't enabled; `70-oni-blue-spacemouse.rules` starts it when a SpaceMouse is
  plugged in (vendor `256f`, or Logitech's `046d` with spacenavd's own product list),
  by cable, receiver or Bluetooth (the input device's `id/vendor`, which Bluetooth has
  too). Blender in the toolbox reaches it at `/run/host/run/spnav.sock` (its entry sets
  `SPNAV_SOCKET`). Fedora's unit is locked down (`ProtectSystem=strict` and more) and still
  makes the socket, mode 0777, so it needs no drop-in. Tested 2026-12-09 in the VM
  (`scripts/vm-checks/run.sh 3d`, a fake SpaceMouse through uinput): a plain mouse
  starts nothing; the SpaceMouse starts spacenavd, which takes it, and oni's client reads
  its moves from the socket.

### Mice (owner, 2026-12-14)

"I want to be able to customize the way certain buttons do certain things... across mice,
or make sure if there's a certain software that is for the particular mouse that it works
flawlessly and doesn't collide with anything else." Owner's pick: no button-recording UI
of our own yet. Three layers, by what the mouse sends:
- **Buttons the mouse already sends** (left, right, middle, back `mouse:275`, forward
  `mouse:276`, extras `mouse:277`-`279`, tilt as `mouse_left`/`mouse_right`): Hyprland binds,
  set with `dms keybinds set hyprland mouse:N '<action>'`, so they land in DMS's
  `binds-user.lua` and DMS Settings → Keybinds shows and edits them. `hl.dsp.send_shortcut`
  sends a key to the app instead. DMS's recorder takes keys and the wheel, not buttons
  (2.2.1 `Widgets/KeyCaptureField.qml`; its editor's new Mouse switch only marks the bind),
  so the key name is typed. Nothing runs for this.
- **Logitech HID++** (gesture button, thumb wheel modes, SmartShift, DPI, diverting any
  button): Solaar from Flathub (`io.github.pwr_solaar.solaar`, `--device=all`). The image
  has Fedora's `solaar-udev` (`42-logitech-unify-permissions.rules`: `uaccess` on Logitech
  hidraw, and on `/dev/uinput`, which Steam's rule already opens). Without it hidraw is
  root-only and Solaar sees nothing. `/etc/xdg/autostart/io.github.pwr_solaar.solaar.desktop`
  starts it hidden in the tray from login, only while the Flatpak's export exists
  (`TryExec`, which systemd's autostart generator honors), after DMS's tray
  (`50-oni-after-tray.conf`). Gestures: `divert-keys` "Mouse Gesture Button" set to "Mouse
  Gestures" (`ujust mouse logitech` runs `solaar config` per HID++ device), then rules with
  `MouseGesture` (Solaar reads the moves from the mouse, so it works on Wayland) and
  `KeyPress`, which Solaar sends through its own uinput keyboard, keysyms resolved with the
  live keymap (GDK), so Mac-style key swaps still give the right key. Limits of the
  Flatpak: `Execute` runs inside the sandbox (no `hyprctl` or `dms`), so rules press keys and
  DMS binds those keys to actions; `Process` conditions need GNOME. Starter rules:
  `/usr/share/oni-blue/solaar/rules.yaml`, copied once when the user has none. A click
  opens the overview (Super+Tab); held, the moves go round DMS's overview grid, fixed at
  `overviewRows` 2 by `overviewColumns` 5 (`persist: false`), empty desktops too: left and
  right press Super+Ctrl+Shift+Left/Right (`r-1`, `r+1`), up and down Super+Ctrl+Up/Down
  (`r-5`, `r+5`). Owner (2026-12-14): the gestures stop on empty desktops too, while the
  keyboard's Super+Ctrl+Left/Right keep `e-1`/`e+1` (the desktops in use, wrapping round,
  like Windows). The first version pressed those and skipped empty desktops left and right.
  No custom code, so nothing wraps: left on desktop 1 and up on the top row do nothing
  (tested), right or down past the grid opens desktop 11+, a third row in the overview.
  The four keys are in `/etc/skel` binds; for older accounts `mouse logitech` sets them with
  `dms keybinds set` when it copies the starter, only where the account has no bind on them
  (Super+Ctrl+Shift+arrows and Super+Ctrl+Up/Down are in no Your Style preset; Mac's
  Ctrl+Alt+Super+arrows are). Wrapping would need a Lua function bind; not asked for yet.
- **Gaming mice with on-board memory**: Piper from Flathub, which talks to `ratbagd`
  (`libratbag-ratbagd`, in the image, D-Bus activated: never at boot, no idle RAM; the
  build checks it isn't enabled). It writes into the mouse, so nothing keeps running.

**Function keys** (owner, 2026-12-14: "have the function key by default on or off"):
Logitech keyboards keep Fn lock (Fn+Esc) only until they reconnect. Solaar's `fn-swap`
("Swap Fx function"; true: the icons without Fn) is saved per device and set again on
every connect, from the window or `solaar config "MX Keys" fn-swap true`. Oni Blue's
default (owner, 2026-12-14: the icons first wherever a keyboard has them): `mouse logitech`
sets `fn-swap true` on each device only when Solaar's `config.yaml` doesn't exist yet, so a
later choice in Solaar stays. Apple keyboards: `hid_apple` `fnmode=3` already gives Apple's
own the icons first. Laptops and other keyboards decide in firmware (Fn+Esc, a BIOS
setting); a few expose it to Linux (`ideapad_laptop` `fn_lock`, `asus_wmi`
`fnlock_default`): not handled yet.

**Collisions.** Only one program may drive a Logitech device's HID++ buttons: Solaar,
logiops (`logid`), OpenLogi and Mouser all divert the same controls and undo each other.
`ujust mouse logitech` refuses (exit 4) while another runs or a second Solaar is on the
host. libratbag lists MX mice too (`logitech-MX-Master-3.device`), so with both installed
`ujust mouse gaming` says to change a Logitech mouse in Solaar only; ratbagd writes only
when Piper saves. Solaar doesn't touch DMS: batteries still come from the kernel through
UPower, its tray icon and notifications go through DMS. OpenLogi was the earlier plan;
dropped (2026-12-14): its docs call it not yet stable, and its per-app profiles are
X11-only. input-remapper not shipped: a root service that grabs every mouse, for what
Hyprland binds already do.

**Tested** 2026-12-14 on an MX Master 3 and MX Keys through a Unifying receiver: a
`mouse:279` bind through `dms keybinds set` reached Hyprland (`hyprctl binds`) and showed in
`dms keybinds show`. Solaar 1.1.20 from Flathub saw nothing until the `solaar-udev` rule was
in place, then both devices; `mouse logitech` copied the starter rules, saved the gesture
button as Mouse Gestures, started one Solaar in the tray, and a second run changed nothing;
`fn-swap true` on the MX Keys was saved. The owner tried every gesture by hand (click,
and left, right, up and down onto empty desktops): all work. With a process named `logid` running it refused
(exit 4). Solaar's name match is a part of its own name ("MX Master 3 Wireless Mouse"), so
the helper drops the kernel's "Logitech " prefix; its process is `solaar` inside bwrap, so
the helper uses `flatpak ps` and `flatpak kill`, not `pgrep` on the app ID.

**After a Solaar update:** `KeyPress`, `MouseGesture` and `solaar config ... divert-keys`
names live in `logitech_receiver/diversion.py` and `settings_templates.py`. After a DMS
update, check whether its recorder learned mouse buttons; then the `status` hint in
`/usr/libexec/oni-blue/mouse` and FEATURES change.

### Work apps (owner, 2026-12-08)

"Can our system handle work apps pretty effortlessly, like VMware, like remote desktop,
Zoom... if it needs any prerequisites... we should be prepared for that. And we need a nice
way for users to be able to install that... i dont want yet another app." Checked against
the image, Flathub's API and each vendor's docs (sources at the end).
- **Finding them: Bazaar's Curated tab**, not a new app. Flathub's Bazaar is built with
  `-Dhardcoded_content_config_path=/run/host/etc/bazaar/config.yaml` (its Flathub
  manifest), so `/etc/bazaar/config.yaml` adds a **Curated** tab, through the same
  `host-etc` override as the blocklist (Bazaar hides duplicates). Sections: Meetings and
  chat, Remote desktops, Office and email, 3D printing and design. Every id must match
  Flathub exactly, case included (Thunderbird moved to `org.mozilla.thunderbird`; the old
  id is end of life and Bazaar shows nothing for it), and not be in `blocklist.txt` (the
  build checks that). To check the ids: `curl -s https://flathub.org/api/v2/appstream/ID`
  must return that id.
- **Meetings:** Zoom (`us.zoom.Zoom`, x86 only, not published by Zoom), Teams for Linux
  (shown as "Portal for Teams"; Microsoft's own Linux route is the Teams web app in Chrome
  or Edge), Slack (x86 only), Mattermost, Element. Webex and Meet run in a browser; Cisco's
  Webex RPM isn't on Flathub. Screen sharing goes through xdg-desktop-portal-hyprland and
  PipeWire. Zoom on Hyprland has shared black or inverted screens upstream
  (xdg-desktop-portal-hyprland #178): not tested here yet.
- **Remote desktops out:** Remmina, Connections, Thincast, KRDC, RustDesk, AnyDesk,
  Parsec (x86 only), all on Flathub. Smart cards for RDP: `pcscd`, `ccid` and `opensc` are
  in the image.
- **Being controlled from elsewhere: not possible yet.** xdg-desktop-portal-hyprland 1.5.0
  offers screen sharing but no RemoteDesktop portal, so RustDesk, AnyDesk and TeamViewer
  can only connect out. `wayvnc` would do it, behind a switch that's off.
- **VDI:** Omnissa Horizon and Citrix Workspace have no Flatpak. Horizon: Omnissa's RPM
  layered with rpm-ostree (reported working on Bazzite), or HTML Access in a browser.
  Citrix: its tarball installs as the user into `~/ICAClient`; its RPM needs
  `webkit2gtk3`, which Fedora dropped, and Citrix says Wayland isn't supported (it runs
  under XWayland). The "extra app" Zoom needs there is its VDI plug-in: it goes into the
  Horizon or Citrix client on this PC and must match the Zoom VDI version on the remote
  desktop. None of this is tested here, and there's no `ujust` recipe for it yet.
- **VMware Workstation and VirtualBox:** both build kernel modules against the kernel's
  headers and need them signed for Secure Boot; neither works on a read-only `/usr`, and
  Universal Blue's prebuilt drivers don't include them. Virtual Machine Manager (DX) runs
  VMs instead; `qemu-img convert` turns a `.vmdk` disk into `.qcow2`.
- **VPNs:** NetworkManager had OpenVPN and OpenConnect (Cisco AnyConnect, GlobalProtect,
  Fortinet, Pulse) with their GNOME sign-in dialogs, but nothing could create one: DMS
  only imports `.ovpn` and WireGuard `.conf` files, and GNOME Settings is gone. The image
  now has `nm-connection-editor` ("Advanced Network Configuration"), plus Libreswan
  (IPsec: Fedora retired the vpnc plugin for Cisco IPsec and the fortisslvpn one in 45)
  and SSTP. DMS connects what the editor creates.
- **Kerberos:** `krb5-workstation` (`kinit`, `klist`) for a company's single sign-on in
  browsers, RDP and VDI. Joining a domain (`realmd` is in the image, `adcli` isn't) is
  untested.
- **Printers:** DMS Settings → Printers; CUPS, ipp-usb, HPLIP and Gutenprint are in the
  image.

Tested 2026-12-08 in the VM (`check-workapps.sh`): Bazaar read the page through
`host-etc`, showed the Curated tab with all 25 apps found on Flathub, and its search
found Zoom but not Flathub's 1Password or Proton Pass (`blocklist.txt`). On the built
image (45.20261208.dev1750, 14 of 14), the VPN editor opened, and its **+** listed IPsec,
Cisco AnyConnect, Juniper, GlobalProtect, Pulse, F5, Fortinet, Array, OpenVPN and SSTP,
with WireGuard under Virtual; `kinit` and `klist` were there.

Sources: Fedora Magazine on the retired vpnc and fortisslvpn plugins;
xdg-desktop-portal-hyprland issue 178; Zoom's VDI admin guide
(library.zoom.com, VDI administration); Citrix Workspace app for Linux system
requirements and install pages; Universal Blue's forum thread on the Horizon RPM;
Fedora's docs and forum on VMware; Microsoft's Teams web app announcement for Linux;
Bazaar's docs (overview.md) and its Flathub manifest.

### Homebrew and root

The owner installed Tailscale with Homebrew, then `brew services start tailscale` said
it needs root, and `sudo brew ...` said "command not found". Nothing explained why or
what to do instead. No other atomic distro we found detects this (2026-12-05 research:
Bluefin, Aurora and Bazzite preinstall Tailscale; Aurora adds Homebrew to sudo's path).

Why Homebrew can't run root services here:
- sudo's `secure_path` doesn't include `/home/linuxbrew/.linuxbrew/bin`.
- `sudo brew services start` writes the unit to `/usr/lib/systemd/system`
  (`Library/Homebrew/services/system.rb`, `boot_path`), which is read-only on bootc.
- As root, Homebrew hands the formula's files to root (`take_root_ownership` in
  `services/cli.rb`), so later upgrades and `brew-upgrade.timer` need `sudo rm`.
- Root would run files any program in the owner's account can change.

So Oni Blue keeps sudo as it is and answers at the moment it matters:
- `/usr/bin/brew` (bash) is the front door. ublue's hooks add Homebrew's `bin` after the
  system folders (`/etc/profile.d/brew.sh`, `ublue-brew.fish`, `--append`), so it wins for
  the owner and for sudo. Everything else `exec`s Homebrew at once. An account that
  doesn't own `/home/linuxbrew/.linuxbrew` gets one sentence, never Homebrew's files.
- `/usr/libexec/oni-blue/brew-guard` (Python) gets three cases:
  - root (`sudo brew ...`): "leave out sudo" and the same command without it. For
    `sudo brew services start NAME` with a root service it explains why and shows the
    system way instead. Stops with exit 1.
  - `brew services start|run|restart NAME` when NAME's service has `require_root`:
    explains, then offers the system way first. It looks only when `opt/NAME/*.service`
    exists (Homebrew 7 names it `sh.brew.NAME.service`), and reads `require_root` from
    the formula Homebrew keeps in `opt/NAME/.brew/NAME.rb`, falling back to
    `brew info --json=v2`. With `ujust install-NAME`: 1 runs it and
    then removes Homebrew's copy, 2 starts Homebrew's copy anyway, 3 cancels. Without
    one: it shows `rpm-ostree install NAME` and offers "anyway" or cancel.
  - `brew install|reinstall NAME...`: when `ujust install-NAME` exists, it offers that
    first (or Homebrew's copy, or cancel). After the install, a NAME with a root service
    gets the same advice.
- No terminal to ask in (scripts, timers): it prints the advice and lets Homebrew go on.
  `ONI_BREW_GUARD=0` skips everything (`sudo ONI_BREW_GUARD=0 brew ...` runs Homebrew as
  root, for someone who knows why).
- A `ujust install-NAME` recipe is matched by name in `oni-blue.just`. Adding a recipe for
  another root tool makes brew offer it with no other change.
- Terminal text is translated through `oni-tr` (shared `i18n/translations`).
- To check: `brew install tailscale` (offers `ujust install-tailscale`), then pick 2,
  then `brew services start tailscale` (offers it again), `sudo brew services start
  tailscale` (leave out sudo), and as another account `brew --version` (the sentence).

Homebrew's owner: `brew-setup.service` gives `/home/linuxbrew` to UID 1000, the first
account, and `brew-update`/`brew-upgrade.service` run as `User=1000`. Other accounts
can run the tools Homebrew installed but not `brew` (the sentence above), and `ujust
update` skips Homebrew for them with a line that says who owns it. `ujust homebrew-owner
NAME` (an admin) hands it over: `chown -R`, plus a `User=NAME` drop-in
(`/etc/systemd/system/brew-{update,upgrade}.service.d/50-oni-blue-owner.conf`). Use it
before removing the owner's account. A removed owner shows as its number. `ujust
check-health` says when the owner is gone, or when a file isn't the owner's (after `sudo
ONI_BREW_GUARD=0 brew ...`), and the fix: `ujust homebrew-owner` with the owner's name.

### Toolbox app

`com.onitsoga.OniBlue.Toolbox.desktop` runs `/usr/libexec/oni-blue/toolbox-open`, which
opens Ghostty with `--class=com.onitsoga.OniBlue.Toolbox`, so the window's app id is the
desktop id and the dock groups it with its pin. Inside:
- No toolbox: explains what one is, says it downloads about 400 MB, and asks (numbers,
  not y/n, so every language answers the same way). Yes runs `toolbox create -y`.
- If that fails, toolbox's error stays on screen with one line of ours: check the
  internet connection and free disk space. Toolbox says the same "failed to pull image"
  for both, and suggests `podman login`. Nothing is left half made (tested in the VM
  with the network off and with 150 MB free).
- One toolbox: opens it, whatever its name (made by hand or by the app).
- Several: asks once which one this app opens and remembers it in
  `~/.local/state/oni-blue/toolbox-last`. The app's "Pick a toolbox" action (right-click
  in the launcher or dock) runs `toolbox-open --choose` and asks again.
- No toolbox is made at install or login: most people never need the download.
- Typed in a terminal, `toolbox-open` runs in that terminal instead of a new window.

### Dock pins after app updates

The owner saw a pinned app, after an update, open the old version or nothing at all
(2026-12-05, reproduced in the VM with quickshell 0.3.2 and DMS 2.1.2):
- Quickshell rereads app entries only on a folder change
  (`src/core/desktopentrymonitor.cpp`, `directoryChanged`, then a full rescan). An
  updater that rewrites a `.desktop` file in place (`>`) makes no folder change, so DMS
  keeps the old entry, `Exec` included. The dock builds its pin-to-entry map on
  `applicationsChanged` (`Modules/SurfaceWidgets/ApplicationStrip.qml`) and a click on a
  pin whose entry is null does nothing (`Services/SessionService.qml`, no error).
- It also watches every parent folder (`~/.local/share`, `~/.local`, the home), so any
  unrelated file made there rescans everything. That's why it was "not always".
- A folder missing when DMS starts is never watched. `~/.local/share/flatpak/exports/share/applications`
  is missing until the first app installed for one account only.

The fix, without touching DMS:
- `oni-apps-rescan.path` (user, `graphical-session.target`) watches
  `~/.local/share/applications`, the user and system Flatpak folders and
  `~/.local/state/dms/session.json` (where DMS keeps pins) with `PathChanged`, which
  fires when a file there is closed after writing. It starts `oni-apps-rescan.service`,
  which also runs at login and runs `/usr/libexec/oni-blue/dock-pins`:
  1. Waits a second, so an updater finishes writing. systemd doesn't watch while it
     runs, so a burst of changes is one run.
  2. Keeps every pin working. A pin is a text that must stay as it is: windows join
     their pin when their app id equals it. So instead of changing a pin it writes a
     hidden alias `~/.local/share/applications/<pin>.desktop` (`NoDisplay=true`, marked
     `X-Oni-Pin-Alias=true`). Quickshell finds it by exact id first; DMS's launcher
     doesn't list it. It writes one when a pin:
     - finds an entry whose program is gone (TryExec, else Exec's program);
     - finds nothing because its file was renamed (Gear Lever's "keep both versions"):
       the entry with the same id, `StartupWMClass` or Name as before, remembered in
       `~/.local/state/oni-blue/dock-pins.json` while the pin worked;
     - matches by window class and several entries share that class (an old version
       next to a new one, or one app from two sources), where Quickshell would pick
       one in hash order.
     The alias opens the best match among entries whose program is there: the same kind
     of install as before (Flatpak, AppImage or other), then the same class, the same
     name, the newest file, your own folders, the highest version in the id. Not the
     program name: every Flatpak starts `flatpak`. No match (the app was removed):
     nothing. Aliases no pin needs are removed. It never writes over a file it didn't
     make, and never changes a pin or a DMS setting. If `session.json` can't be read
     (missing, or caught half-written), it changes nothing.
  3. Makes and removes `~/.local/share/applications/.oni-apps-rescan` when an app file
     changed (or an alias did): Quickshell rereads every entry when an app folder
     changes. Not one folder up, in `~/.local/share`: Quickshell 0.3.2 rereads on a
     change there too, but dux-qt-base, the fork DMS moves to, ignores parent folders.
     The nudge happens during the run, which systemd doesn't watch, so it starts no
     second run (checked in the VM: one run, then none for 15 s).
     A change to `session.json` alone doesn't cause a reread.

Every case, and what the pin does:

| Situation | The pin |
|---|---|
| The app rewrites its entry in place | Opens the new version (the reread) |
| Renamed: new file name, old one gone | Alias to the entry with the remembered id, class or name |
| Old and new version side by side, pinned by window class | Alias to the newest file that runs |
| Old and new side by side, pinned by the old entry's own id | Opens that entry while it works: you pinned it |
| An entry whose program is gone | Skipped; alias to a working match |
| One app from two sources (Flatpak and a package), same class | Pinned by id: unaffected. By class: the kind it opened before |
| A Flatpak moved between "just me" and "everyone" | Same id, works |
| Uninstalled, nothing like it | Stays and does nothing (DMS) until it's back or you unpin it |
| Uninstalled, another app with the same name | Opens that one (name match). Unpin if that's wrong |
| The app changes its window class | Opens the app, but its window gets its own dock icon until you pin it again. Merging them would mean changing the pin, a setting |
| Your own `.desktop` file with the pin's name | Never touched |
| Pinned, then updated before the next login | Remembered when you pinned (the `session.json` watch) |
| Docks on several screens, bar pins | All read |
| The login screen's account (`greeter`) | Skipped |
| dock-pins fails | Error in the journal; the reread still happens |
| An app that comes with the image | Changes after the restart; dock-pins runs at login |
- `ai-tools` writes a desktop app's entry next to the old one and renames it over.
- Already safe: system Flatpak updates replace the export link with a rename;
  `container-apps` writes atomically; Gear Lever and `ai-tools` run
  `update-desktop-database`, which renames `mimeinfo.cache` into place.

To check in the VM: pin an app, rewrite its `.desktop` file in place with a new `Exec`
(`cat > file`), click the pin: the new command runs.
`journalctl --user -u oni-apps-rescan` shows one run per change.
Rename a pinned app's file, or add a second entry with the same `StartupWMClass` and a
newer file: `ls ~/.local/share/applications` shows the `<pin>.desktop` alias, and the
pin opens the new one. Offline, in seconds and in CI: `scripts/test-dock-pins/run.sh`
(renamed entry, unpinned, two entries with one window class, your own file, nothing to
open, `session.json` caught half-written).

### Who can update (owner, 2026-12-05)

Fedora's rules, unchanged. The owner first asked for admin-only system updates; the
source showed why that doesn't work:
- `rpm-ostree upgrade --check`, which DMS's Software updates runs at startup, calls
  `AutomaticUpdateTrigger`, and rpm-ostree asks polkit for
  `org.projectatomic.rpmostree1.upgrade` for that and for an install alike
  (`src/daemon/rpmostreed-os.cxx`, `os_authorize_method`: "unite these for now"). A
  rule can't tell a check from an install, so admin-only installs would give every
  standard account an admin password prompt at each check, from login on.
- It would protect nothing: `AutomaticUpdatePolicy=stage` (`/etc/rpm-ostreed.conf`) has
  `rpm-ostreed-automatic.timer` (root, at midnight, with our drop-in
  `rpm-ostreed-automatic.timer.d/10-oni-blue-nightly.conf`) prepare the same
  signed update for the whole PC, and any restart applies it.

| What | Who |
|---|---|
| Check for updates | Everyone, no prompt |
| Prepare the update overnight | The PC (root), for all accounts |
| Get tonight's update now (Software updates → Install, `ujust update`) | Anyone signed in at the PC (`org.projectatomic.rpmostree1.rules`) |
| Restart to apply it | Anyone; an admin's password if another account is signed in (logind) |
| Roll back, switch image or channel, an older version, add packages, boot options, clean up | Admin |
| Install or remove apps for everyone (system Flatpaks) | Admin; "just for me" installs need no admin |
| Update apps (Flatpak) | Everyone |
| Firmware | Admin (`org.freedesktop.fwupd.rules`) |
| Homebrew | The account that owns it (see Homebrew and root) |

`ujust update` names the versions (2026-12-20): the one you run, the one it downloads,
already downloaded, or that you run the newest, then which one waits for a restart.
rpm-ostree records no version for an image it hasn't pulled (`cached-update` has none),
so the recipe reads the image's `org.opencontainers.image.version` label from the
registry (`skopeo inspect --no-tags` of the origin, 30 s at most, as the user: a private
image's login is root's, so it gets none). Only words: `rpm-ostree upgrade` runs the same
in every case, since it also updates layered packages. Offline, a local image (the test
VM's `oci:` origin) or no label: it says only the version you run, as before.

Rejected: "admins decide when" (no nightly staging, installs locked, DMS's system check
off for standard accounts). Security fixes would wait for an admin to sign in, and it
needs per-account DMS settings.

Settings are never changed for accounts that exist: defaults go to `/etc/skel` only, so
new accounts get them. An existing account gets them with `ujust reset-desktop`, or by
turning the setting on. The build lists every file that may name DMS's settings files.

Apps update without anyone asking: `oni-flatpak-update.timer` (root, daily) for apps
installed for everyone, and `oni-flatpak-update-user.timer` (each account, daily, only
when `~/.local/share/flatpak/repo` exists) for apps installed "just for me". Homebrew
updates as its owner (`brew-update.timer` every 6 h, `brew-upgrade.timer` every 8 h).

The update timers (the system's, Flatpak's, AI apps', Ollama's, Thorium's, browsers' from
their makers) run at midnight: `OnCalendar=daily`, `Persistent=true` and
`RandomizedDelaySec=10min`. A PC that was off then catches up within 10 minutes of
starting, one that was asleep as it wakes. Fedora's `OnBootSec=1h` and
`OnUnitInactiveSec=1d`, like our old `OnBootSec`/`OnUnitActiveSec` timers, count only
time awake, so a laptop that sleeps got its updates days late (`Persistent=` does
nothing without `OnCalendar=`). Each of those services has `ExecCondition=/usr/bin/nm-online
-q -t 30`: the timer also fires the moment a PC wakes, before Wi-Fi is back, and with no
network the run is skipped, not failed. The weekly clean-up (`oni-housekeeping.timer`,
no network needed) uses the same settings with `OnCalendar=weekly`. `oni-flatpak-update.service` runs no `flatpak uninstall --unused`
after the update: as root it counts only root's own apps, so it removed the runtimes of
apps people installed just for themselves. `ujust clean-system` and `ujust artcraft off`
run `/usr/libexec/oni-blue/flatpak-unused` as the person instead. Run by you, Flatpak counts
the system's apps and yours, still not another account's (`flatpak_dir_list_unused_refs` in
Flatpak's `flatpak-dir.c`, checked 2026-12-09). So with a second account on the PC it cleans
only your own runtimes and leaves the system's. For those, `flatpak-tidy` (root, at every
boot, from `flatpak-install`) reads every account's apps itself and removes only platforms
nothing uses (Flatpak list, above).

### Accounts (owner, 2026-12-06)

The installer makes one admin (`oni-install`: `useradd -m -G wheel`, plus `greeter`) and
records it in `/etc/oni-blue/main-account`: only that account's password opens the disk.
DMS makes the others: **DMS Settings → Users & accounts** (the picture at the top of its
menu) → **Add user**, with switches for admin (`wheel`) and the login screen (`greeter`,
for auto-login and Sync). The same page sets passwords, makes or removes admins and
deletes accounts (`userdel -r`, home folder included). Everything goes through `pkexec`,
so it asks for an admin's password (DMS's `Services/UsersService.qml`, 2.1.2). There's
no `ujust` command for it: the owner's rule puts settings in DMS where DMS has them. The Security app's
Accounts page (admins) resets another account's password.
- Toolbox needs container ids: DMS runs `useradd -m`, which adds them (`SUB_UID_COUNT`
  in `/etc/login.defs`; the build checks it).
- A new account gets `/etc/skel` as it is in today's image, the welcome guide at its
  first login, and every privacy choice off. Never the disk password.
- A password set on DMS's Users page doesn't reach that person's keyring (it runs as
  root), so their saved passwords stay on the old one. A notice at their next login
  offers the fix (Saved passwords, in the Security app section).
- Before deleting the account that owns Homebrew, run `ujust homebrew-owner OTHER`.
  `useradd` reuses the lowest free id, so after the first account (1000) is gone the
  next account made gets 1000, and with it Homebrew, unless someone else owns it by
  then.

Restarting with another account still signed in asks for an admin's password (logind's
`reboot-multiple-sessions`).

### ujust install commands

For anything that runs as root and has no good Flatpak (Where software comes from, 4).
Every `install-NAME` command follows `install-tailscale`:
- one `pkexec`, so one admin password; exit 126/127 says "Nothing changed";
- `rpm-ostree install --idempotent --apply-live`, else without `--apply-live` (an
  update already waiting): exit 3 says to restart and run it again to finish;
- only repositories with no Fedora version in their path, or Fedora's own packages. A
  versioned third-party repo holds back the next major Fedora upgrade until its vendor
  publishes one;
- a repo file goes only after the package (a layered package without its repo stops
  updates), and when the install itself failed;
- `--remove` undoes it; the user's data stays;
- `brew install NAME` offers `ujust install-NAME` by name (brew-guard), with no other
  change;
- the build checks the recipe is there and the package isn't in the image.

| Command | Packages | Notes |
|---|---|---|
| `install-tailscale` | `tailscale` (Tailscale's repo), Trayscale (Flathub) | See FEATURES |
| `install-docker` | `moby-engine docker-compose docker-buildx` (Fedora) | Adds the account to `docker`, which is as good as root: an admin's password lets a standard account in too. The group line is copied from `/usr/lib/group` to `/etc/group` first, since `usermod` reads only `/etc/group`. `docker.socket`. `/var/lib/docker` stays after `--remove`. Recheck the package names after a Fedora upgrade (`dnf repoquery`) |
| `install-vscode` | `code` (`packages.microsoft.com/yumrepos/vscode`) | Updates with the system. Settings stay in `~/.config/Code` |
| `install-claude-desktop` | Anthropic's repo, in the home folder, through `ai-tools` (with Claude Code) | No root, updates daily |
| `install-1password` | `1password 1password-cli` (`downloads.1password.com/linux/rpm/stable`, signed repo and packages) | Security → Saved passwords offers it. Layered, its `/opt` files go to `/usr/lib/opt/1Password` with a link made at boot by `/usr/lib/rpm-ostree/tmpfiles.d/1password.conf`; the recipe runs that file at once. Its polkit policy names who may approve the CLI and SSH agent, a list the package fills from `/etc/passwd`, which it can't see while layering: the recipe writes a copy with every account (uid 1000-59999) to `/etc/polkit-1/actions/` (polkit 127 reads both; the copy there wins) and restarts polkit, which misses both files after `--apply-live` (DMS's password prompt comes back by itself). Run it again after adding an account. It starts `oni-1password-lock.service` at once (1Password locks with the screen; Saved passwords). It writes the repo file first, every time: a staged removal lost to a power cut (no finalize) leaves the package layered without its repo, and running the recipe again mends that. It checks the requested packages of the deployment that boots next (`deployments[0]`), not `rpm -q`, which still says yes while a removal waits for the restart. Its groups (`onepassword`, `onepassword-cli`) get ids from the user range (tested 8.12.48: 1002-1004). When Flathub's 1Password is installed too, it asks (in a terminal only) to remove that copy: its SSH agent can't reach ssh (Saved passwords → `sandbox`) |
| `install-proton-pass` | none: `ai-tools install proton-pass`, which installs `pass-cli` with Proton's installer (`proton.me/download/pass-cli/install.sh`, into `~/.local/bin`), then the app from Proton's `.deb` into `~/.local/share/oni-blue/apps` (x86 only; ARM gets `pass-cli`) | Security → Saved passwords offers it in both cards, in a terminal. No root. `--remove` removes both (settings and the account stay). Proton's SSH agent needs a sign-in and a service; not set up. Details: Saved passwords |
| `install-codecs` | `libavcodec-freeworld` (RPM Fusion free, signed, `gpgcheck=1` with the key from `distribution-gpg-keys`) | H.264 and HEVC, patented, opt-in (owner, 2026-12-15). The one versioned repo allowed: RPM Fusion branches with Fedora, before each release. See File previews |
| `install-proton-pass-cli` | `ai-tools install pass-cli` alone | For a PC that wants only the command line. `--remove` also removes the app, like every ai-tools command line |

Two more commands change how the system is set up:
- `ujust channel [stable|testing]`: `pkexec rpm-ostree rebase` to the same image with the
  other tag, only when the PC follows `ghcr.io/onitsoga-labs/oni-blue*:stable` or
  `:testing`. Both tags are the same signed digests, so the signature check stays.
  Going back to stable can mean an older version until stable catches up: rebase allows
  that, and what's new stays quiet (docs/RELEASES.md).
- `ujust ssh on|off|status`: `sshd` stays off and port 22 closed by default (owner,
  2026-12-01; the build checks sshd isn't enabled). `on` enables sshd and runs `firewall
  open 22/tcp`, which turns the firewall's SSH rule on; `off` undoes both. With ours off, the
  firewall step says to turn it on first (`ujust firewall use-oni`), or to use `firewall-cmd`
  when someone installed firewalld and it's in charge.

Later, when someone asks: Mullvad VPN, Cloudflare WARP, ZeroTier, OpenRGB's rules, Sunshine. Not offered: VirtualBox (kernel modules,
Secure Boot), Waydroid, and anything that works well from Flathub.


### Launcher

Oni Blue's own launcher (card ONI-128, design in `docs/design/launcher.md`) is the system
plugin `oniLauncher`. It draws its own window and view, and runs DMS's own launcher
engine inside it for apps, files, clipboard, settings, power and DMS plugins. It adds an
offline calculator and units (`Calc.js`), Run (`>`), a Web apps section and web search.

- **How it opens.** `/usr/bin/oni-launcher` calls `dms ipc call oniLauncher …`. Any answer
  that doesn't start with `ONI_LAUNCHER_OK` (plugin off, "Open this launcher" off, DMS
  restarting) opens DMS's launcher instead (`dms ipc call spotlight …`). The seeded
  `binds.lua` (Super+Space, Super+R, Super+.) and `gestures.lua` (`launcher`)
  call `oni-launcher`. Super+V stays DMS's clipboard.
- **Dock.** New accounts get our dock widget (`widgetId` `oniLauncher`) and DMS's own
  `launcherEnabled: false`, from `/etc/skel`. Existing accounts switch with
  `ujust launcher oni|dms`, or the two buttons on the settings page. Both go through the
  plugin (`dock` IPC, `SettingsData.updateDockConfig`), because DMS keeps its settings in
  memory. Switching the plugin off in Settings → Plugins gives the dock DMS's button back.
- **Keys of existing accounts.** `ujust launcher oni|dms` swaps only the four launcher
  lines in `~/.config/hypr/dms/binds.lua`, and only while they read exactly as we or DMS
  wrote them. A line the person changed is left alone. Then `hyprctl reload`.
- **Web search** is off (privacy, below). Engines: DuckDuckGo, Startpage, Brave Search,
  Google, or a custom `https://…%s` address (`Model.js`, `customUrlProblem`). It sends
  only on Enter and makes no suggestions.
- **Chips** (ONI-174). One row: the chips that fit whole, then a **More ▾** chip with the
  rest (`Model.js`, `fitChips`); More shows the active chip's name when that one is in
  it. The wheel over the row, Ctrl+Tab and Ctrl+1–9 step through all chips in the shown
  order. The settings page saves `chipOrder` and `chipHidden` (plugin settings) by key:
  `webapps` and DMS's English category names (`Model.js`, `CHIPS`), so a saved
  order survives a language change. "All" stays first. A new DMS category needs a row in
  `CHIPS` (icon and DMS's translation context from `AppSearchService._categoryMap`).
- **Icons.** Phosphor Duotone (`/usr/share/fonts/phosphor/Phosphor-Duotone.ttf`) in soft
  circles, like the installer: `Glyph.qml` draws a name from `Icons.js` (two code points
  from phosphor-icons/web v2.1.2 `src/duotone/style.css`). Without the font, or for a
  name not in `Icons.js`, DMS's Material icon stands in.
- **Settings button.** The gear at the right end of the search pill, and the search
  result "Launcher settings" (type "launcher settings"), open DMS Settings → Plugins →
  Launcher: `PopoutService.openSettingsWithTab(SettingsTabs.pluginPrefix + "oniLauncher")`.
- **Glass.** The panel follows DMS's Window opacity (`SettingsData.hyprlandWindowOpacity`,
  read only; at least 30 %), like the windows, not DMS's popup transparency (owner,
  ONI-174). Blur is DMS's `WindowBlur`, on only while DMS's Background blur is on. No
  layer rule in `rules.lua`.
- **Translations.** Words are in `oniLauncher/translations/<lang>.json` (DMS's plugin
  format, the same as Presets), looked up with `I18n.trFor("oniLauncher", …)`. Words DMS
  already has in every language (All, Apps, Open, Copy, Paste, Pinned, Settings, Plugins,
  Launcher, Size, Grid, List…) come from DMS through the fallback or `I18n.tr`, and
  aren't repeated. Every language has the same keys as `de.json`. Right-to-left
  languages mirror the panel and the settings page (`LayoutMirroring`, `I18n.isRtl`).
  The calculator's examples stay English, because it reads English words (`in`, `to`, `of`).
- **Logic tests:** `bun scripts/test-launcher.js` (calculator, units, engines, triggers,
  keyboard moves, chip order and fit, the settings phrase). Run it after
  changing `Model.js` or `Calc.js`.
- **VM check:** `output/vmshare/check-launcher.sh` (as root in the VM).
- **When DMS updates**, `DmsBridge.qml` holds most calls into DMS, but the other files
  call DMS too: grep them for `Service.`, `Data.` and `Proc.` (in 2.2.1:
  `CompositorService` `getFocusedScreen`, `toggleOverview`, `useHyprlandFocusGrab`;
  `PopoutService.toggleDankLauncherV2`; `PluginService` `loadPluginState`,
  `savePluginState`, `isPluginLoaded`, `getGlobalVar`, `setGlobalVar`, `globalVars`,
  `pluginDaemonInstances`; `Proc.runCommand`; `SettingsData` `getPluginSetting`,
  `updateDockConfig` and the settings below). Check in the
  source: `Modals/DLauncherV2/Controller.qml` (`openSession`, `setSearchQuery`, `setMode`,
  `executeItem`, `executeAction`, `pasteSelected`, `sections`, `searchMode`,
  `activePlugin*`, `itemExecuted`); `ItemTransformers.js` (item fields `type`, `icon`,
  `iconType`, `_hName`, `_hSub`, `actions`, `primaryAction`, `data.action`
  `power:<name>`); `AppSearchService` (`getAllCategories`, `getBuiltInLauncherTriggers`,
  `requestUninstallFlatpak`); `SessionData` dock pins and `hideApp`; `SettingsData`
  (`dockConfigs`, `updateDockConfig`, `launcherEnabled`, `launcherUseOverlayLayer`,
  `sortAppsAlphabetically`, `hyprlandWindowOpacity`); `AppSearchService.applications`
  and `_categoryMap` (names and translation contexts); `SettingsTabs.pluginPrefix` and
  `PopoutService.openSettingsWithTab`; `ClipboardLauncherPreview` and `AppEditView`; and the
  `spotlight` IPC target that `oni-launcher` falls back to.

### Presets (the "Your Style" app; name changed 2026-12-02, ids and files keep "presets")

ONI-178 (2026-11-30). One app makes keys, touchpad gestures and scrolling work like
Windows, a Mac or GNOME. Three parts, each `windows`, `mac`, `gnome` or `default`.

| Part | Where |
|---|---|
| The app | `oniPresets` DMS plugin, a dash tab (`PresetsTab.qml`). Launcher entry `com.onitsoga.OniBlue.Presets.desktop` runs `dms ipc call dash open plugin_oniPresets`. On for new accounts (`/etc/skel` plugin settings). Each style is a starting point: the shortcuts card's **Open Keybinds** button opens DMS Settings → Keybinds (`PopoutService.closeDankDash()`, then `openSettingsWithTab("keybinds")`, as DMS's own Weather dash tab does) |
| Every change | `/usr/libexec/oni-blue/presets` (Python, JSON out): `status [--json]`, `apply [--keys S] [--gestures S] [--scroll S] [--cmd-copy on\|off] [--swap-alt-win on\|off]`, `reset`, `update`, `validate FILE`, `first-login`. The app only runs this |
| The presets | `/usr/share/oni-blue/presets/presets.json` (`format` 1, `version`, `styles.{windows,mac,gnome}` with `keys`, `gestures`, `scroll`) |
| What it set | `~/.local/state/oni-blue/presets.json`: the picks, `cmdCopy`, and `owned` (each key it set or removed, with the exact line DMS wrote) |
| Use ⌘ in apps | Ordinary DMS keybinds that run `/usr/libexec/oni-blue/cmd-key KEY` or `cmd-key send MODS KEY` |
| Small key actions | `/usr/libexec/oni-blue/keys desktop \| zoom in\|out\|reset\|toggle \| kbd-light up\|down`: changes only the running session, never a file |
| First login | `oni-presets-first-apply.service` (user unit) runs `presets first-login` |

**How each part is set (DMS is never changed, rule dms.md):**
- **Keys:** `dms keybinds set|remove|reset hyprland "<KEYS>" "<action>" --desc …`. DMS
  writes `~/.config/hypr/dms/binds-user.lua`, so DMS Settings → Keybinds shows every key
  and the person can change it. Actions use names from an allowlist (`ACTIONS` in the
  helper: `launcher`, `overview`, `switchNext`, `screenshotArea`…), each mapped to a
  hyprlang action DMS 2.1.2 converts to Lua (`exec dms ipc call …`, `cyclenext`,
  `cyclenext prev`, `fullscreen 0 toggle`, `workspace e-1`). `none` means "remove"
  (`hl.unbind`). The helper never writes a command from the presets file.
- **The person's own keys win.** Before setting a key it reads `binds-user.lua`: a key
  that already has a line there is the person's, and is listed as `kept`. On a new
  style or reset it resets only keys in `owned` whose line is still the one DMS wrote
  for us; a changed line is the person's now and is dropped from `owned`.
- **Custom Lua in `binds-user.lua`.** Saving through DMS rewrites that file and keeps
  only `hl.bind`/`hl.unbind` lines. If other lines are there, the helper changes no
  keys and answers `custom_lines`; the app says why.
- **Gestures:** `dms ipc call oniGestures set <key> <value>` (see Gestures). Plugin off
  → `plugin_off`, and the app offers no gesture styles.
- **Scrolling:** `dms ipc call settings set touchpadNaturalScroll|mouseNaturalScroll true|false`.
- After keys or gestures: `hyprctl reload`.

**The keys of each style** (`presets.json` version 3, 2026-12-02). Each style adds what
people from that system reach for first. Oni Blue's own keys already follow Windows.
- Windows: `Win+S` and `Ctrl+Esc` launcher, `Win+;` emoji, `Win+Print` whole screen,
  `Win+Shift+Space` next keyboard layout, `Win+=`/`Win+-`/`Win+Esc` magnifier.
- Mac: `⌘Tab`, `⌃↑`, `⌘⇧3/4/5`, `⌃⌘Q`, plus `⌥⌘Space` Files, `⌘⇧/` shortcuts, `⌘H` show
  desktop, `⌘⇧Q` power menu, `⌃⌥Space` layout, `⌃⌥←/→/↩/⌫` snap left, right, maximize,
  restore (Rectangle's keys), `⌃⌥⌘←/→` monitor, `⌥⌘8`/`⌥⌘=`/`⌥⌘-` zoom.
- GNOME: `Super+Shift+Space` layout, `Super+Alt+←/→` and `Ctrl+Alt+←/→` desktops,
  `Super+Shift+Page Up/Down` and `Ctrl+Alt+Shift+←/→` move the window, `Super+Alt+8/=/-` zoom.
- The magnifier is `keys zoom`: `hl.config({ cursor = { zoom_factor = z } })` through
  `hyprctl eval`, ×1.25 a step, 1 to 10. It writes no file, so a config reload sets it back to 1.
- `Super+Space` opens the launcher in every style (owner, 2026-12-02), so no style takes it:
  layout moved to `Super+Shift+Space`. `Super` alone does nothing (owner, 2026-12-03: it opened
  the launcher by accident); accounts made before keep their tap bind until they remove it in
  DMS Settings → Keybinds. `ujust launcher` still switches that line where it exists.
- Show desktop (`Win+D`, `Super+M`, `⌘H`) is `keys desktop`: from a desktop with windows
  it goes to an empty one; pressed on an empty desktop it goes back (`workspace previous`).
- Hold-to-repeat keys (zoom, arrows, `⌘Z`, `⌫`) get DMS's `--flags e` (`repeating = true`).
  The presets file says `"repeat": true`.

**Use ⌘ in apps, like a Mac** (Mac keys only, off unless the person turns it on). Owner
rule (2026-11-30): never fight DMS. So these are ordinary keys, 117 of them, set like
every other one, with a description DMS shows ("⌘C → app (Ctrl+C)"). `CMD_OPS` in the
helper lists them:
- `⌘` + a letter (not H, M), digit or `[ ]` → `cmd-key KEY`, which looks at what has the
  keyboard: an app gets `Ctrl+key`; a terminal `Ctrl+Shift+key` (`⌘K` → `Ctrl+L`,
  `⌘1` → `Alt+1`, `⌘[ ]` → `Ctrl+Page Up/Down`, `⌘⌫` → `Ctrl+U`); a browser `⌘[ ⌘]` →
  `Alt+←/→`, `⌘Y` → `Ctrl+H`, and in the Chromium family `⌘Q` → `Ctrl+Shift+Q`.
- `⌘` + `, . / ; - = ↩` and `⌘⇧` + a letter (not Q) → `cmd-key send CTRL|CTRL_SHIFT KEY`.
- Text keys: `⌘←/→` Home/End, `⌘↑/↓` `Ctrl+Home/End`, `⌥←/→` `Ctrl+←/→`, with `⇧` to
  select, `⌥⌫` `Ctrl+⌫`, `⌘⌫` deletes to the line start, `⌘⇧[ ]` tabs, `⌥⌘I/J` dev tools.
- Oni Blue's keys that ⌘ takes move to `⌃⌘`: `⌃⌘V` clipboard, `⌃⌘A` quick settings,
  `⌃⌘N` notifications, `⌃⌘,` Settings, `⌃⌘P` display, `⌃⌘B` browser picker, `⌃⌘W`
  wallpaper, `⌃⌘C` color picker, `⌃⌘J` split, `⌃⌘⇧F` float. `⌘\`` switches apps.
  Desktops: `⌃←/→`, `⌃1–9`; `⌃⇧1–9` moves the window there.
- They are in `owned` like the others, so switching it off, another style or reset gives
  back exactly these, never a key the person changed.
- `cmd-key` is one `hyprctl eval` with `hl.dsp.send_shortcut({ mods, key })`. It names no
  window, so the key goes to whatever has the keyboard, a DMS panel too (a mapped layer
  with `keyboard_interactivity` 1 counts as an app). It must run outside the key's own
  bind: inside it, Hyprland sends the press and then clears the modifiers while the key
  is held, so held keys repeated without Ctrl. `send_shortcut` goes straight to the seat
  and never fires our own binds (so `⌃←` from `⌥←` is safe). Keys are lowercase: Hyprland
  resolves them on the unshifted level. `cmd-key` refuses any key or modifier not in its
  list, and Wisp ignores it. Add a terminal or browser class to its tables when one is missing.
- Not possible: `⌘`-click can't become `Ctrl`-click (a link in a new tab), so the tab
  says to middle-click. Non-US layouts: letters work; `, . / ; [ ]` are sent as US
  keysyms and may land on another key or none where the layout lacks them.
Until 2026-11-30 a Lua file of ours (`cmd-keys.lua`) bound these keys around DMS's
unbind lines; it was removed because DMS couldn't see or change them.

**Put ⌘ next to the space bar** (Mac keys only, off until picked). Adds or removes only
`altwin:swap_alt_win` in DMS's `keyboardOptions` (`dms ipc call settings set`), keeping
the person's other options. DMS Settings → Keyboard → XKB options shows it. `status`
reads it from DMS each time. Leaving Mac keys on Save turns it off, only if it was on.

**Saving many keys.** `dms keybinds` has no batch form (about 12 ms a call) and DMS
doesn't reload Hyprland, but Hyprland reloads on every change to a config file, so ~150
writes meant ~150 reloads. The helper pauses that first
(`hl.config({ misc = { disable_autoreload = true } })`), writes, then runs one `hyprctl
reload`, which puts the config's own value back. The app shows Save as busy meanwhile.

**Special keys for every style** (`/etc/skel/.config/hypr/dms/binds.lua`, new accounts):
the Copilot key (`Super+Shift+F23`), `XF86Search`, `XF86Calculator` (the launcher's `=`),
`XF86Explorer`/`XF86MyComputer` Files, `XF86Display` display mode, `XF86Tools` Settings,
`XF86LaunchA` overview, `XF86LaunchB` launcher, `XF86AudioStop`, and
`XF86KbdBrightnessUp/Down` (`keys kbd-light`: the `kbd_backlight` device from
`dms ipc call brightness list`, 25 a step). Not done: `XF86TouchpadToggle` (DMS has no
touchpad on/off setting) and an Alt+Tab switcher with pictures (DMS has none for
Hyprland; Alt+Tab cycles windows).

**First-login marker (for the installer's "Your style" screen).** The installer writes
`~/.local/state/oni-blue/presets-pending` into the new account (owned by the person),
one line of `name=value` words separated by spaces:

```
keys=mac gestures=mac scroll=mac cmdcopy=off
```

- `keys`, `gestures`, `scroll`: `windows`, `mac`, `gnome` or `default`. A missing word
  means `default`. The wizard no longer offers "Something else" (owner, 2026-12-04), so
  `keys` and `gestures` are always a style; `scroll=default` still comes from the touchpad
  switch turned off. Answers files without `from` (or with `default`) still write no marker.
- `cmdcopy`: `on` or `off` (only used with `keys=mac`).
- Unknown words are ignored. The file is read once (4 KB at most) and deleted before
  anything is applied, so it never runs twice. All `default` → nothing applied.
- The unit runs only under Hyprland, never for the login screen's user, never on the live USB
  (`ConditionPathExists=!/usr/libexec/oni-blue/oni-install`), and only while the marker
  exists. It waits for DMS (`dms ipc call settings get`, up to 90 s) and for the
  Gestures plugin, then runs `presets apply`. Nothing is ever applied at a later login.

**Check for newer presets** (privacy: a download, only on a click). `presets update`
fetches `https://raw.githubusercontent.com/Onitsoga-Labs/oni-blue/main/system_files/usr/share/oni-blue/presets/presets.json`
with curl (`--proto =https`, 20 s, 64 KB at most). Nothing about the person is sent.
The file must pass the same allowlist as the shipped one (`validate`: known style names,
key strings matching `KEY_RE`, action names from `ACTIONS`, gesture values from
`GESTURES`, booleans for scrolling; nothing else). It is saved to
`~/.local/share/oni-blue/presets/presets.json` and used only while its `version` is
higher than the shipped one. **When you change the shipped presets, raise `version`.**

**Everything at once** (owner, 2026-12-04). The first card has three tiles, Windows, Mac
and GNOME (no Default: the per-part pickers have none either). A tile is `pick("all", id)`:
the same draft as picking that style in Keys, Gestures (only while the Gestures plugin is
on) and Scrolling, saved by the same `presets apply`. It shows picked only when every part
is that style (`allOf`); a mix, or an older account still on `default`, shows none picked.
Nothing is rewritten for such an account: `default` stays valid in the helper and its state,
and "Back to Oni Blue's defaults" (`presets reset`) still sets it. Both leave gestures out
while the Gestures plugin is off (until 2026-12-09 `presets reset` failed then).

**Nothing applies until Save** (owner, 2026-11-30). A tile, the ⌘ switches or "Back to
Oni Blue's defaults" only changes a draft in the tab, which the lists show as a preview.
The bar at the bottom (DMS's own "Unsaved changes", "Save" and "Cancel") runs one
`presets apply` with every part that changed, under `setsid -f -w`: leaving the tab or
closing the dash mid-save doesn't stop it halfway (Hyprland's autoreload would stay
paused), and the open tab still gets its answer. Defaults set every part again (gestures
only while the Gestures plugin is on). Cancel, or
leaving the tab, drops the draft. "Check for newer presets" only downloads.

**Never fight DMS** (owner, 2026-11-30). Every change goes in through DMS (`dms keybinds`,
DMS's settings IPC, `PluginService.savePluginData` in our Gestures plugin) and shows in DMS
Settings. Nothing of ours runs at login or reload over a DMS setting. The only runtime Lua
is `gestures.lua`, which reads our Gestures plugin's choices (DMS has no gesture setting).

**Translations.** The tab's words are in `oniPresets/translations/<lang>.json` (DMS's
plugin format, `{"English": {"English": "translation"}}`), looked up with
`I18n.trFor("oniPresets", …)`, which falls back to DMS's own `I18n.tr`. Words DMS already
has (Default, Settings, Lock…) aren't repeated. The build checks every language has the
same keys as `de.json`. The `.desktop` file has `Name[xx]` lines. Right-to-left languages
mirror the tab (`LayoutMirroring`, `I18n.isRtl`).

**Icons.** Phosphor Duotone (`/usr/share/fonts/phosphor/Phosphor-Duotone.ttf`) in soft
circles, as in the installer: each glyph is a fill (20%) plus an outline code point. If
the font is missing, DMS's Material icons stand in.

**Tests.**
- Offline, no VM: `bash scripts/test-presets/run.sh` (fake `dms`, `hyprctl`, `curl` in
  `scripts/test-presets/bin/`). With DMS's real keybind writer, in the image:
  `podman run --rm --network=none --user 1000:1000 -e HOME=/tmp -v $PWD:/repo:ro,Z localhost/oni-blue-dx:dev env REAL_DMS=/usr/bin/dms bash /repo/scripts/test-presets/run.sh`.
- In the test VM: `scripts/vm-checks/run.sh presets` (`check-presets.sh`): keys, the
  person's key left alone, each style's new keys, the magnifier and show desktop, the
  ⌘ keys as DMS keybinds (with repeat), ⌘V and ⌘⌫ in a GTK app, ⌘V in Ghostty, the ⌘
  swap through DMS's keyboardOptions, gestures, scrolling, reset.
  It puts the account back at the end.
- Pictures: `docs/design/presets/mock/render.sh [default mac draft mixed de ar]` (`draft`
  shows the Save bar).

**When DMS or Hyprland update, check:**
- `dms keybinds` still takes `set|remove|reset hyprland KEY ACTION --desc` and still
  converts the actions in `ACTIONS` (run the test with `REAL_DMS`).
- DMS's binds-user.lua header still says it keeps only `hl.bind`/`hl.unbind` lines.
- `hl.dsp.send_shortcut`, `hl.get_active_window().class`, `hl.get_layers()`
  (`keyboard_interactivity`, `mapped`), `hl.get_active_workspace().windows`,
  `hl.get_config`/`hl.config` (`cursor.zoom_factor`, `misc.disable_autoreload`),
  `hl.dsp.window.cycle_next` (`/usr/share/hypr/stubs/hl.meta.lua`) and `hyprctl eval`,
  which `cmd-key`, `keys` and the helper use.
- `dms keybinds set --flags e` still writes `repeating = true`; DMS's `keyboardOptions`
  setting and `brightness list|increment|decrement` IPC.
- DMS's settings keys `touchpadNaturalScroll` and `mouseNaturalScroll`
  (`Common/settings/SettingsSpec.js`).

## Translations

Owner rule (2026-11-30, `.claude/rules/i18n.md`): everything we make speaks every
language DMS ships, in the same change. English is the source. A string missing in a
language shows the English one, never a blank or a key.

The languages are `LANGS` in `scripts/check-translations.py`: the 23 that DMS 2.2.1 has
in `translations/poexports/` (ar, bg, de, eo, es, fa, fr, he, hu, id, it, ja, ko, nl, pl,
pt, ru, sv, tr, uk, vi, zh_CN, zh_TW; Indonesian came with DMS 2.2). The person's language comes from DMS's Language
setting, then the system locale. A file is found as `zh_TW`, then `zh-TW`, then `zh`.

### DMS plugins

- Words: `<plugin>/translations/<lang>.json`, in DMS's format, with the English string as
  its own context: `{"Copy as": {"Copy as": "Kopieren als"}}`. DMS's `PluginService`
  loads the file for the person's language by itself.
- Code: `function t(s) { return I18n.trFor("<id>", s); }` on the root item, and
  `root.t("...")` (or `win.t`, `panel.t`) everywhere else in that file. A file without
  that function calls `I18n.trFor("<id>", "...")`. Both update when the language changes.
- One whole sentence per string, with `%1` and `.arg()`. Never glue pieces together.
- Counts: one key for 1 and one for the rest (`"%1 web app"`, `"%1 web apps"`). Languages
  with more plural forms use a wording that fits any number.
- Words from data (emoji categories in `emoji.js`, title bar button names from
  `hyprbars-toggle`) go through `t(name)`. The check can't see those, so add their keys
  by hand.
- `trFor` falls back to DMS's own words. We still keep every string as our key, so the
  check needs no DMS: `--dms` copies DMS's translation in (below).
- Right to left (ar, fa, he): `LayoutMirroring.enabled: I18n.isRtl` and
  `LayoutMirroring.childrenInherit: true` on the root item, or on the first `Item` inside
  a `PanelWindow`. Don't mirror what shows a real left and right: the Buttons card in
  Title bars turns it off.
- Times: `I18n.duration(seconds)` (DMS's words for hours and minutes),
  `I18n.locale().toString(date, "ddd d MMM")`.
- Stays as it is: plugin.json `name` and `description` (DMS 2.1.2 shows them untranslated
  in Settings → Plugins; only `dash.title`, dash options and card titles go through
  `trFor` in `Modules/DDash/DashRegistry.qml`, so `dash.title` is a key). Key names on
  Wisp's keycaps (Super, Ctrl, Enter). CSS color names in the color picker (you type them).
- Emoji names: from CLDR's short names (`type="tts"`) in the person's language, when
  `cldr-emoji-annotation` has a file for it (`addAnnotations` in `oniEmoji/emoji.js`).
- Not yet: Wisp shows each shortcut's description from the binds file. Those are English.

### .desktop files

`Name[xx]=`, `GenericName[xx]=`, `Comment[xx]=` and `Keywords[xx]=` go right under the
English line, in `LANGS` order. The codes are DMS's: `pt`, `zh_CN`, `zh_TW`. Keywords are
the search words people type in that language, plus product words as they are,
and end with `;`.

### Scheduled Tasks

Owner (2026-12-14): "a cron job tool... to manage custom cron jobs, like starting up with
the system and on a timely basis... if it can read other cron jobs and manage other cron
jobs in a nice, user-friendly way, that's even better... full power to the user is best."

Fedora's atomic desktops ship no cron (no `cronie`, no `crontab`): systemd timers do that
job, so the app works with those. Our own Quickshell app, like System Packages:
`/usr/libexec/oni-blue/tasks-app` opens one window (`tasks-app/shell.qml`), and
`/usr/libexec/oni-blue/oni-tasks` does the work.

- **A task** is a script plus a systemd service, and a timer when it runs on a schedule:
  - as you: `~/.config/oni-tasks/<id>.{json,sh}` and `~/.config/systemd/user/oni-task-<id>.*`;
  - as the administrator: `/etc/oni-tasks/<id>.{json,sh}` and
    `/etc/systemd/system/oni-task-<id>.*`. The window runs `pkexec oni-tasks save|delete`
    (DMS's password prompt), and the helper refuses a system task unless it's root.
  The `.json` keeps the name and the "when" as picked; the units are written from it, so
  edit tasks in the window. The script runs with `bash -l` (your PATH, Homebrew too).
- **When:** "When I log in" is `WantedBy=graphical-session.target` (it can open windows
  and send notifications). "When the computer starts" is `default.target` as you, after
  `loginctl enable-linger` (your user services then start at boot), or `multi-user.target`
  after `network-online.target` as root. "Every…" is `OnActiveSec` + `OnUnitActiveSec`;
  every day or week and Custom are `OnCalendar` with `Persistent=true` (a missed run
  happens at the next start). Custom is checked with `systemd-analyze calendar`.
- **All timers** lists every timer, yours and the system's (`systemctl list-timers -o
  json`, then `systemctl show` per batch), with who made it (yours in `~/.config`, an
  administrator's in `/etc`, ONI BLUE's `oni-*`, the rest the system's) and its rules in
  words (`schedule()` turns them into data; the window says them in the person's language).
  Run now starts the timer's service; the switch is `enable|disable --now` (a system one
  asks for the password through polkit); Log is the last 40 lines of its journal.
- No cron: tasks a person adds with `cronie` (layered) aren't listed. Add it here if
  someone asks.
- Checks: `oni-tasks --self-test` (the build runs it): schedules, calendar words, bad input.
  Tested 2026-12-14 on the owner's PC: the list (24 timers), save, Run now, log, change from a
  schedule to login, delete, and the window in English. Not yet: an administrator task end
  to end, a task at boot with linger.
- Look at it without the desktop: `QT_QPA_PLATFORM=offscreen ONI_TASKS_VIEW=all|mine
  ONI_TASKS_NEW=1 ONI_TASKS_SHOT=/tmp/x.png qs -p /usr/share/oni-blue/tasks-app/shell.qml`.

### Our apps

Our Quickshell apps (Wallpapers, Security, AI Tools, System Packages, Scheduled Tasks, Browser picker, the start-up screen) run
outside DMS, so `I18n` isn't there. They share one helper in `/usr/share/oni-blue/i18n/`.

- Words: `<app>/translations/<lang>.json` next to the app's `shell.qml`, in DMS's format.
- QML: the app folder links `OniI18n.qml -> ../i18n/OniI18n.qml` (Quickshell only loads
  QML from the program's own folder, like `OniMark.qml`). Then `OniI18n { id: i18n }` and
  `i18n.tr("...")`, with `.arg()` for `%1`. It reads `./translations` and follows DMS's
  Language setting live (`~/.local/state/dms/session.json`, key `locale`), then `LC_ALL`,
  `LC_MESSAGES`, `LANG`.
- Right to left: `LayoutMirroring.enabled: i18n.rtl` and `childrenInherit: true` on the
  first `Item` in each window. Flip arrows and left/right keys where they mean a direction.
- Python helpers (`wallpapers`, `browser-picker`, `pdf-viewer`):
  `sys.path.insert(0, "/usr/share/oni-blue/i18n"); from oni_i18n import load_tr`, then
  `tr = load_tr("<app>/translations")` (no folder: the shared one) and `tr("%1 left", n)`.
  Keep an `except ImportError` that returns the English, so the offline tests run on a host.
  `is_rtl()` tells GTK apps to mirror (`Gtk.Widget.set_default_direction`).
- Shell helpers: `/usr/share/oni-blue/i18n/oni-tr [--dir FOLDER] "Text with %1" "$x"`
  prints the translation. Notifications, zenity text and notification buttons go through it.
  Without `--dir` it uses `/usr/share/oni-blue/i18n/translations` (notices from
  `apps-status`, `disk-watch`, `oom-notice`, `ups-check`, `wait-online`, and the
  PDF Viewer). `oom-notice` borrows DMS's "System Monitor" words for its button. The browser helpers use the Browser picker's folder.
  `camera-black` names the black picture with `"Camera off"` from the Privacy controls
  plugin's folder; the check can't see that key there, so it's kept by hand.
- Never translate what a window or script parses: JSON keys and values, status words, the
  Wallpapers window title
  (`raise_window()` finds it by name). Terminal output, logs and `--help` stay English.
- Keys are the literal first argument of `i18n.tr(`, `tr(` or `oni-tr`, so a script can find
  them. Counts: a key for 1 and a key for the rest, as in the plugins.
- Look at it without a VM: run the app's `shell.qml` offscreen in the image with
  `LANG=de_DE.UTF-8` or `ar_EG.UTF-8` (each app's section says how to grab a picture).

### The installer wizard

The wizard (`installer/files/usr/share/oni-blue/installer/shell.qml`) uses the same
helper: `OniI18n.qml -> ../i18n/OniI18n.qml` (the OS image has the target; the link
dangles in the repo, so the check skips it) and `installer/translations/<lang>.json`.

- It starts on the live system's language (`LC_ALL`, `LANG`), else English. The one language
  button, centered on the welcome screen (globe, the language's own name; owner,
  2026-12-02: one button, not two), opens a list of all 23,
  each in its own words, English first (`root.langs`). A pick switches the whole wizard
  at once (`setLang`: it sets the helper's `dmsLocale`).
- The list opens by itself once, on the welcome screen, with the detected language picked
  and focused: Enter or a click keeps it (owner, 2026-12-01). A click outside closes it and
  still reaches the button under it. Not with test answers (`root.auto`). The guide does the
  same on its first load (`S.langAsked` in `guide.js`).
- The language becomes the system's (owner, 2026-12-01: one language menu, not two).
  The pick goes to `account.json` as `"lang"` (a DMS translation name: `de`, `zh_CN`), and
  `finish` maps it, with the keyboard for the region, to a locale in `/etc/locale.conf`
  (`de` → `de_DE`, `de` + `ch` → `de_CH`, `pt` → `pt_BR` unless the keyboard is `pt`,
  `en` + `gb` → `en_GB`). The image has every glibc locale (glibc-all-langpacks); a
  locale the target lacks falls back to `en_US`. DMS's own Language setting stays empty,
  so DMS follows the system. When DMS adds a language, add it to `root.langs`, `LANGS`
  and the locale map in `oni-install` too (`scripts/test-autoinstall/run.sh` tests it).
- The welcome screen holds language, keyboard and time zone, each labeled with what it
  sets (owner, 2026-12-03): the language is the installer's and the installed system's,
  the keyboard is how the person's keys type, the time zone sets the clock. The time
  zone list (`tzDrop`) drops down from its button there (it was on Account).
- The keyboard is a menu on the welcome screen, under the language, next to a field to
  try it. Until the person picks
  a layout, a language change also picks its layout (`langKeymap`: `de` → `de`, `sv` →
  `se`, `pt` → `br`, `ja` → `jp`…); after a pick (`kbPicked`), the language leaves it.
- Right to left (ar, fa, he): `LayoutMirroring` on the header, pages, footer and the two
  drop-down lists. `Title` and `Label` put their icon on the right, the switch's knob
  starts on the right, and `root.flip()` turns the Next and Back arrows.
- Pages are laid out on a stage 1040 wide and 700 to 820 tall. With room to spare (a big
  screen at scale 1) the stage grows up to 1.4 times (`root.zoom`, owner 2026-12-03: easier
  to see and hit); the header and footer keep their size. The time zone, language and
  keyboard lists grow with it (`scale: root.zoom` from their top left corner, so their
  placing multiplies the button's height and their own size by it).
- A page that doesn't fit (a long language on a small screen) is laid out at the height
  it needs and scaled down to fit (`Page.fit`), so nothing runs into the buttons.
- Words the backend prints stay English in `oni-install` (the wizard parses them).
  `root.said()` translates them on screen: lines with names in them by pattern (its
  `known` list), fixed lines through `i18n.tr(line)`. The check can't see the fixed
  lines, so their keys are added by hand: `DETAIL` and `ERROR` lines without a variable,
  the disk kinds from `oni-install disks` (Drive, Hard drive, NVMe drive, Virtual
  disk), the wallpaper style names (`STYLES` in `installer/build.sh`) . Change one of those and add the new English as a key in every file; a
  missing key shows the English. Command names, paths and log lines stay as they came.
- Not translated: keyboard layout names (each in its own language already), time zone
  ids and region headings from the system's list, and product names.
- Look at it: `scripts/test-autoinstall/run.sh` mounts the translations and the helper
  into the installer image. For pictures, see Installer ISO → "Test the wizard's look";
  call `root.setLang("de")` before the grab.

### Wording notes

- German uses "Sie", the form DMS's own German uses, everywhere (apps, plugins, the
  installer and the guide; owner, 2026-12-01).
- DMS's Polish says "Akta" for Files; "Pliki" is the usual word. Not reported upstream
  yet (owner, 2026-12-01). Our own Polish says "Pliki".
- No native speaker has checked the translations yet (owner: not needed for now).

### Add or change a string

1. Write the English in the code inside `t("...")`.
2. Add it to every `<lang>.json` in that folder, translated.
   `python3 scripts/check-translations.py --dms output/dms-src/quickshell` first adds DMS's own words
   for strings DMS translates into every language (DMS's source: `oni-update-dms`, or on
   a running desktop the folder named in `$XDG_RUNTIME_DIR/dms.path`). Translate the rest.
3. Run `python3 scripts/check-translations.py`. It must say OK.

To drop a string, delete its key from every file. The check doesn't flag unused keys.

### Add or drop a language

When DMS adds or drops one (`oni-update-dms`): change `LANGS` in the check, add or delete
`<lang>.json` in every `translations/` folder, and add or delete the `[lang]` lines in
every `.desktop` file. Run the check.

### The check

`scripts/check-translations.py` runs before every build (`scripts/build.sh`) and in CI
next to `check-credits.sh`. It reads the repo. It can't run inside the image build,
because that build only sees `build_files/`. It fails when:

- a `translations/` folder under `system_files/` or `installer/files/` lacks a language
  file, a file isn't valid JSON in DMS's format, a translation is empty, or two
  languages have different keys;
- a `t("...")`, `i18n.tr("...")`, `words.tr("...")` (`OniWindowButtons.qml`) or
  `trFor("<id>", "...")` string in the `.qml` and `.js` files next to that folder is not a
  key (`<id>` is plugin.json's `id`, or the folder's name);
- a translation drops or adds a `%1`, `%2`... (the app would show the bare number, or
  lose the name it fills in);
- a term sits under a context other than itself (our apps look a word up as
  `data[term][term]`, so it would never be found);
- a string the code translates from a data file at run time isn't a key: `DATA_TERMS`
  lists them (today the installer's account pictures, every `name` in
  `branding/avatars/avatars.json`). New pictures need their names in all languages;
  add any other such data file to `DATA_TERMS`;
- a `.desktop` file we ship lacks `Name` or `Comment`, or any of its `Name`,
  `GenericName`, `Comment` or `Keywords` lacks a language.

## Title bars (hyprbars)

- **Apps' own title bars follow** (owner, 2026-12-02). GTK 3/4, libadwaita (Flatpaks
  through the settings portal), Firefox and Chromium browsers read GNOME's
  `org.gnome.desktop.wm.preferences button-layout`; Qt and KDE apps ask Hyprland for a
  bar and get ours. `hyprbars-toggle` sets `button-layout` from the buttons (only close
  and maximize exist there, always on the right) after every button change, and resets
  it when it matches the system default (`appmenu:maximize,close` in
  `90_oni-blue.gschema.override`). Test: S15 in `scripts/test-titlebars/run.sh`.
- **Buttons always on the right** (owner, 2026-12-03: "It doesn't seem to be
  consistent, and we can't really control that."). No left option anywhere: not in
  Title bars, Your Style or `hyprbars-toggle` (no `side` command, no `side` in its
  JSON). `general.lua` always sets `bar_buttons_alignment = "right"` and ignores an old
  `side=left` line in a user's `hyprbars-style.txt`; nothing rewrites that file for it.
- **The way in** (owner, 2026-11-30): the per-app panel is the `titleBars` plugin's dash
  tab. `Super+Shift+T` (skel `binds.lua`) and the launcher entry **Title bars**
  (`com.onitsoga.OniBlue.TitleBars.desktop`, for older accounts too) both run
  `dms ipc call dash toggle plugin_titleBars`; DMS 2.0 names a plugin's dash tab
  `plugin_<id>`. The guide's Title bars slide teaches exactly that: open it, pick, open
  the app again. If the plugin's id or DMS's naming changes, change all three.

- Built from `hyprland-plugins` for the exact Hyprland version in the image, in a
  throwaway stage: `build_files/build-hyprbars.sh`. A plugin loads only in the Hyprland
  version it was built for; the build checks `hyprbars.built-for`.
- **Pinned** (owner, 2026-12-02: "Always pin Hyprland and the title bar stuff. But we
  should always be reminded to update and check if the new stuff works."). One file,
  `build_files/hyprland-pins.sh`, sourced by `build.sh` and `build-hyprbars.sh`:
  - `HYPR_RPMS`: exact name-version-release of `hyprland` and the libraries it's built
    with (`aquamarine`, `hyprutils`, `hyprlang`, `hyprgraphics`, `hyprcursor`,
    `hyprwire`). The image installs these; the builder installs them plus each `-devel`
    at the same version, so the plugin compiles against exactly what ships. Both check
    `rpm -q` afterwards. `hyprland` is no longer in `packages.txt`.
  - `HYPR_PLUGINS_TAG` and `HYPR_PLUGINS_COMMIT`: the builder fetches that commit (not
    the tag) and fails unless `git rev-parse HEAD` equals it, and fails if the tag isn't
    `v<major>.<minor>.0` of the pinned Hyprland.
  - **The COPR prunes old builds** (nett00n/hyprland has `auto_prune` on; on 2026-12-02
    it still held 0.56.2 to 0.57.2-4). When a pin is gone, the build stops with
    `FAIL: COPR nett00n/hyprland no longer offers …`: move the pins (below). There is no
    other source for Hyprland on Fedora, so it can't fall back.
  - Other COPR packages (`xdg-desktop-portal-hyprland`, `hyprland-guiutils`,
    `hyprpicker`, `uwsm`) are not pinned; they follow the pinned libraries. The COPR's
    `hyprland-plugins` package isn't installed (2026-12-02): it held only hyprfocus,
    which nothing loads, and it's built for its own Hyprland, so it could break the pins.
  - **The reminder:** `.github/workflows/hyprland-pins.yml` runs every Monday (and by
    hand). It asks the COPR for the newest of each pinned package and `git ls-remote`
    for the newest `hyprland-plugins` tag. If anything is newer, it opens one issue
    "Update Hyprland/title bars to …" with the table and the checklist below, or retitles
    the open one (never a second issue). It also warns when the COPR dropped a pin or a
    pinned tag moved. Rights: `contents: read`, `issues: write`. Renovate doesn't track
    these pins: the seven packages and the plugins commit must move together, and every
    move needs the compile test and a VM check, not an automatic PR.
- Four Oni Blue patches, each guarded by `grep -q` lines, so a changed upstream file stops
  the build instead of building something wrong:
  1. **Auto bars:** no bar on windows that draw their own: xdg-decoration's request,
     then KDE server-decoration's, then for X11 `_MOTIF_WM_HINTS` (read on Hyprland's
     own XWM connection). A window that asked for neither gets no bar.
  2. **Button feedback:** action on release, only if still on the button
     (`m_iOniPressed`, `oniButtonAt`), and a redraw on every hover change.
  3. **Big thin glyphs, centered:** the glyph font is `Phosphor-Thin` (installed by
     `build-packages.sh`, sha256-checked; the title font is the fallback), drawn at 0.95 of the
     button instead of 0.62. Hyprland centers a text's line box, not the glyph, so
     `oniInkOffset` measures the glyph once with the same Pango layout and moves it.
     Links `pangocairo`.
  4. **Bare glyphs that change color** (owner, 2026-12-01): no button shape is drawn.
     Each button keeps three textures of its glyph: `fg_color` at rest (DMS's text
     color), `bg_color` under the cursor (the button's DMS color), and that color at 72%
     while held (`oniTexHover`, `oniTexPress`). Unfocused windows draw the glyph at 55%.
     `inactive_button_color` is no longer set (it only colored the shape).
- Button glyphs and colors: `_hb_style` in `general.lua`. Glyphs are Phosphor code
  points written as UTF-8 bytes (x U+E4F6, square U+E45E, browsers U+E0F6, corners-out
  U+E1D0); look a new one up in Phosphor's thin `style.css`, not in Inter. The DMS
  Title bars tab's preview (`glyphOf`, `buttonColor`) uses the same glyphs and colors. The saved
  `~/.config/hypr/hyprbars-buttons.txt` only picks actions; the style comes from us.
- Default buttons, right to left: close, maximize, float (owner, 2026-12-01). Float
  toggles floating and centers the window (`hl.dsp.window.center()`), so it never lands
  under the DMS bar, out of reach (why it was left out from 2026-11-29). They're
  the `_hb_add` lines in `general.lua` and the defaults in `/usr/bin/hyprbars-toggle`;
  keep the two the same. A user's own `hyprbars-buttons.txt` wins over both. It lists
  actions from the outer edge in (close first = close in the corner).
- Colors come from DMS's theme, like GTK apps' own header bars: `general.lua` reads
  (never writes) `~/.cache/dms/dms-colors.json`, the whole palette DMS writes about
  40 ms before `~/.config/hypr/dms/colors.lua`. Hyprland reloads on colors.lua, so the
  JSON is fresh by then. It takes the current `"mode"`'s block under `"colors"`:
  - the bar is `surface_container`, the title `on_surface`;
  - close is `error`, maximize `primary`, fullscreen `tertiary`, each glyph its
    `on_` color; unfocused windows' buttons are `outline`.
  - Contrast is checked (WCAG): text and glyphs need 4.5:1, a button against the bar
    3:1. If a pair falls short, night `0a1020` or cream `f3ece0` is used, whichever
    reads better.
  - Older DMS without the JSON: colors.lua's border colors (`active_border`,
    `inactive_border`, `border_locked_active`, `aurora.color2`). Neither file yet (a
    new account's first seconds): our fixed colors.
  - **When DMS updates,** check `dms-colors.json` still has `mode` and
    `colors.dark/light` with those names. If a name changes, the reader falls back to
    our colors: nothing breaks, the bar just stops following the theme.
- DMS's own windows (`dev.duxlabs.*`, `com.danklinux.*`) get no bar: they draw their
  own header. When DMS Settings → Theme → Title bars (`floatingWindowTitleBars`) is
  off, DMS leaves its windows to the compositor, so `general.lua` adds a rule that
  gives the shell's windows our bar (read from `settings.json` at each reload).
- **Who gets a bar (ONI-163).** `general.lua` makes every `hyprbars:no_bar` rule in ONE
  `hyprctl eval`, in this order (Hyprland applies rules in order; a later one wins):
  1. `hyprbars-style.txt` `all=1` ("On for all"): a catch-all bar.
  2. Our defaults, `/usr/share/oni-blue/hypr/hyprbars-defaults.txt`: class regex, bar or
     nobar, optional title regex. DMS windows, Wallpapers and Firewall none (they draw their own buttons); Ghostty a bar. A class with a title line there (org.quickshell) is listed per title in the tab.
  3. The `floatingWindowTitleBars` rule above.
  4. The user's `hyprbars-user.txt`: `class<TAB>bar|nobar`, then lines with a third
     column (an exact title). Old two-column files work unchanged.
  Separate `exec_cmd`s run in parallel, so before ONI-163 the order (and who won) was a
  race. `hyprbars-toggle` (the tab's backend; `json` gives the state) writes the files and
  runs `hyprctl reload`, so a change works at once and matches a fresh login.
  - **One screen:** the tab is the only place to set title bars by hand. With no
    arguments, `hyprbars-toggle` opens it. Its old Zenity screens were removed (owner,
    2026-11-30), and a `build.sh` check fails if Zenity comes back in it.
  - Names become regexes with only regex characters escaped: RE2 refuses escapes like
    `\_`, and UTF-8 titles must stay as they are (`_hb_exact`).
  - Hyprland's Lua is 5.5: a `for` loop variable can't be reassigned.
  - A same-name `hl.window_rule` updates the old rule in place and keeps its position;
    `hyprctl reload` clears all rules first. Hyprland 0.57.2 source:
    `src/config/lua/bindings/LuaBindingsConfigRules.cpp`, `src/desktop/rule/`.
  - **Test without a VM:** `scripts/test-titlebars/run.sh` (14 scenarios on fake homes:
    the real `hyprbars-toggle`, then `general.lua` in Lua 5.5 with a stub `hl`; must say
    `failed 0`). Renders of the tab: `docs/design/titlebars/mock/render.sh`
    (real DMS widgets on a headless mutter's Xwayland). In a VM:
    `output/vmshare/check-titlebars.sh`.
  - **When DMS updates:** the tab uses `DashTabComponent`, `DButtonGroup`, `DButton`,
    `DActionButton`, `Paths.getAppIcon` / `getAppName`-style lookups and
    `dms ipc call dash open plugin_titleBars` (the launcher entry). Check they still exist.
- **A window that goes away without closing** (2026-12-22). Closing Nubo Bot crashed Hyprland:
  when an app quits, its `xdg_toplevel` can be freed before its surface, and Hyprland still
  draws the window once more for the closing animation. Patch 1 walked
  `xdgDecoration->m_decorations`, whose keys are raw `wl_resource*`, and read one that was
  freed. Now it finds the toplevel from the live list (`xdgShell->m_toplevels`) and only
  compares pointers; with no toplevel left it keeps the last answer. **Never read through a
  key of that map.** `scripts/vm-checks/run.sh titlebar-close` closes 25 windows in that order.
- **Updating the pins** (when the reminder issue opens, or a build says a pin is gone):
  1. Newest versions: the issue's table, or in `fedora:45` with the COPR enabled,
     `dnf5 repoquery --latest-limit=1 hyprland aquamarine hyprutils hyprlang hyprgraphics hyprcursor hyprwire`.
     Take all of them from the same moment (one COPR rebuild moves several).
  2. Plugins: `git ls-remote --tags https://github.com/hyprwm/hyprland-plugins`. The tag
     is `v<major>.<minor>.0` of the new Hyprland; the commit is its `^{}` line. No tag
     yet for a new minor: wait, or stay on the old Hyprland.
  3. Change `build_files/hyprland-pins.sh`, then compile-test the patches alone:

     ```bash
     podman run --rm -v ./build_files:/ctx:ro,z registry.fedoraproject.org/fedora:45 bash /ctx/build-hyprbars.sh
     ```

     Look for `Built target hyprbars`. hyprgrass: take the commit for the new Hyprland
     from the `commit_pins` in its `hyprpm.toml` (`HYPRGRASS_COMMIT`, `HYPRGRASS_FOR`), and
     run `build-hyprgrass.sh` after `build-hyprbars.sh` in the same container. If a guard fails, read the new `barDeco.cpp` and
     move the patch to the matching code (skill `oni-update-hyprbars`).
  4. `scripts/test-titlebars/run.sh` (`failed 0`), a full build, then the VM checks in
     the skill. Close the issue.

## Window glass: DMS's (handed over 2026-11-29)

Owner rule (2026-11-29): DMS controls window opacity and blur. Oni Blue sets none of it,
so DMS's settings always work. Where each part lives now:

- **Window opacity:** DMS Settings → Hyprland → Window opacity (`hyprlandWindowOpacity`,
  DMS's default 100 = solid; new accounts start at 87, the owner's pick of 2026-11-30, in
  `/etc/skel/.config/dms/settings.json`, and the bar button remembers 87 in
  `plugin_settings.json`). DMS writes `active_opacity` and `inactive_opacity` into
  `~/.config/hypr/dms/layout.lua`, which loads after our files. At 100 it writes nothing,
  so any opacity we set would win. That's why we set none.
- **Blur:** DMS Settings → Theme → Surfaces → Background blur (`blurEnabled`,
  `blurStrength`). DMS writes `decoration.blur` size and passes in the same file, only
  when they differ from Hyprland's defaults (8 and 1). Same reason: we set no blur.
- **The Window transparency tile and bar button** (`windowTransparency` plugin; right-click
  opens the setting) set DMS's own key, nothing else:
  see-through → 100 (remembering the old value in its plugin data), solid → that value
  (85 the first time). `SettingsData.set` saves it and DMS rewrites `layout.lua`.
- **Our Quickshell surfaces** (Wisp, color picker) look like DMS's popups:
  panel alpha = DMS's popup transparency (`popupTransparency`, Theme → Surfaces), blur only
  when DMS's Background blur is on. The browser picker and the launcher match the windows
  instead: alpha = Window opacity (`hyprlandWindowOpacity` / 100, 100 = solid; owner
  2026-12-14, "it should always just match"), blur the same way. The plugins use DMS's `WindowBlur`; the picker reads
  `~/.config/dms/settings.json` (read only) and sets `BackgroundEffect.blurRegion`. Both
  are the ext-background-effect request DMS's own popups make. No layer rule blurs them.
- **Our app windows** (Wallpapers, Security, AI Tools, System Packages, Scheduled Tasks)
  take DMS's Window opacity like any window. Each needs its own app id, the first line of
  its `shell.qml`: `//@ pragma AppId com.onitsoga.OniBlue.<App>`. Without it, Quickshell
  0.3 gives every window DMS's own id, `dev.duxlabs.shell`, and DMS's `windowrules.lua`
  makes that class `opaque` (for its Settings windows), so they stayed solid (found
  2026-12-14). Our no-title-bar lines (`hyprbars-defaults.txt`) and the launchers' "already open" lookups match that id.
  The build checks the pragma. A new app gets one too.
- **Resize on any edge** is DMS's too (`hyprlandResizeOnBorder`, `hyprlandBorderGrabArea`,
  seeded once in `/etc/skel`): DMS's `layout.lua` always writes `resize_on_border`, so ours
  in `general.lua` never took effect.
- Build checks: `general.lua` has no opacity or blur, `rules.lua` has no opacity, opaque or
  blur rule (Rofi's dialog layer and `oni-games` excepted), the plugin never runs `hyprctl`.
- One exception (2026-12-03): games from Steam are always solid (`oni-games`, see "Steam:
  Big Picture full screen"). A see-through game is never wanted, and games are full screen,
  where DMS's opacity doesn't apply anyway; this covers windowed games.
- Still ours, on purpose: Rofi's layer blur (the quit dialog, not a window), Ghostty's
  `background-blur = true` and Dux Files' own blur (each app's own setting, seeded once),
  and the GTK fix below.
- **Ghostty's comet cursor trail has a cost** (measured 2026-12-14, Radeon 780M, one
  3840x1600 screen at 85 Hz). Any `custom-shader` makes the focused Ghostty redraw at the
  screen's refresh rate the whole time (`custom-shader-animation = true`, Ghostty's
  default; `false` freezes the trail mid-move, so there is no "only while it moves"). Idle
  and focused it used about 80 ms of CPU a second (40 without the trail, the blink), and
  while a desktop slid into view the GPU clocked up from 800 to 1115 MHz: the slide
  jittered on a desktop holding only a terminal. Without the trail: 10 ms, 800 MHz,
  smooth. Blur, opacity and the title bar made no difference. The owner kept the trail on
  by default. To turn it off: `#` before `custom-shader` in `~/.config/ghostty/config`,
  then Ctrl+Shift+, in Ghostty.

### Frosted glass we used to set (to bring it back)

Removed 2026-11-29 because DMS's Window opacity couldn't override it. The last commit
with it is `1c38205`. To bring the look back, prefer DMS's own settings (Window opacity
75, Background blur on, popup transparency about 72) over restoring this code.

- `general.lua`, `hl.config({ decoration = { ... } })`:
  `active_opacity = 0.75`, `inactive_opacity = 0.70`, `fullscreen_opacity = 1.0`, and
  `blur = { enabled = true, size = 10, passes = 3, new_optimizations = false, xray = false,
  ignore_opacity = true, popups = true, noise = 0.02, contrast = 0.9, brightness = 0.95,
  vibrancy = 0.2, vibrancy_darkness = 0.3 }`. Also `general.resize_on_border = true`,
  `extend_border_grab_area = 24` (now DMS settings).
- `rules.lua`: DMS windows `opacity = "1.0 override 1.0 override"` (class
  `shell_app_class`); menus `opaque = true` (classes `popover|popup|dropdown-menu`, title
  `Context Menu`); layer `blur = true` for `oni-browser-picker` (`ignore_alpha = 0.3`),
  `oni-wisp` and `oni-color-picker` (`ignore_alpha = 0.5`); and the `session-solid-windows`
  rule (all non-DMS windows `opacity = "1.0 override 1.0 override"`, `no_blur = true`),
  switched on by `$XDG_RUNTIME_DIR/window-opacity-mode` = `solid`.
- `/usr/bin/toggle-window-opacity` wrote that stamp and ran
  `hyprctl eval "session_solid_windows:set_enabled(true|false)"`; the old plugin (1.1.0)
  ran it at start and on click, and kept `mode` (`frosted` / `solid`) in plugin data.
- The browser picker had its own Glass slider (`glass`, 40-100, default 72) in its
  settings, used as the panel's alpha.
- Why it fought DMS: at DMS's 100% DMS writes no opacity, so our 0.75 stayed; and the
  solid rule's `override` beat any DMS value.

### GTK apps and blur

- GTK 4.24 asks Hyprland for its own blur area through `ext_background_effect_manager_v1`,
  and leaves it empty. Hyprland 0.57 then draws a see-through window with no blur. It
  keeps coming back, so it has a build check and a VM check.
- The fix: `GDK_WAYLAND_DISABLE=ext_background_effect_manager_v1` in
  `/etc/xdg/uwsm/env-hyprland`. GTK skips the protocol and Hyprland blurs the window
  like any other (when DMS's Window opacity is under 100). uwsm puts it in the session,
  so DMS, Flatpak apps and apps from a terminal get it. Hyprland session only; the GNOME
  fallback session doesn't read it.
- Yours wins: uwsm loads `/etc/xdg/uwsm/` first and `~/.config/uwsm/env-hyprland` last
  (`/usr/libexec/uwsm/prepare-env.sh`).
- The same file sets two DMS-related defaults (2026-12-03): `QT_QPA_PLATFORMTHEME=gtk3`
  (Qt apps take the icon theme DMS sets; see Papirus icons) and `DMS_PRIVESC=sudo`.
  Fedora has sudo and run0, so `dms`/`dms-greeter` asked "Multiple privilege escalation
  tools detected" when applying auto-login; `DMS_PRIVESC` is DMS's own choice of tool.
  sudo takes the fingerprint or key from `pam.d/sudo`. Check the name still works after
  a DMS update (`strings /usr/bin/dms-greeter | grep DMS_PRIVESC`).
- **When GTK or Hyprland updates:** set DMS's Window opacity under 100, then open a GTK
  app over a busy wallpaper (Calculator, Bazaar, Files). Sharp detail behind it means no
  blur. Check the variable is set:
  `systemctl --user show-environment | grep GDK_WAYLAND_DISABLE`. To see whether the fix
  is still needed, run one app without it: `GDK_WAYLAND_DISABLE= flatpak run
  org.gnome.Calculator`. If that one is frosted too, Hyprland now handles GTK's request:
  drop the line and its build check.
- Qt apps (DMS) and Chromium apps don't use this protocol.

## Default apps

- People change them in **DMS Settings → Default apps** (web browser, PDF reader and the
  rest). PDFs open in Oni Blue's own **PDF Viewer** (`/usr/libexec/oni-blue/pdf-viewer`,
  `com.onitsoga.OniBlue.PdfViewer.desktop`). Owner, 2026-11-29: a real PDF reader by
  default, built like the welcome guide. It's WebKitGTK with its built-in PDF.js (the
  `PDFJSViewer` feature, on by default since 2.42; `--check` fails the build without
  it): pages, search, zoom, print, and the reader's Save goes to Downloads (never over a
  file). An ephemeral network session keeps nothing; links open in the browser. After a
  WebKitGTK update, open a PDF in the VM and check it still shows.
- `system_files/usr/share/applications/hyprland-mimeapps.list`. Under Hyprland,
  `XDG_CURRENT_DESKTOP=Hyprland`, so this list applies; GNOME's own list doesn't.
  Without it, files open in whatever app claims the type (a Chromium browser claims images).
- A user's choice (`~/.config/mimeapps.list`, Open with → Always use) always wins.
- When an app in `flatpaks.list` changes, update this list to match.
- Office documents: no office app ships, so the zip-based ones (docx, xlsx, pptx, odt,
  ods, odp) go to File Roller for now (owner, 2026-11-29). File Roller doesn't list those
  types itself, but GLib lists a default app under Open with anyway (`gio mime <type>`
  shows it). Don't add `[Added Associations]` here: a desktop-specific list may only set
  defaults, GLib ignores that group and warns on every start (the build checks). `.doc`, `.xls`,
  `.ppt` and RTF aren't zip files, so they have no default; CSV stays in Text Editor.
  When an office app is added, point these at it.
- Terminal has no MIME type. DMS Settings → Default apps → Terminal reads and writes
  `~/.config/xdg-terminals.list` (first line wins), the file `xdg-terminal-exec` uses
  (installed, so apps that open a terminal follow it). Skel seeds it with Ghostty, so
  DMS shows it; `/etc/xdg/xdg-terminals.list` is the default for accounts without one.
  DMS runs terminal apps with DMS Settings → Launcher → Terminal (`terminalOverride`),
  else `$TERMINAL`, which `/etc/xdg/uwsm/env-hyprland` sets to `xdg-terminal-exec`, so
  they follow this list too (DMS's own fallback, xterm, isn't installed). Our launcher's
  Ctrl+Enter does the same, and so does safe mode.
- Mail and Maps (ONI-155): DMS Settings → Default apps reads `x-scheme-handler/mailto`
  and `x-scheme-handler/geo` (`DefaultAppsTab.qml`) and lists the visible apps that claim
  them. Oni Blue ships no mail or maps app, so `/usr/libexec/oni-blue/web-handler` and
  three hidden entries offer websites: `oni-webmail-gmail.desktop`,
  `oni-webmail-outlook.desktop`, `oni-webmaps-osm.desktop` (they open in the default
  browser through `xdg-open`). They're `NoDisplay=true` (owner, 2026-12-03: "I didn't
  ask for that"; they were in the launcher, and built-in entries can't be uninstalled),
  so DMS's Default apps no longer lists them either (it lists visible apps); the ask
  dialog below still offers them. None is picked (privacy rule): `hyprland-mimeapps.list`
  points both at the hidden `oni-web-ask.desktop` (`web-handler --ask`), a zenity list
  that says what goes to the site, stores nothing, and opens nothing on Cancel. A new
  provider goes in `CHOICES` and `web_address` in `web-handler`, in its own hidden
  `.desktop` (23 languages), and in `scripts/test-web-handler/run.sh`. The dialog's words
  are in `/usr/share/oni-blue/i18n/translations`. Not checked yet: what DMS shows while
  the hidden ask entry is the default (probably nothing picked).

### Open and save dialogs (Dux Files)

- Apps ask the desktop portal (`xdg-desktop-portal`) for a file dialog: GTK 4 apps such
  as the PDF Viewer always do, Flatpak apps and Chromium browsers too. The portal hands
  the dialog to a backend. Since 2026-11-30 that is Dux Files (owner: "the native file
  browser"), which ships its own backend (`dfiles.portal`, D-Bus activated by
  `dfiles run --hidden --portal-activated`). Before, it was GTK's
  (`xdg-desktop-portal-gtk`), the one in `hyprland-portals.conf`.
- `system_files/etc/xdg/xdg-desktop-portal/hyprland-portals.conf` says so. It replaces
  Hyprland's own `/usr/share/xdg-desktop-portal/hyprland-portals.conf` (the portal reads
  only the first file it finds, not both), so it repeats that file's `default=` line.
  The build fails if Hyprland's file changes: then copy its new lines over.
- System default, the user's file wins: `~/.config/xdg-desktop-portal/hyprland-portals.conf`.
  `ujust file-dialogs gtk|dux` changes only its FileChooser line; `dfiles portal
  install|uninstall` writes the same file. The portal reads it when it starts, so both
  restart `xdg-desktop-portal` (that closes open dialogs).
- `dfiles;gtk` falls back to GTK only when Dux Files' backend isn't installed. If Dux
  Files is installed but its dialog fails, apps get no dialog: test open, save, folder
  pick and a Flatpak app after a DMS or Dux Files update.
- Floating: GTK's dialog links itself to the app's window, so Hyprland floats it. Dux
  Files' dialog (`Modules/ChooserWindow.qml`, a Quickshell `FloatingWindow`) doesn't,
  and has the Files window's class `dev.duxlabs.files`, so it tiled. The rule
  `oni-file-dialogs` in `hypr/rules.lua` floats and centers Dux Files windows whose
  title starts like a dialog's (Open, Save, Select, Choose, Export…, any case). Files
  windows are titled by their folder (`TabManager.folderTitle`), so they still tile,
  unless one opens straight into a folder whose name starts with such a word. Dialog
  titles in another language don't match and tile. If Dux Files ever links the dialog
  to its app (xdg-foreign), drop the rule.
- Testing from a script: call the portal from a client that stays connected and waits
  for `Response` (`gdbus call` exits at once, and the portal then closes the dialog).

## App links

An address with an app's own scheme (`claude-cli://`, `zed://`, `cursor://`): a sign-in that
comes back from the browser, or "open in the app". Owner, 2026-12-23: a `claude-cli://` link
opened GNOME Web. Browsers, Electron apps, Qt (DMS) and Ghostty hand links to `xdg-open`, which on
Hyprland uses its own generic code. Three things went wrong there:

| What | Fix |
|---|---|
| It cuts an app's `Exec=` line at every space and keeps the quotes, so it skipped any app that writes its path in quotes: Claude Code's own entry, Factory, OpenClaw and GitHub Copilot after their first start (Tauri's deep-link plugin), and Zed (our entry sets a variable with spaces) | `build_files/xdg-open.sh` edits `/usr/bin/xdg-open`: a quoted `Exec` with a place for the address (`%u`) starts through `gio launch`. Every other line runs the same code as before. The build fails if the line it anchors on is gone |
| With no app for a link it tries a list of browsers, and `/usr/bin/epiphany` (`epiphany-runtime`, from the base image) is on it | `/usr/bin/x-www-browser`, the first name on that list, is ours: web addresses (`localhost:3000` too) go to the browser picker, a file goes to `gio open` first (it knows JSON and SVG are text; xdg-open doesn't), and anything else gets a notice that no app opens it. It always ends with 0, or xdg-open tries the next browser |
| Nothing claimed the link | See below |

- **Claude Code** claims `claude-cli` itself, but only once you've sent it something in a
  terminal, so not for someone who uses it from Claude Desktop (which takes only `claude://`).
  Our hidden `claude-code-url-handler.desktop` runs `/usr/libexec/oni-blue/claude-link`.
  Claude Code's own entry has the same file name, so it wins from the day it's written.
  `disableDeepLinkRegistration` in its settings, yours or an admin's, turns ours off too. The link's text waits in
  the prompt box; nothing is sent until the person presses Enter.
- **AI Tools apps** whose package claims no links: `link=(scheme, option)` on their row in
  `ai-tools` writes a hidden `<id>-url-handler.desktop` (Antigravity, Antigravity IDE, Kiro,
  the Grok Build editor and Hermes Desktop). VS Code's relatives want `--open-url` before the address. Apps
  installed before 2026-12-23 get it at the daily update. For a new app, look for
  `x-scheme-handler` in its package and `setAsDefaultProtocolClient` or `urlProtocol` in its code.
- Not `BROWSER`: `xdg-settings` then refuses to change the default browser. A handler for
  `x-scheme-handler/unknown` does nothing: xdg-open never asks for it.
- `gio open` and Flatpak apps (the portal) never fell back to a browser.
- **Check:** `build_files/check-links.sh` runs in every build. By hand, seconds:
  `podman run --rm -v ./build_files:/ctx:ro,z localhost/oni-blue-dx:dev bash /ctx/check-links.sh`.

## Browser picker

- `/usr/libexec/oni-blue/browser-picker`. Links go to it (it's the default browser).
- `oni-browser-default.path` watches `~/.config/mimeapps.list` (where DMS, `xdg-mime`
  and GIO write). If a browser became the default, `browser-picker --keep-default` puts
  the picker back, saves that browser as `claimed` (shown first while the person hasn't
  ordered the browsers by hand) and sends one notice. Skipped when "Keep the picker as
  the default browser" is off (on by default since 2026-11-30). If
  `~/.config/mimeapps.list` already names the picker, a higher-ranked file
  (`hyprland-mimeapps.list`) decides and it does nothing, so it never loops.
  `ujust browser-picker off` turns the setting off before it hands links to the default browser.
- **Always a new window** (owner, 2026-12-14), link or not: `--new-window` (Chromium,
  Firefox, GNOME Web), or the private one. It opens on the screen you're on. A link used
  to go in a tab of that profile's last window, which could be on another workspace
  (`misc:focus_on_activate` is off, so nothing moved there). Starting Helium from the
  launcher opens a new window too (DMS's `launcherEnterAction` is `launch`); the dock's
  click on a running app switches to it, which is DMS's dock.
- Keys (`Keys.onPressed` in its `shell.qml`): arrows move between profiles, their
  buttons and web apps; Enter or Space opens what's chosen; C (or the Copy button in the
  link bar) copies the link with `wl-copy` and closes. Shift+number arrives as
  `!@#…`: match it only when the key typed one character, since `indexOf("")` is 0
  (arrows and Shift once opened profile 1 in a private window, 2026-11-29).
- **Keyboard focus** (owner, 2026-12-03): the keys go to the picker the moment it opens,
  wherever the mouse is. On hardware the window under it kept or took back the keys,
  with exclusive focus + grab (2026-12-03) and with DMS's launcher's way, `OnDemand` +
  grab (2026-12-04). Logging in the VM showed why: the picker got the keyboard, then
  Hyprland gave it to the window below about 0.4 s later (1 open in 4), and a focus
  request for that window took it too. Now (2026-12-04): `Exclusive` once mapped, the
  `HyprlandFocusGrab` always on, and when the panel's window goes inactive while the
  picker is up (`Window.onActiveChanged`), it restarts the grab for 50 ms, which puts
  the keyboard back on the picker (at most 10 times in 2 s). Don't re-ask by switching
  `keyboardFocus` to None and back: Hyprland ends the grab when a layer turns Exclusive.
- **It closes only from inside** (owner, 2026-12-07): a choice, Copy, the close button
  (top right, next to the gear) or Escape. A click outside, or something else taking
  the keyboard, leaves it up. It used to close whenever Hyprland cleared its focus
  grab, and Hyprland 0.57 clears a grab on many events: a click outside, another app's
  menu, a layer that takes keys (DMS's launcher), the only window on a workspace
  closing under the mouse, a second picker, and the picker's own switch from None to
  `Exclusive` just after it maps (`LayerSurface.cpp`: "if now exclusive and not
  previously" ends any grab). Quickshell sends the grab at once but the keyboard mode
  with the next frame, so on the opens where the window had already mapped, Hyprland
  ended the picker's own new grab and it closed before it was fully on screen: it
  "pops up and disappears", or seems not to open at all. Now `onCleared` takes the grab
  back (the same 50 ms re-ask) and only `root.close(why)` closes it. Since a click
  outside no longer closes it, the mouse has the close button. The "Close on a click
  outside" setting is gone.
- **One picker at a time** (2026-12-07): two would take the grab from each other. The
  helper holds `$XDG_RUNTIME_DIR/oni-browser-picker.lock` while its picker is up. A
  link waits for it (never lost); Super+B or `--settings` with one already up wait 1 s
  (one that's closing), then leave the open one be.
- **Its log**: `journalctl -t oni-browser-picker`. The helper logs each picker it
  opens, each summon it skips, and each close with the exit code. The window (run
  through `systemd-cat`) logs why it closed and each time it lost the keyboard or the
  grab and took it back. The link itself never goes in the log.
- `run.sh pickerfocus` covers Super+B, xdg-open, Enter, a real mouse move, a focus
  request for the window below, 12 opens in a row, clicks outside, a notification,
  another app's menu, DMS's launcher, a window closing, a second Super+B and a second
  link, the close button and two screens.
- Its glass is DMS's (see Window glass): no Glass setting of its own.
- Icons: Material Symbols from DMS's own install, except the New window, Open link
  here and private buttons: Phosphor Duotone (`app-window`, `arrow-square-out`,
  `detective`), from `/usr/share/fonts/phosphor/Phosphor-Duotone.ttf` (pinned with its
  sha256 in build-packages.sh, next to Phosphor-Bold). A duotone icon is two glyphs drawn on top
  of each other: the fill at 20% opacity, then the outline (`DuoIcon` and `root.duo` in
  `shell.qml`). Phosphor has no "incognito" glyph; `detective` (hat and glasses) is the
  incognito look. To change one, take both code points from
  `src/duotone/style.css` (`:before` is the fill, `:after` the outline) at the pinned tag.
  When `PH_VER` changes, check these code points still match the names.
- Look at it without a VM: copy `shell.qml`, make `PanelWindow` a `FloatingWindow`, drop
  the layer-shell, blur and focus-grab lines, point the two fonts at local copies, and
  `grabToImage` the `panel` item. Run with `QT_QPA_PLATFORM=offscreen` and
  `ONI_PICKER_DATA` set to a small JSON file (`url`, `host`, `browsers` with `profiles`).
- `browser-picker --web-apps-json` prints every web app with its browser and profile names
  for the Web apps plugin (`oniWebApps`). It skips colors, photos, icons and the
  default-browser lookup, so it stays quick (about 40 ms). Keep its keys (`desktop`, `appId`,
  `browser`, `browserName`, `profile`, `profileName`, and `profiles[].apps`) when you change it.
- `browser-picker --app ID` opens a web app. If its program is gone (a web app whose browser program moved), it starts it through its browser with the same arguments.

### Profile avatars (Chromium family)

Owner, 2026-11-30: the picker shows each profile as the browser's own profile menu does,
for local and signed-in profiles. `chromium_avatar()` in the helper; read again every
time the picker opens. Nothing is downloaded and no profile is written.

- From `Local State` → `profile.info_cache.<dir>`, as Chromium's `GetAvatarIconWithType`
  (`chrome/browser/profiles/profile_attributes_entry.cc`) does:
  1. The Google photo `<dir>/<gaia_picture_file_name>` when `use_gaia_picture` is on, or
     when `is_using_default_avatar` is on and the file is there.
  2. `avatar_icon` 26 (`chrome://theme/IDR_PROFILE_AVATAR_26`): the placeholder, a filled
     Material Symbols `person` in `default_avatar_stroke_color` on
     `default_avatar_fill_color` (only when `profile_highlight_color` is set, as in
     Chromium; else the profile's color). Firefox family keeps the initial.
  3. Any other n: `<user data>/Avatars/<file>` (Chrome downloads these; names in
     `AVATAR_FILES`, from `kDefaultAvatarIconResourceInfo` in
     `profile_avatar_icon_util.cc`), else the picture in the browser's own
     `chrome_200_percent.pak` (or 100), else the placeholder.
- The pak: resource ids change with each build, so `pak_avatars()` finds the avatars by
  shape. IDR_PROFILE_AVATAR_0…55 have consecutive ids; 27…55 are the one run of 29+
  square PNGs of one size (96 px), and 0…26 sit just before it, all one other size.
  Checked on Chromium 155. If Chromium adds avatars, check `AVATAR_FILES` and the run.
  More than one run, or none: the journal says `browser-picker: skipped avatars in …`
  and profiles show the placeholder.
- Where the pak is (`pak_files()`, `PAK_DIRS`): the program's own folder, the Flatpak's
  `files/`, `/opt/...`, and the programs a launcher script names.
  AppImage browsers are type 2: `appimage_avatars()` runs the AppImage's own
  `--appimage-mount`, reads the pak in the folder it prints, then stops its whole process
  group, so the mount goes too. Only an AppImage owned by you or root and not writable by
  others is run, without `APPIMAGE_EXTRACT_AND_RUN` or `TARGET_APPIMAGE` (they'd start the
  browser or open another file). No answer in 10 s: given up until the AppImage changes.
  Copies go to `~/.cache/oni-blue/browser-avatars/<browser>-<n>.png` with `<browser>.sig`
  (the pak's or AppImage's size and time), so they're read once and made again after a
  browser update.
- Test without a desktop: `python3 scripts/test-browser-picker/run.py` (a fake home in
  `output/`, a fake pak, a launcher script, and a fake AppImage runtime).

### Site and web-app icons

Owner, 2026-11-29: favicons, "reliable, and something that doesn't stay stale", and a
good icon never replaced by nothing. Only from files the browsers already keep on the
computer; nothing is downloaded (privacy rule).

- Where: the link bar (the link's site), Settings → Remembered sites, and web-app tiles.
- Sources, read only:
  - Chromium family: `<profile>/Favicons` (SQLite). `icon_mapping(page_url, icon_id)` →
    `favicon_bitmaps(icon_id, image_data, width, last_updated)`. `last_updated` is
    microseconds since 1601; 0 means the browser marked it out of date.
  - Firefox family: `<profile>/favicons.sqlite` (WAL). `moz_pages_w_icons` →
    `moz_icons_to_pages` → `moz_icons(data, width, expire_ms)`. A site's `/favicon.ico`
    is a `root = 1` row with no page link. SVGs have width 65535.
  - Web apps: the menu entry's `Icon=` in the icon theme, then the browser's own copy in
    `<profile>/Web Applications/Manifest Resources/<app id>/Icons/<size>.png`.
- A running browser locks its database, so `open_copy()` copies it (and its `-wal`) to
  `$XDG_RUNTIME_DIR` and reads the copy. Databases over 64 MB are read in place as
  immutable instead.
- Cache: `~/.cache/oni-blue/browser-icons/` (folder 0700), `index.json` plus files named
  by content hash (`site-…`, `app-…`), written to a temp name and renamed.
- `--refresh-icons HOST…` (run by the picker window in the background; it shows the
  saved copies at once):
  - Reads the databases only when one changed since last time (`index.sig`: size and
    time of each file). Then it checks every saved site, not just the asked ones.
  - Picks, among icons within 30 days of the newest, a picture ≥ 32 px closest to 64 px,
    else an SVG, else the biggest. The site's own icon before its parent domain's
    (`mail.google.com`, then `google.com`). Hosts are compared in punycode, without `www.`.
  - Keeps only PNG, ICO, GIF, JPEG, SVG (WebP when Qt's plugin is there), under 1 MB,
    wider than 1 px.
  - Keeps the old copy when a database can't be read or a site has no good icon now.
    Drops it when every database was read and no browser knows the site any more
    (cleared history, browser removed), unless the site is remembered.
  - Lists only sites that have an icon, and forgets one not shown for 30 days, so the
    cache is no list of opened links. A web app's copy goes with the web app.
- After a browser update changes these tables, the read fails and the old copies stay
  (the journal says `browser-picker: skipped favicons in …`). Check the schema and fix
  `read_chromium()` / `read_firefox()`.

## Browsers

Owner rule (2026-12-02): Oni Blue ships one basic browser and offers no others, like
elementary OS. **GNOME Web (Epiphany)** is a Flatpak (`org.gnome.Epiphany`, first in
`system_files/usr/share/oni-blue/flatpaks.list`) since 2026-12-03, so a person can
uninstall it like any app (owner). The installer carries it with the other bundled
apps; a removed one is remembered in `/var/lib/oni-blue/flatpaks-seen` and never comes
back. If a person wants another browser, they install it from Bazaar (Flathub). The
installer has no Browser screen.

An app Oni Blue stops offering goes in `RETIRED` in `flatpak-install`: it's taken off
once, only where Oni Blue put it. Warehouse went this way (owner, 2026-12-09): no release
since January 2026 and still on the GNOME 49 runtime, which ended on 2026-10-18, so `ujust
update` printed GNOME 49's end-of-life notice on every PC. Bazaar and Flatseal do the same
jobs. Then, at every boot, `flatpak-tidy` removes platforms (`*.Platform`) no app uses,
with their translations: a retired app's, or one an app left behind when it moved to a
newer runtime, which would print its end-of-life notice at every update once it ends. Not
`flatpak uninstall --unused`: as root it sees only the system's apps, and apps an account
installed "just for me" run on the system's runtimes too, so `flatpak-tidy` reads every
account's `~/.local/share/flatpak/app` (and stops if it can't). A platform with its SDK
installed beside it, or pinned, stays. Flatpak also removes, in any transaction, an
end-of-life runtime the transaction leaves unused, from the same root view: removing the
system's Warehouse took GNOME 49 with it (VM, 2026-12-10). So root's removals and the
daily update run through `flatpak-tidy keep CMD`, which pins the runtimes the accounts'
own apps use for that one command. Before adding an app, check its runtime on Flathub
(`https://flathub.org/api/v2/summary/<app id>`, `metadata.runtime`) against GNOME's and
Freedesktop's supported branches.

- **GNOME Web's privacy settings.** The Flatpak can't read dconf, so GSettings live in
  its own keyfile: `/etc/skel/.var/app/org.gnome.Epiphany/config/glib-2.0/settings/keyfile`,
  seeded once per account, sets `use-search-suggestions=false` (suggestions send what
  you type to DuckDuckGo). The person's change in GNOME Web's Settings writes the same
  file and wins. Accounts made before the Flatpak get the same file from
  `oni-web-settings-seed.service` (user), which copies it only while there is none.
  `ujust privacy` reads it. Sync is off by default. Tracking protection
  is on. Ad-block filter lists download from github.com/bnema/ublock-webkit-filters (no
  personal data). Epiphany 51 has no Safe Browsing key, so there is no Google lookup.
  The build checks the RPM is gone, the list entry and the keyfile.
- **The picker** (below) is still the default for links, set once at first login, and
  finds any browser the person adds, GNOME Web included (its profile is
  `~/.var/app/org.gnome.Epiphany/data/epiphany`).
- **Updates.** GNOME Web and Flathub browsers update in the daily Flatpak update.

## Power

power-profiles-daemon replaces Fedora's tuned + tuned-ppd (`build-packages.sh`); DMS's
battery menu and power modal use it. DMS checks once, when it connects, whether
`org.freedesktop.UPower.PowerProfiles` is running, and keeps that answer all session.
Upstream's unit starts after the login screen (`After=multi-user.target
display-manager.target`), so with auto-login DMS could ask first and say
"power-profiles-daemon not available" (owner saw it, 2026-12-03).

- **Fix:** `dms.service.d/20-oni-wait-power.conf` (user) has DMS wait for the daemon on
  the system bus before it starts: at most 15 s, only while the daemon is enabled, and it
  never fails DMS. A DMS drop-in that says when it starts (`.claude/rules/dms.md`).
- **Slow boots (the first one, after setup):** `multi-user.target` can take longer than
  that wait (it waits on `greenboot-healthcheck` and other first-boot jobs). Quickshell
  then logs "Could not start PowerProfilesDaemon. The PowerProfiles service will not
  work." and never asks again (owner saw it on 2026-12-03; a reboot fixed it). The user
  unit `oni-dms-power-late.service` waits for the daemon (up to 10 min) and restarts DMS
  once, only when this DMS run logged that line. On a normal boot it exits at once.
  Reported upstream as https://github.com/quickshell-mirror/quickshell/issues/1590; once
  Quickshell retries by itself, drop this unit (and its two lines in `build.sh`).
- **Not this:** a drop-in on the daemon can't move it earlier. `After=` (a dependency)
  can't be reset in a drop-in, so `Before=systemd-user-sessions.service` made an ordering
  cycle; systemd broke it by dropping `systemd-user-sessions`, and nobody could log in
  ("System is booting up"). Caught in the VM on 2026-12-03, before the USB. The build
  now fails on any ordering cycle (`systemd-analyze verify default.target`).
- The rest of DMS's backend doesn't have this problem: network retries for 5 minutes,
  Bluetooth waits for an adapter, location, CUPS and updates start on first use (DMS
  2.1.2, `core/internal/server/server.go`).
- Check after a restart: `dms ipc call powerprofile set power-saver`, then
  `powerprofilesctl get`. `status` isn't enough: it says "balanced" even when Quickshell
  gave up.

## Sleep and battery

Owner, 2026-12-07: sleep and save power well out of the box, on laptops and desktops,
in every image. Before this, the image locked after 10 minutes (5 on battery) but never
turned the screens off, never slept when idle, and the power button powered off at once.

**Who does what.** logind handles the lid and the power and sleep keys
(`/usr/lib/systemd/logind.conf.d/50-oni-blue-power.conf`). DMS handles idle: it fades
the screens out, turns them off, locks and puts the computer to sleep, with separate
times on battery and plugged in (DMS Settings → Power & sleep, per account). logind's
own `IdleAction` stays off: Hyprland and DMS never set logind's idle hint, so it would
never fire for a desktop session anyway.

**Lid and keys** (logind; a file in `/etc/systemd/logind.conf.d/` wins):

- Lid closed: sleep, on battery and plugged in. Docked or with an external screen:
  keep running. These are systemd's defaults, written down so the build fails if
  upstream changes them.
- Each account can change the lid (owner, 2026-12-14): DMS has no setting for it and
  logind's file needs root, so our DMS plugin **Lid** (`oniLid`, DMS Settings → Plugins
  → Lid) offers Sleep or Keep running, on battery and plugged in (default Sleep for
  both). Keep running holds logind's lid lock (`systemd-inhibit
  --what=handle-lid-switch --mode=block`) while that account is logged in. It's the lock
  DMS's own "Stay awake with the lid closed" takes, and logind honors any one of them,
  so nothing fights:
  - No system file is written; the logind defaults above stay, and so does the login
    screen (the lid sleeps there).
  - Only the lid. The power button, DMS's idle sleep (a closed laptop left alone still
    sleeps after its idle time), a critical battery and Keep awake are untouched.
  - When the lid closes while it keeps running, it locks the screen as DMS does for Keep
    awake: only with "Lock before suspend" on and no other screen in use.
  - The lock goes when DMS stops, the plugin is switched off or the choice goes back to
    Sleep (Quickshell kills `systemd-inhibit` with its `Process`). Let go with the lid
    closed, logind looks again within 30 s and sleeps (unless docked). Check it:
    `systemd-inhibit --list` shows "Oni Blue Lid".
  - **The laptop's screen** (owner, 2026-12-15: it stayed on with the lid closed). Neither
    logind nor DMS turns it off when the computer keeps running with the lid closed, so
    the plugin does, whatever keeps it running (Keep running, another screen, DMS's Keep
    awake). `LidPlan.js` decides from `hyprctl -j monitors all` and the lid (UPower's
    `LidIsClosed`, through DMS's D-Bus bridge); `node scripts/test-lid.js` tests every
    case (CI's Offline tests run it):
    - Closed, another screen on: the panel is disabled in memory (`hyprctl eval
      'hl.monitor({ output = "eDP-1", disabled = true })'`), so windows and the pointer
      move to the other screen. Opened: `hyprctl reload` brings back the person's own
      monitor rules (DMS's `outputs.lua`) exactly. A reload while closed (DMS saves a
      setting) brings the panel back for a moment; `configreloaded` disables it again.
    - Closed, no other screen: the panel stays enabled (apps and the lock screen need a
      screen) and goes dark (`hl.dsp.dpms({ action = "disable", monitor = … })`). Opened:
      on again. DMS's idle wake turns every screen on; the plugin dims the closed one
      again 0.4 s later (`IdleService.monitorsOff`).
    - The other screen unplugged while closed: reload (the panel comes back), then dark.
      Plugged in while closed: disabled.
    - Left alone: a panel another screen mirrors (turning it off blanks the mirror), a
      panel the person disabled in their own monitor rules, a dark panel someone else
      turned off (a DPMS key), and desktops (no lid, nothing runs).
    - Opening the lid while DMS's idle timer has the screens off wakes them all
      (`IdleService.requestMonitorOn()`): opening the lid means someone's there.
    - Switched off or DMS stops (`Component.onDestruction`): what the plugin did is
      undone, so it's as if it was never on. After a crash (no undo), its first look
      with the lid open turns a dark panel on and reloads for a disabled one.
    - Names come from hyprctl and go into a line of Lua, so only `[A-Za-z0-9_-]` names.
  - On for new accounts (skel `plugin_settings.json`); older accounts switch it on in
    DMS Settings → Plugins. Not tested on a laptop yet (2026-12-15).
- Power button: sleep (`HandlePowerKey=suspend`). systemd's default, `poweroff`, lost
  unsaved work on a stray press, and on many laptops the button sits next to
  Backspace. Fedora's GNOME does the same (`power-button-action` = suspend). Holding
  the button still forces the PC off; that's the firmware. Power off from the power
  menu (`Super+X`).
- The hibernate key and a long press of the sleep key: sleep, since hibernation is off.

**Idle** (DMS keys, seeded into new accounts from `/etc/skel/.config/dms/settings.json`):

| | On battery | Plugged in, and desktops |
|---|---|---|
| Screens fade out and turn off (`batteryMonitorTimeout`, `acMonitorTimeout`) | 3 min | 5 min |
| Lock, with no fade (`batteryLockTimeout`, `acLockTimeout`, from 2026-12-02; `fadeToLockEnabled` off) | 5 min | 10 min |
| Screens off after any lock (`*PostLockMonitorTimeout`) | 30 s | 1 min |
| Sleep (`*SuspendTimeout`) | 10 min after the lock | 20 min after the lock |

- The order is screens dark, then the lock, then sleep. DMS restarts its idle timers
  when the screen locks (`onIsShellLockedChanged: _rearmIdleMonitors()` in
  `Services/IdleService.qml`), so sleep counts from the lock: about 15 minutes after the
  last key or mouse move on battery, 30 plugged in. The build checks that line; if DMS
  changes it, fix the table and docs/FEATURES.md.
- Between the screens going dark and the lock (2 minutes on battery, 5 plugged in), a
  key or a mouse move brings the desktop back without a password.
- No fade before the lock (`fadeToLockEnabled` false; DMS's default is a 5 s fade). DMS
  locks when the fade's animation reaches full black, and the animation stalls once the
  screens are off, so with the screens dark first it never locked: the PC stayed
  unlocked until it slept (VM, 2026-12-07). The screens are always dark by then, so the
  fade showed nothing anyway. The build checks the key. If DMS fixes this upstream, the
  fade can come back.
- Screens off after any lock: a lock you start yourself (`Super+L`) or the lid's goes
  dark too. While locked, DMS's other screen timer is off (`postLockMonitorActive`).
- Lock before sleep (`lockBeforeSuspend`): DMS holds a logind delay inhibitor ("Lock
  before suspend") and locks before any sleep, the lid's and the power button's too,
  so the computer wakes to the lock screen. The build checks the string in `/usr/bin/dms`.
- DMS stopping while the screen is locked (a crash, or a restart such as
  `oni-dms-power-late.service`'s) must not strand anyone. Hyprland keeps the screen
  locked and shows its "lockscreen app died" page, which only a text console gets past
  (`hyprctl eval 'hl.clear_crashed_lockscreen()'`). Two pieces bring DMS's lock screen
  back, so the password unlocks as usual:
  - `misc:allow_session_lock_restore = true` (`/usr/share/oni-blue/hypr/general.lua`): a
    new lock screen may take over the dead one. Hyprland's default refuses that.
  - `oni-dms-relock.service` (wanted by and part of `dms.service`, so it runs after every
    DMS start, automatic restarts too) runs `/usr/libexec/oni-blue/dms-relock`: if
    `hyprctl -j locked` says locked and `dms ipc call lock isLocked` says not, it calls
    `dms ipc call lock lock`. DMS tries to lock again by itself when it starts into a
    locked session. With 2.1.2 that sometimes
    ended DMS's Wayland connection ("Invalid argument") and the next DMS no longer knew
    the screen was locked; not tried again with 2.2.1. The service covers that case. The screen never unlocks on its own either way.
  - Found in a test install left idle (2026-12-09): the idle lock came on, a check
    restarted DMS, and the VM sat on the "lockscreen app died" page. VM test:
    `scripts/vm-checks/run.sh relock` (lock, kill DMS, the lock screen comes back,
    the password typed on a keyboard unlocks; a restart while unlocked locks nothing).
- Each timeout must be one of DMS's choices (`timeoutValues` in
  `Modules/Settings/PowerSleepTab.qml`), or DMS Settings shows "Never" for it. The build
  checks every one, and that the screens go dark before the lock.
- What keeps the screen on: DMS's idle timers respect Wayland idle inhibitors (video
  players and browsers playing video, full-screen games through the `oni-games` rule)
  and apps that ask over D-Bus (`org.freedesktop.ScreenSaver`, which DMS's backend
  serves). Idle sleep also waits while an app holds a logind sleep inhibitor, and
  tries again when it lets go. Keep awake in quick settings stops all of it; with DMS's
  default `keepAwakeBlocksSleep` off, closing the lid still sleeps.
- Long jobs on a desktop (an image build, a download, a VM) don't count as use: with no
  input, the PC sleeps after about 30 minutes unless the program holds an inhibitor. Use
  Keep awake, or start the job with `systemd-inhibit --what=sleep <command>`.
- Accounts made before this keep their settings (user-settings rule).
  `ujust sleep-defaults apply` copies the same keys into the account through DMS's IPC
  while it runs; `status` compares. The key list is the recipe's `keys=` line, which
  the build reads (it holds `fadeToLockEnabled` too, so older accounts lock on time).
  Values go in raw (`jq -r`): DMS's `settings set` stores
  `String(value)` for text keys, so JSON quotes would be kept as part of the value.

**The login screen has no idle timer.** It never turns the screens off or sleeps by
itself: in the VM (2026-12-07) its screen was still on after 9 minutes, though the
settings file it reads says 5. The DMS greeter runs its own Hyprland
(`/usr/share/oni-blue/hypr/greeter.lua` holds our part of its config) without DMS's
idle service, and the image has no hypridle or swayidle. logind still handles the lid
and the power button there: nothing at the login screen holds a lid or power-key
inhibitor, and in the VM the power button put it to sleep. UPower's power-off at 2%
needs nobody logged in. A laptop left open at the login screen on battery stays on
until 2%. Fixing it means an idle program in the greeter's Hyprland (ONI-275 on the
board).

**Battery:**

- DMS warns at 20% (`batteryNotifyLow`; DMS's own default is off) and at 10%
  (`batteryNotifyCritical`, on by default).
- At 20% and below, on battery, power saver goes on (`batteryAutoPowerSaver`, like
  GNOME's automatic power saver). DMS never switches back by itself, so
  `acProfileName` = `"1"` (Balanced) puts it back when the charger goes in. DMS does
  this only on PCs with a battery. Someone who wants Performance when plugged in sets
  DMS Settings → Battery → Profile on AC.
- Otherwise Balanced, also on battery: power-profiles-daemon 0.30 is battery-aware, and
  on battery its Intel and AMD drivers give Balanced the CPU's `balance_power` energy
  setting instead of `balance_performance`. Power saver all the time on battery was
  left out: it slows everything down. Its `amdgpu_panel_power` action (dimmer colors on
  AMD laptop screens to save power) stays off, as upstream ships it: it changes how the
  screen looks.
- At 2%, UPower powers off cleanly: `CriticalPowerAction=PowerOff` in
  `/etc/UPower/UPower.conf.d/50-oni-blue.conf`. UPower 1.91's own setting, `Auto`, asks
  logind to Sleep, which is suspend here (no hibernation), and a laptop asleep at 2% can
  run flat and lose what was open. Seen in the VM: `GetCriticalAction` said `Sleep`
  before the file, `PowerOff` after. The build checks the value UPower ends up with
  (main file, then the drop-ins in order). Yours wins: a later file there, such as
  `90-mine.conf`.

**No hibernation** (`/usr/lib/systemd/sleep.conf.d/50-oni-blue.conf`): hibernate,
suspend-then-hibernate and hybrid sleep are off. With Secure Boot on, the kernel refuses
hibernation (lockdown); installs have zram and no swap on disk; resume would need the
encrypted disk unlocked first; and a resume that fails loses the session. logind said
"na" before too, but only because there was no swap; now it says "no" (`CanHibernate`,
`CanHybridSleep`, `CanSuspendThenHibernate`) and `systemctl hibernate` refuses. DMS still lists Hibernate in Power & sleep → Suspend behavior on PCs without
Secure Boot (it reads `/sys/power/state`), and it fails there; its power menu leaves
Hibernate out unless someone adds it. To turn it on, you need
`AllowHibernation=yes` in `/etc/systemd/sleep.conf.d/`, a swap file, and resume set up.

**Sleep state:** the kernel's choice for the PC (`MemorySleepMode` empty): s2idle on
most new laptops, deep where the firmware prefers it. Forcing either one breaks resume
on some PCs or drains the battery on others.

**Devices** (checked in the image, 2026-12-07; nothing to add):

- Audio codec power save on (`CONFIG_SND_HDA_POWER_SAVE_DEFAULT=1`); WirePlumber closes
  idle outputs after 5 s.
- PCIe ASPM: the firmware's policy (`CONFIG_PCIEASPM_DEFAULT`). `powersupersave` saves
  more but hangs some devices.
- SATA link power `med_power_with_dipm` (`CONFIG_SATA_MOBILE_LPM_POLICY=3`); NVMe power
  states (APST) on, the kernel's default.
- Wi-Fi power save on (`CONFIG_CFG80211_DEFAULT_PS=y`; NetworkManager leaves it alone).
- USB autosuspend for the devices systemd's hwdb lists as safe (`60-autosuspend.rules`).
  Turning it on for everything, as TLP and `powertop --auto-tune` do, makes some mice,
  keyboards and USB audio cut out.
- CPU: `intel_pstate` or `amd-pstate` (active, energy preference), set by
  power-profiles-daemon; thermald on Intel PCs.
- No TLP or auto-cpufreq: they set the same knobs as power-profiles-daemon and fight it.
- Waking a desktop: the kernel lets USB keyboards wake the PC, not mice.
  `/usr/lib/udev/rules.d/90-oni-blue-wake.rules` turns wake on for USB mice (HID boot
  mouse interfaces) on desktop chassis types only (`/sys/class/dmi/id/chassis_type`); a
  laptop in a bag with a mouse plugged in would keep waking. An empty file of the same
  name in `/etc/udev/rules.d/` turns it off. Waking from deep sleep (S3) by USB also
  needs the PC's firmware to allow it (often "USB wake" or "ErP" in its setup).

**NVIDIA images** (docs/MAINTAINING.md → Graphics has the rest):

- Sleep: video memory is kept (`NVreg_PreserveVideoMemoryAllocations=1`, saved to
  `/var/tmp`). The current driver's open kernel modules save it through
  suspend by themselves (NVIDIA's powermanagement.html), so its package ships no
  nvidia-suspend services; S0ix sleep is on (`NVreg_EnableS0ixPowerManagement=1`, in the
  package's own modprobe file). The 580 series is the closed driver and uses NVIDIA's
  suspend, resume and hibernate services. `nvidia/build.sh` checks each: the open modules'
  license, or the 580's services.
- nvidia-persistenced is masked (2026-12-07). It was only disabled, but the current
  driver's `nvidia-persistenced` package has a udev rule (`60-nvidia-persistenced.rules`,
  `SYSTEMD_WANTS`) that starts it whenever the card appears; a disable can't stop that.
  Persistence keeps the card awake. `systemctl unmask` undoes it.
- The NVIDIA chip off when idle on laptops with two graphics chips (runtime D3): the
  driver's `60-nvidia.rules` sets the card's `power/control` to `auto`, and NVIDIA's
  default (`NVreg_DynamicPowerManagement=0x03`) turns it on for RTX 30 laptops and
  newer. RTX 20 and GTX 16 laptops (Turing) need `0x02`; left at NVIDIA's default until
  it's tried on one. To try: `options nvidia NVreg_DynamicPowerManagement=0x02` in
  `/etc/modprobe.d/`. To check: `cat /proc/driver/nvidia/gpus/*/power` ("Runtime D3
  status") and `cat /sys/bus/pci/devices/<card>/power/runtime_status` ("suspended" when
  idle). The 580 series' cards have no runtime D3.
- nvidia-powerd (Dynamic Boost on laptops) stays as the driver ships it: its udev rule
  starts it on the current driver; the 580 image enables it. Whether it keeps a
  laptop's card awake is a check for real hardware.

**Checked in the VM** (2026-12-07, a new disk from this image; `check-sleep.sh`, 30 of
30): logind's lid, key and idle settings; no hibernation; UPower's PowerOff; `ujust
sleep-defaults` on an account; the lock-before-sleep inhibitor; apps that ask through
D-Bus or the portal keep the screens on; screens off at 15 s, locked at 30 s with the
screens still off, asleep 45 s after the lock and still locked after. The power button
by hand: logind's "Power key pressed short", then sleep, locked. Mouse wake with a
hot-plugged USB mouse (`device_add usb-mouse` in the QEMU monitor): off on the VM's
chassis type 1, on with the desktop test lifted. A real deep sleep with RTC wake.

**Needs a real laptop to confirm** (a VM has no lid, battery or NVIDIA card): the lid
closing and opening, docked and on battery; the battery times and warnings; power
saver at 20% and Balanced back on the charger; UPower's power-off at 2%; mouse wake on a
desktop (a real chassis and the firmware's USB wake); s2idle or deep sleep drain
overnight; the NVIDIA card powering off and resuming.

**Tests:** the build checks above. In the VM: `scripts/vm-checks/run.sh sleep`
(`check-sleep.sh`). It swaps the kernel's part of sleep for a marker in the kernel log:
after a real suspend the VM's shared folder (9p) hangs until a restart, and a remount
doesn't help. Everything before it is real (DMS's timers and lock, logind's Suspend
call, the sleep service). A real deep sleep and RTC wake work in the VM:
`sudo rtcwake -m mem -s 15`, then restart the VM before the next check. The power
button, by hand: in the VM, add the check's drop-in
(`/run/systemd/system/systemd-suspend.service.d/zz-check-sleep.conf`, then
`systemctl daemon-reload`), press it from the host with
`echo system_powerdown | socat - unix-connect:output/monitor.sock`, and look for
`check-sleep: suspend` in `journalctl -k` and the lock screen.

## File previews

Dux Files (DMS's file manager) makes thumbnails with the freedesktop thumbnailers in
`/usr/share/thumbnailers` (ffmpegthumbnailer for video, glycin for photos, papers, gsf,
gnome-epub), each run in a bwrap sandbox with no network. It reads them when it starts
(`dfiles restart` after a change). Ask the backend directly:
`dfiles ipc files.thumbnail paths=/abs/file size=large` (a path with a comma is split in
two by `dfiles ipc`); `files.list` shows `thumbnailable` per file.

- **Ours** (owner, 2026-12-15): `oni-psd`, `oni-xcf` and `oni-raw.thumbnailer` run
  `/usr/libexec/oni-blue/magick-thumbnailer KIND %i %o %s`. It names ImageMagick's coder
  (`psd:file[0]`, `xcf:`, `dng:` = LibRaw for every camera RAW), so a file is never
  sniffed: a `.psd` that is really PostScript is refused, never handed to Ghostscript.
  Memory, disk and time limits on top of the sandbox. `ImageMagick` is in
  `packages.txt` (Silverblue only had it for a braille printer). Add a format: a new
  `KIND` case and a `.thumbnailer` with its MIME types (check them in
  `/usr/share/mime/packages/freedesktop.org.xml`).
- **H.264 and HEVC** (most MP4 and MOV, HEIC photos) are patented. Fedora's
  `ffmpeg-free` has no HEVC and gets H.264 from openh264, here the empty `noopenh264`
  stub ("libopenh264: Unable to create decoder"); libheif says "No decoding plugin …
  HEVC". The owner chose opt-in over shipping them (2026-12-15): `ujust install-codecs`
  layers RPM Fusion's `libavcodec-freeworld`, a full libavcodec in `/usr/lib64/ffmpeg`
  picked up through `/etc/ld.so.conf.d`, so ffmpegthumbnailer, GStreamer's libav and
  libheif-ffmpeg (glycin's HEIC) all get the decoders. Checked in a fedora:45 container
  on the owner's own files (MP4, MOV, HEIC). It only needs `libavutil.so.61`, so
  ffmpeg-free updates rarely break it; when RPM Fusion lags a soname bump, the nightly
  update stops until it catches up. The build fails if it or an RPM Fusion repo is in
  the image.
- **Network folders** have their own switch, off by default (Files downloads each file):
  Files Settings → Thumbnails on network locations (`networkThumbnails` in
  `~/.config/dfiles/ui-settings.json`). The owner left it off for new accounts.

## Notifications

Owner, 2026-12-15: some notification buttons did nothing (Dismiss and our own, like
What's new, worked). DMS shows notifications (Quickshell's `NotificationServer`);
nothing of DMS is changed. DMS shows every action as a button, the app's main
`default` action too (labelled Open, View or the app's own word). What a click does:

1. **DMS sends it to the app** (`ActionInvoked`). This always worked. Buttons that act
   without a window (Mark as read, Archive) and ours (they start something new, and a
   new window gets focus) were fine.
2. **The app asks Hyprland to come forward** (xdg-activation) for Open, Show, Reply. It
   needs a token: the notification server should hand one over (the `ActivationToken`
   signal, spec 1.2), but Quickshell 0.3.2 never sends it (`NotificationAction::invoke()`
   only emits `ActionInvoked`). GTK, Qt, Chromium, Electron and Firefox then make their
   own token from their last input serial, which Hyprland accepts (it keeps the recent
   serials it sent each app, `CSeatManager::serialValid`).
3. **Hyprland decides.** With a valid token it calls `CWindow::activate()`, which only
   marks the window urgent unless `misc:focus_on_activate` is on. It was off (Hyprland's
   default): the main cause. `general.lua` turns it on; a request without a valid token
   stays urgent-only (`XDGActivation.cpp`), so apps can't steal focus.
4. **X11 apps** ask through `_NET_ACTIVE_WINDOW` with no token, so on would let any of
   them (Steam, games, Wine) jump in front. `rules.lua`'s `oni-x11-no-focus-steal` keeps
   them urgent-only.
5. **What's left, the Bring apps forward plugin** (`oniNotifyFocus`, on for new
   accounts; older ones: DMS Settings → Plugins): an X11 app, or an app with no input
   of its own since login (no serial, so no valid token), still only turns urgent. The
   plugin hears the click (`ActionInvoked`, session bus, DMS's D-Bus bridge, matched
   to the sender through `NotificationService.allWrappers`). If a window of that app
   turns urgent within 5 s (Hyprland's `urgent` event), it focuses it
   (`HyprlandService.focusWindow`). The app is matched by window class against the
   notification's `desktop-entry` and app name (`NotifyMatch.js`; `node
   scripts/test-notify-focus.js`, in CI's Offline tests), so an unrelated app turning
   urgent is left alone. Not while the screen is locked.

6. **Tray icons** (owner, 2026-12-20: a click on an open app's icon did nothing). DMS's
   tray (Quickshell's SNI in `libdux-qt-runtime`) does hand the app a token
   (`ProvideXdgActivationToken`) before `Activate`, but many apps do nothing on
   `Activate` while their window is open, or only turn urgent. The same plugin runs
   `/usr/libexec/oni-blue/tray-focus`: `dbus-monitor` on the session bus for
   `org.kde.StatusNotifierItem.Activate` only, then after 0.6 s (an app that raises itself
   has done so) it prints the app's window if it isn't focused, and the plugin focuses it
   (`HyprlandService.focusWindow`: its workspace and screen come along). The app's window:
   the icon's bus owner (`GetConnectionUnixProcessID`) or a child of it (Steam's
   webhelper), else the same `app-flatpak-*.scope` (Flatpak apps reach the bus through
   `xdg-dbus-proxy`), else a class equal to the icon's `Id`/`Title` (Electron's
   `<App>_status_icon_N` loses its suffix; Chromium's `chrome_status_icon_N` says
   nothing). Never a parent: the terminal that started an app isn't the app. No window
   (hidden to the tray), or already in front: nothing moves, and the app does what it
   does (a new window gets focus by itself). `tray-focus --selftest` (the build runs it)
   checks the rules; `tray-focus --pick BUS PATH` shows the choice for one icon now,
   moving nothing.
   Cost: about 8 MB (PSS) per signed-in account for the helper and 0.3 MB for its
   `dbus-monitor` (VM, 2026-12-20). The plugin starts it again 10 s after it stops.
   VM check: `scripts/vm-checks/run.sh trayfocus` (a test app whose click does nothing;
   with the helper stopped, the same click leaves you where you are).

The popup's body click stays DMS's default (owner, 2026-12-15): it expands long text,
else runs the first action. `notificationPopupBodyInvokesAction` is left alone.

Not ours to fix (upstream, not patched; tell the owner):
- Quickshell doesn't send `ActivationToken` (quickshell-mirror/quickshell,
  `src/services/notifications`). With it, the plugin wouldn't be needed.
- DMS does nothing for a notification with no actions; the popup just closes.
- History restored after a DMS restart has no live notification behind it, so its
  buttons can't reach the app.
- An app that already quit can't answer. Flatpak apps using the portal are started
  again by the portal (`xdg-desktop-portal-gtk`), and their new window gets focus.
- DMS's duplicate filter (`notificationDedupeEnabled`, on) drops a notification with the
  same app, title and text within 5 s and keeps the first; its buttons still reach the
  app under the first one's id.

Checks: `build.sh` greps the setting, the rule and the plugin. Users win: their
`hyprland.lua` and DMS's window rules load after ours, and the plugin can be switched off.

## Steam: Big Picture full screen

Hyprland takes a full-screen window out of full screen when another window opens on
its desktop (`misc.on_focus_under_fullscreen`), so a game started from Big Picture left
Big Picture as a window after it quit. `hypr/rules.lua` (owner, 2026-12-03):

- The rule `oni-steam-big-picture` (class `steam`, title `Steam Big Picture Mode`) opens it
  full screen. A DMS window rule of the person's loads later and wins.
- A `window.close` hook: when the last other window on Big Picture's desktop closes, Big
  Picture goes full screen again. It never takes full screen from a window still open (a
  game whose launcher closes keeps the screen), and touches no other app.
- Check: `scripts/vm-checks/run.sh bigpicture` (stand-in GTK windows with Steam's class and
  title). If Steam renames the window, `hyprctl clients` shows the new title.
- The rule `oni-games` (class `steam_app_<id>` from Proton, or `gamescope`): `opaque`, the one
  exception to DMS's window opacity, and `idle_inhibit = "fullscreen"`, because a gamepad
  isn't keyboard or mouse and DMS's idle timer would dim or lock the screen mid-game. The
  same check covers it (`inhibitingIdle`). Native Linux games use their own class and
  aren't matched; most ask for idle inhibit themselves (SDL does).
- Steam's own windows draw their frame and ask for no title bar (Motif hint), which our
  title bar patch reads, so there's no double bar.

## Game controllers (steam-devices)

Steam from Flathub can't add udev rules, and without them it warns "missing permissions
for input devices" and Steam Input can't make its virtual gamepad. The image ships
Fedora's `steam-devices` (Valve's rules, MIT, `packages.txt`, owner 2026-12-03):
`60-steam-input.rules` (gamepads, `/dev/uinput`) and `60-steam-vr.rules`, with `uaccess`,
so only the person at the computer gets them. The trade-off: a program that person runs
with device access can make a virtual keyboard. Bazzite and Bluefin ship the same rules.
It updates with Fedora; the build checks the input rules exist.

## Tray for old X11 apps

- **Apps that start at login wait for the tray** (2026-12-03). uwsm runs XDG autostart
  through systemd (`app-<name>@autostart.service`), in parallel with `dms.service`.
  Electron apps on Wayland (1Password, Discord) look for the tray watcher once, at start,
  and never show their icon if it isn't there yet (the owner's 1Password on hardware).
  `/usr/lib/systemd/user/app-.service.d/50-oni-after-tray.conf` orders every `app-*`
  unit `After=dms.service`, and DMS says it's ready only once its tray watcher and host
  are registered (`core/internal/systemd/notify.go`). Apps started later don't wait: an
  app may start any time after DMS and put itself in the tray, and its icon comes back
  after DMS restarts. Checks: `run.sh tray` (a test StatusNotifierItem app, `sni.py`,
  started long after DMS) and `run.sh trayorder` after a reboot.
- **The proxy's box** (2026-12-03). xembedsniproxy keeps a 32 px X11 window per icon and
  asks for opacity 0 through `_NET_WM_WINDOW_OPACITY`, which Hyprland ignores: a black
  dot sat in the middle of the screen. `rules.lua` → `oni-xembed-container` makes it
  invisible and unfocusable. It must stay mapped, or the icon stops drawing.
- **Java apps** (JDownloader). On Hyprland a Java window stays empty and grey unless
  `_JAVA_AWT_WM_NONREPARENTING=1` (set in `/etc/xdg/uwsm/env-hyprland`).
- **Clicks on Java tray icons** (2026-12-04). Upstream, the proxy sends a click (Direct
  mode) to the icon's top window, but Java listens on a child window inside it (the
  TrayIcon canvas), and a sent X event doesn't reach children: nothing happened (KDE
  498824, unfixed). `build-xembedsniproxy.sh` patches `sniproxy.cpp` to send the press
  and release to the deepest child under the click point, with the button held in the
  release's state. Its `rep()` guards stop the build when upstream changes those lines:
  port the patch, don't loosen them. Verified in the VM with JDownloader: right click
  opens its tray menu, double click brings the hidden window back (JDownloader restores
  on a double click; DMS sends one Activate per click). Without the patch, nothing.
- **JDownloader's tray menu** is a plain window, so Hyprland tiled it across the
  screen: `rules.lua` → `oni-jdownloader-tray-menu` floats it (app-specific: nothing
  else marks it as a menu).
- **JDownloader from the launcher while hidden** stays hidden: Flathub's `jd-wrapper`
  passes `--`, the running JDownloader gets it and logs "Invalid Command", and doesn't
  show itself. JDownloader's behavior, not ours. Use the tray icon (double click).

DMS's tray speaks StatusNotifierItem (D-Bus). Old X11 apps (Wine, Java, some GTK 2/3
status icons) use the XEmbed tray instead and say "no system tray" without a bridge.
KDE's **xembedsniproxy** is that bridge: it takes XEmbed icons in XWayland and shows
them as StatusNotifierItems.

- Fedora ships it only inside all of plasma-workspace, so `build_files/build-xembedsniproxy.sh`
  builds just its folder in a throwaway Containerfile stage (`xembedsniproxy`) and the
  image gets `/usr/bin/xembedsniproxy` plus its licenses in
  `/usr/share/licenses/xembedsniproxy/`. Its libraries (kf6-kcoreaddons, kcrash,
  kdbusaddons, kwindowsystem, about 3 MiB) are in `packages.txt`.
- **Updating:** set `PLASMA_TAG` to Fedora's plasma-workspace version and
  `PLASMA_COMMIT` to what that tag points at
  (`git ls-remote https://invent.kde.org/plasma/plasma-workspace.git refs/tags/vX.Y.Z`).
  When KDE's server refuses the builders (403, 2026-12-22), the same commit comes from KDE's
  GitHub mirror. If the build breaks, check what `xembed-sni-proxy/CMakeLists.txt` now takes from the
  top of Plasma's tree (today `c_ptr.h` and `config-workspace.h`).
- **Runs as** `oni-xembed-tray.service` (user, enabled globally, only in the Hyprland
  session, not for the greeter), after DMS. Check: `systemctl --user status oni-xembed-tray`.
  To turn it off for one account: `systemctl --user mask oni-xembed-tray.service`
  (`disable` can't: it's enabled globally).
- Flatpak apps already reach DMS's tray: `oni-flatpak-tray.service` lets every Flatpak
  talk to `org.kde.StatusNotifierWatcher`.

### Legacy: installs made before 2026-12-02

Earlier images offered Helium, Thorium and Chrome, Edge and Vivaldi from their makers.
The installing code is gone (`helium-setup`, `browsers.json`, `ujust install-helium`,
`install-thorium`, `install-chrome|edge|vivaldi`, `scripts/check-browsers.py`). Only what
an old install still needs stays, each marked `shortcut:` in its file. Delete them when
no install made before 2026-12-02 is left in use.

- **Thorium** (an AppImage in `~/Applications`): `thorium-setup` and
  `oni-thorium-update.timer` keep updating it; `/usr/libexec/oni-blue/thorium` is the
  stable launcher its web apps start through; `ujust remove-thorium`.
- **Chrome, Edge, Vivaldi** from their makers, in `/opt`: `vendor-browser` (update,
  remove, status), `oni-vendor-browsers.timer` and the notice timer, the list
  `vendor-browsers.json`; `ujust remove-chrome|edge|vivaldi`, `ujust browsers`.
- **Helium** (Homebrew): `ujust remove-helium`. Nothing updates it but Homebrew.
- Removing keeps the person's profiles. Nothing reinstalls a removed browser.

## Supply chain (pins and CI rights)

Audit, 2026-12-02. Everything the build downloads is pinned and checked, so an upstream
change can't slip into the OS unseen:

- Homebrew layer: `ghcr.io/ublue-os/brew:latest@sha256:…` in the Containerfile (Renovate
  raises updates). Its shell hooks (`/etc/profile.d/brew*.sh`, `ublue-brew.fish`) are
  edited in `build_files/build.sh` to run only for the account that owns
  `/home/linuxbrew/.linuxbrew`, never for root or another account.
- Starship: `SS_VER` and a sha256 per architecture in `build_files/build-packages.sh`. To update:
  download both `.tar.gz` files of the new release, `sha256sum` them, change all three.
- DMS fonts: a google/fonts commit and a sha256 per file. Same steps.
- Bibata, Phosphor, bcvk: pinned with sha256 (unchanged).
- Hyprland and hyprbars (2026-12-02): `build_files/hyprland-pins.sh` pins Hyprland and
  its libraries to exact COPR builds, and `hyprland-plugins` to a commit (checked with
  `git rev-parse HEAD`). A moved tag can't change the plugin; a pruned COPR build stops
  the build. `.github/workflows/hyprland-pins.yml` opens the update issue weekly.
  Steps: Title bars → Updating the pins.

CI: `.github/workflows/build.yml` calls `image.yml` twice. Pull requests (Renovate's
branches too) get `packages: read`, so no action they run can push an image; main gets
`packages: write`. Checkout keeps no token (`persist-credentials: false`). Only the Sign
step sees the signing key. Renovate waits 14 days before taking a new action release. `hyprland-pins.yml` (weekly)
only reads the repo and writes issues (`contents: read`, `issues: write`). The three
`community*.yml` handle files from strangers: AI tools → Community tools says which may run what.
Signing and the update policy: docs/RELEASES.md → Signing.

nethogs keeps its capabilities, but only `wheel` may run it (0750).

## Image layers (rechunk)

`scripts/rechunk.sh` repacks the built image with `rpm-ostree compose
build-chunked-oci`, run from the image itself. CI runs it right after the build, and
the boot test and publishing use the repacked image. `scripts/build.sh` runs it too
(about 3 minutes; `ONI_RECHUNK=0` skips it), so local tests match what ships.
`scripts/test-vm.sh` skips it by default: the layers change, not what's in them.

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
- **One copy of each image into the builder VM** (ONI-173). The VM sees your podman
  storage read-only (`/run/virtiofs-mnt-hoststorage`, no locks), so `skopeo` reads it as
  an extra image store of an empty store, written as a store spec:
  `containers-storage:[overlay@<empty graphroot>+<runroot>:overlay.imagestore=<host storage>]IMAGE`,
  and copies straight into root's storage. Until then each image went to an OCI folder
  first (gzipped there, unpacked again): two copies. On the host, a 779 MB image took
  7-9 s that way and 3 s in one copy, with the same image ID and layers. The inner
  script prints `copied <image> in N s`. If a skopeo update breaks the spec, the old
  way was `CONTAINERS_STORAGE_CONF` with `additionalimagestores`, copied to
  `oci:<folder>:img`, then from there into `containers-storage:`.
- **Disk space.** The VM's scratch disk (`output/iso/scratch.img`, sparse) grows to about
  60 GB since the apps came on the stick. `make-iso.sh` stops if less than 70 GB is free
  and removes the scratch disk at exit, also after a failure (2026-11-29: a failed run
  left 36 GB behind and filled the host). Each image build leaves untagged layers
  behind; `podman image prune -f --filter until=3h` frees them and keeps the newest
  build's cache.
- The wizard is `installer/files/usr/share/oni-blue/installer/shell.qml`; the root
  backend is `installer/files/usr/libexec/oni-blue/oni-install` (disks / start / finish).
  The backend talks to the wizard in lines: `STEP id text`, `DETAIL text`,
  `PROGRESS pct done total` (bytes on the new disk against the image size),
  `RECOVERY key`, `MOK queued|failed` and `ERROR text`. Any failed command stops it with
  an ERROR naming the command; tool output goes to `/run/oni-install/install.log`
  (bootc's to `bootc.log`).
- **One installer per image** (2026-12-06). The live system on every stick is DX (`IMAGE`,
  it starts on any graphics card); `PAYLOAD` is the image it installs, copied onto the
  stick under its published name (`ghcr.io/onitsoga-labs/<IMAGE_ID>:stable`, from the
  payload's os-release). `installer/Containerfile` writes that name to
  `/usr/share/oni-blue/installer/payload` as its last step, so the live part is the same
  for every image. `PAYLOAD=localhost/oni-blue-dx-nvidia:dev scripts/make-iso.sh` makes
  the NVIDIA installer locally.
- **Graphics note** (Confirm screen): the wizard runs `graphics --json` and reads the
  payload file. When this PC's cards fit another image (`recommend` differs from the
  stick's variant), one line says which and why. The install goes on either way; the
  installed system's login notice offers the switch.
- **Secure Boot** (NVIDIA payloads): `oni-install finish` checks `mokutil --sb-state`
  and `--test-key`, then queues Universal Blue's key (`secureboot_key`, password
  `universalblue`, `--timeout -1`) and prints `MOK queued`. The Done screen then shows
  the three MokManager steps first; the stick card, its auto-restart and Restart wait
  for **Got it** (`doneReady`). French keyboards get a line about the US layout
  (universalblue's a is the Q key on AZERTY). More in Graphics (NVIDIA images) → Secure Boot.
- **CI: `--no-vm`**, on both runners: ARM's have no KVM, and on x86 the builder VM took
  50 to 130 minutes against about 35 without it. The same steps run as root on the machine
  through sudo: root's image storage for this build only is `output/iso/work/storage`
  (`CONTAINERS_STORAGE_CONF`), your storage is read the same read-only way, and
  `output/iso/work` goes at exit (its mounts first). It needs passwordless sudo, so it's
  for CI, not a desktop. Untested outside CI. The x86 runner (Ubuntu 26.04) confines
  bubblewrap, which osbuild runs each step in, so osbuild couldn't mount its image
  storage there ("permission denied", 2026-12-09); `iso.yml` runs bootc-host-setup on
  x86 for its AppArmor exception, which fixes that. What the first ARM builds (2026-12-07)
  needed: the builder runs with `--network host` (the runner's root podman has no bridge
  plugins); podman's database stays in `output/iso/work/libpod`
  (`CONTAINERS_CONF_OVERRIDE`), since the builder's own podman sees the store at
  another path and refuses a database made under this one; the live initramfs may
  carry `nvidia/tegra*` firmware (ARM's drivers for NVIDIA's Tegra chips), never NVIDIA's
  graphics firmware. image-builder's ARM ISO has only an El Torito EFI image, which
  doesn't start from a USB stick; `installer/theme-iso.sh` appends it as partition 2,
  as on x86. No ARM boot test yet. In an emulated ARM PC (`VM_ARCH=aarch64` on an x86 PC,
  no KVM; 2026-12-07, ISO 45.20261207.94) the stick starts, the wizard shows after about
  4 minutes, and the unattended install copies the whole system (7.7 GB). It then stayed
  on "getting it ready to start" (bootc's deploy) until the 2.5-hour limit stopped it at
  136 minutes, so a finished ARM install and its first start are untested. Emulation is
  many times slower than a real ARM PC; a real one is the test that counts.
- Steps: Welcome, Disk, Account, Style, Wallpapers, Internet, Apps (the stick's apps, then
  Browser, only with internet), Privacy, Install (owner's order,
  2026-11-29). One screen per topic; page numbers in `shell.qml`: 0 welcome, 1 disk,
  2 confirm, 3 account, 13 style, 7 wallpapers, 9 internet, 12 apps, 10 browser,
  8 privacy, 4 installing, 5 done, 6 error. The step bar is built from a
  list of steps and their pages (`stepsRep.steps`). The copy starts at "Erase and
  install", so everything after Disk happens while it runs; nothing before the
  Internet screen needs the internet (wallpaper previews and time zones are on the
  stick). Account → Style → Wallpapers → Internet → Apps → Browser → Privacy use Next; Install is on
  the Privacy screen.
- **Lists the computer fills** (owner 2026-12-02): anything whose length depends on the
  machine scrolls in a fixed box, so a PC with many disks or networks never pushes the
  rest off the screen. Disks: three rows, then scroll (`diskFlick`). Wi-Fi: five rows.
  Time zones: a list. The language and keyboard pop-ups are as tall as the screen
  allows, then scroll. A focused row (Tab, arrows) scrolls into view. New lists: the same
  `Flickable` + `ScrollTrack` pattern.
- **Disk cards** (owner 2026-12-02): each disk says what it is and what's on it, so
  people pick the right one. `oni-install disks` adds `media` (nvme, ssd, hdd, usb, sd,
  virtual), `parts`, `systems` (windows: its reserved MSR partition or BitLocker; macos:
  APFS or HFS+; linux: ext4, btrfs, xfs or LVM; encrypted: LUKS; files: NTFS or exFAT
  without Windows) and up to three partition `labels` people gave (not EFI, root and the
  like). The card shows "NVMe SSD · 1.0 TB · /dev/nvme0n1" and tags: "Has Windows" in
  amber, labels in quotes, or Empty. Tests: `scripts/test-autoinstall/run.sh` (disks:).
- **Account** (page 3) has two columns (owner, 2026-12-03, so it never shrinks): name,
  username, password, PIN and computer name on the left; on the right "How it will look"
  (the login screen) and the picture grid under it.
- **Account picture** (page 3, owner 2026-12-02). A grid four rows high, four across,
  that scrolls, 64 px pictures (`GridView`, arrows move the pick like radio buttons; a
  click; Shuffle), and the same picture in "How it will look". The list
  is read at run time from `/usr/share/oni-blue/avatars/avatars.json` (`{id, family,
  name}`, in order; `build_files/render-icons.sh` renders `branding/avatars/*.svg` to
  512 px PNGs there), never written into the wizard, and each picture's accessible name
  is its `name` through `i18n.tr`. A random one starts picked each run (not with test
  answers). Pictures are drawn round with a `Canvas`, not `ClippingRectangle`: that needs
  shaders, and software drawing (safe graphics, the offscreen test) shows nothing. `Face`
  makes a new `Canvas` for each picture (a `Repeater` on `[pic]`): one `Canvas` told to
  load another picture missed fast changes and kept the old one.
  `account.json` gets `avatar` (an id, or empty). `finish` (`avatar_for`) checks the id
  against the installed image's `avatars.json` and its PNG, copies it to
  `/var/lib/AccountsService/icons/<user>` (0644) and sets `Icon=` in
  `/var/lib/AccountsService/users/<user>` (0600, other keys kept), which DMS
  (`freedesktop.accounts.getUserIconFile`) and the login screen read; setfiles labels the
  folder (`accountsd_var_lib_t`). An unknown id gives no picture and never stops the
  install. Not privacy-related: nothing leaves the computer.
- **Your style** (page 13, ONI-179, owner 2026-11-30; reworked 2026-12-02), right after
  Account. Two columns. Left: "Where are you coming from?" (Windows, Mac or GNOME in one
  row; Windows starts picked, owner 2026-12-03; "Something else" was removed, owner
  2026-12-04), then a blue group "Comes with
  your pick" with the switches a preset sets (`OptRow`). Each row shows pills for the
  presets that turn it on; the pill of the current pick lights up.
  - Touchpad natural scrolling (`naturalPick`): on with Windows, Mac and GNOME.
  - Mouse wheel natural scrolling (`mousePick`): on with Mac only.
  - "Use ⌘ in apps, like a Mac" (`cmdCopyPick`): always shown, on with Mac, greyed out
    with the other picks (it needs the Mac keys).
  Each switch follows the pick until the person flips it; a flip is kept across later
  picks. Both scroll switches apply live in the installer session (`hyprctl eval`,
  `input.natural_scroll` and `input.touchpad.natural_scroll`). Right: Light or dark (two
  tiny desktops drawn in QML, Dark starts picked), then "This computer": "My screen has
  a notch" (`screenNotch`, off to start with; owner 2026-12-01: "a handle for the notch",
  not full notch support), RAM saver and the terminal logo. Nothing here is
  privacy-related, so no PrivacyNote.
  The wizard's header always sits 80 px from the top (`topMargin: 80`), room for the
  tallest MacBook notch (about 74 px at 1x), so the wizard needs no question of its own.
  `account.json` gets `light`, `from`, `scroll` (a Presets scroll style from the touchpad
  switch: off gives `default`; on gives `mac` with the mouse switch on, else `gnome` for
  GNOME and `windows` for the rest), `mousenatural` (`1` or empty), `cmdcopy` and `notch` (`1` or empty). Window buttons are always on the right (owner,
  2026-12-03: no left option anywhere, it wasn't consistent across apps). For `notch`, it changes `barConfigs[0]` in DMS's `settings.json` once: `centerWidgets`
  becomes DMS's own `spacer` widget (`size` 400; its width is a stepper in DMS → Bar →
  Widgets), `clock` and `weather` go to the start of `leftWidgets` (before the desktops),
  and the other center widgets (PC stats, music) to the start of `rightWidgets` (owner,
  2026-12-03). If DMS renames the spacer or its
  `size` key (`BarWidgetDefaults.js`), fix the jq in `finish` and its test. It seeds DMS's own `isLightMode` in
  `~/.local/state/dms/session.json` (DMS's light/dark switch changes it later), DMS's
  `touchpadNaturalScroll` and `mouseNaturalScroll` in `settings.json` (once, so a mix no
  preset has, like mouse on and touchpad off, still lands; the marker then says
  `scroll=default`, or `windows` for touchpad on and mouse off with Mac) and,
  unless all of it is Oni Blue's default, writes the Presets marker
  `~/.local/state/oni-blue/presets-pending` (`keys=… gestures=… scroll=… cmdcopy=on|off`),
  which the first login applies through DMS and deletes (see Presets). When a style's
  keys change, update its short line in `fromChoices`.
- **Apps on the stick** (owner, 2026-11-29, ONI-125). `installer/build.sh` installs
  `flatpaks.list` from Flathub into a Flatpak installation of its own,
  `/usr/share/oni-blue/flatpak` (`FLATPAK_SYSTEM_DIR`), on the installer image only, and
  fails if an app is missing. About 5 GB installed, about 1.7 GB more on the ISO: the apps use several
  GNOME runtime versions, each with its Mesa (GL) extensions. `oni-install start`
  copies it (`cp -a`, hard links kept) to the stateroot's `var/lib/flatpak` after bootc
  (step `apps`, shown as part of "Copy Oni Blue" since 2026-12-03); a failed copy only logs, and first boot downloads
  instead. Right after the copy it labels them for SELinux (`setfiles -r` on the
  stateroot; the stick's copy has no labels, about 6 s). The apps keep Flathub as their
  source, so `oni-flatpak-update.timer` and Bazaar update them. Silverblue's
  `flatpak-add-fedora-repos.service` still adds Fedora Flatpaks at first boot (the copy
  has no `.fedora-initialized`).
- No Apps screen (owner, 2026-12-03): it only listed the stick's apps, which are copied
  either way. ArtCraft was an option there from 2026-11-29 to 2026-12-02, then its source
  was in Bazaar until 2026-12-14 (Privacy defaults → ArtCraft). Old answer files with
  `artcraft` still work; the key is ignored.
- Words on every screen are for someone who has never installed a system: short, plain,
  say what happens and what they can change later. Keep that when you add text.
- Every screen ends with one short "change later" line (`Later`: a sliders icon, muted
  text) that names where to change it: Settings, the Your Style app, the Wallpapers app,
  Bazaar, the bar or `ujust privacy`. A choice that can't be undone gets `Later { final:
  true }` (a lock icon, cream text) instead: the disk's encryption, and the username.
  When a place named there moves, fix the line in all languages.
- The Internet screen (page 9, owner 2026-11-29) is optional: Skip, or Next once
  online. It shows whether a cable is connected (`nmcli -t device`, checked every few
  seconds until the install starts) and lists Wi-Fi networks (`nmcli device wifi
  list`, strongest first, one row per name, all of them) in a box five rows high that
  scrolls (wheel, drag or the scroll bar; a row reached by Tab scrolls into view). Joining sends `{"ssid","password"}` to
  `oni-install wifi` in a file in `$XDG_RUNTIME_DIR` (removed at once), so the password
  is never on sudo's command line or in the journal; the backend runs `nmcli device
  wifi connect` and turns its errors into plain words. `finish` copies every Wi-Fi
  network saved in the live session (`/etc/NetworkManager/system-connections/*`,
  `type=wifi`, mode 600) into the new system, so first boot is online. Work (802.1X)
  networks aren't offered there; set them up after installing. A hidden network can be
  joined only from a QR code (`H:true`; `oni-install wifi` adds `hidden yes`).
- Wi-Fi QR scan (owner, 2026-12-03): "Scan a QR code" shows next to "Look again" when
  `oni-qr-scan check` finds a PipeWire `Video/Source` node or a `/dev/video*` camera
  (checked each time the page opens). The scan takes the list's place: the camera's
  picture (mirrored) and a hint. `oni-qr-scan scan` runs as the live user, never root.
  It's one GStreamer pipeline. First `pipewiresrc target-object=<node>`, the camera
  WirePlumber ranks first (an IR face camera ranks lower), so libcamera cameras (Intel
  IPU) work. It must name the node: without it PipeWire says "target not found" and the
  camera never opens (the 2026-12-03 USB test). If PipeWire gives no picture, it falls
  back to `v4l2src` on each camera's first `/dev/video*` node (UVC cameras). zbar's element reads codes; 640 px JPEG frames go to a folder in
  `$XDG_RUNTIME_DIR`, at most 12 a second and 4 at a time, deleted when it stops. A
  `WIFI:` code fills in the network and its password and joins at once. Another kind of
  code says "isn't a Wi-Fi code". Leaving the scan or the page stops the camera. The
  parser handles `\` escapes, quotes and any field order. `oni-qr-scan selftest` checks
  it, and `installer/build.sh` runs it, with `gst-inspect-1.0 zbar` and `pipewiresrc`.
  The zbar element comes from `gstreamer1-plugins-bad-free-zbar`, installed only on the
  live USB.
  - **Fast start (owner, 2026-12-04):** the wizard runs `check` as soon as it opens, not
    only on the Internet page. With a camera, `check` also runs the scan's pipeline once
    on a test picture, so GStreamer's plugin list and every part the scan uses are read
    off the slow USB stick before anyone clicks. The camera stays off: turning it on
    early would light it without the person asking (privacy rules). The camera's own
    wake-up still takes what it takes. `scan` writes "opening … after N s" and "first
    picture after N s" to the wizard's journal (`journalctl --user -u oni-installer`),
    so a slow camera shows where the time goes.
  - **Preview shape:** both resizes set `pixel-aspect-ratio=1/1`. With only a width,
    videoscale keeps the height and changes the pixel shape, and JPEG drops that, so a
    1280×720 camera gave 640×540 previews and faces looked squeezed (2026-12-04).
    `selftest` checks that a 16:9 test picture comes out 640×360.
  - To try it without a camera, set
  `ONI_QR_SOURCE="filesrc location=code.png ! pngdec ! imagefreeze"`.
- There is no browser screen (removed 2026-12-02): the image ships GNOME Web and a
  person adds others in Bazaar. The Internet screen says it's optional and that apps
  come with the installer. The Privacy screen no longer lists a browsers choice.
- After the account page comes the Wallpapers screen (page 7). Oni Blue's own set
  (`"always": true` in `index.json`) always comes along and isn't shown (owner,
  2026-11-29). The screen offers only the extras: every one starts picked, with
  switches for all, the dark ones, the light ones and each style, and a tile per
  picture. Leaving out every extra is fine. `finish` copies the own set and the kept
  extras from the live system into the new home folder (see Wallpapers).
- The Privacy screen (page 8) has two columns (owner, 2026-12-03): the weather on the
  left, the sharing switches on the right. "Also in setup" is one row under both, its
  cards two across, in line with the columns (owner, 2026-12-03); a lone card takes
  the whole row. It asks about the weather
  (find my city once / type a city / no weather). "Find my city once" starts picked (owner's call,
  2026-11-29; the sharing switches stay off). Nothing is sent until the person presses
  the glowing "Find my city now" button (owner, 2026-12-02); its PrivacyNote and "Don't
  want this? Choose Type a city or No weather." sit right under it. The press runs
  `oni-install place <lang>` once: BeaconDB, then Nominatim for the name, rounded to about
  100 m. The screen shows "Found: …" with Change (to a typed city); offline or no answer,
  it switches to typing a city. Install stays off until the city is found or another
  option is picked (owner, 2026-12-02; the screen says "Press Find my city now, or pick
  another option"); only a test install (`root.auto`) may send `location` without a place,
  for `finish` to look up. `finish` writes the answer
  into the new account's DMS files with jq: `weatherEnabled` in `settings.json`, the place
  (`weatherLocation`, `weatherCoordinates`) in `session.json`. No GeoClue agent; a test
  install without a found place looks it up in `finish`, and turns weather off if that
  fails too.
- Night light follows the same answer (owner, 2026-11-30; no new question). `finish`
  calls `night_place`: for a city it asks Open-Meteo's geocoder with DMS's own weather
  query (`count=1`, so night light and the forecast pick the same place); for "Use my
  location" it asks BeaconDB once, as GeoClue does (nearby Wi-Fi from `nmcli`, skipping
  `_nomap` networks, and the internet address). An answer writes DMS's location mode in
  `session.json`: `nightModeAutoMode: "location"`, `latitude`, `longitude`,
  `nightModeLocationName`, `nightModeUseIPLocation: false`. No weather, offline (curl
  fails at once), several matches (the first wins), no match, or a captive portal's page:
  nothing is written, and /etc/skel's time mode (18:00 to 06:00) stays. It runs in a
  subshell with no ERR trap and 8-second timeouts, so it never stops the install. The
  log says `night light: follows the sun (city)` or `night light: 18:00 to 06:00 ...`,
  never the place. Test it with a fake home: `output/vmshare/check-nightlight.sh` runs
  the same function in the VM; in a container, `sed` the function out of `oni-install`.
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
- Icons: Phosphor Duotone, from the font the OS image already has
  (`/usr/share/fonts/phosphor`, pinned in `build_files/build-packages.sh`). `root.duo` in
  `shell.qml` maps each icon's name (as on phosphoricons.com) to its two code points: the
  soft fill (drawn at 20%) and the outline. To add one, take both from Phosphor's
  `src/duotone/style.css` at the pinned version (`:before` is the fill, `:after` the
  outline). Pieces: `Icon` (one icon), `Badge` (an icon in a soft circle), `Tick` (a
  small Phosphor Bold check), and an `icon` property on `Title`, `Label`, `Labeled`,
  `Chip`, `Btn` (`icon` before the text, `iconAfter` after it) and `ShareRow`. The step
  bar is icons in circles; the step you're on shows its name, the others on hover. Owner
  (2026-11-30): icons wherever they fit.
- Test the wizard's look without building an ISO: copy `shell.qml` and `OniMark.qml`
  (the real file, not the link), swap `PanelWindow` for a `FloatingWindow`, and run it
  in the installer image with `QT_QPA_PLATFORM=offscreen qs -p shell.qml` (it has the
  wallpaper list). The window itself can't be grabbed offscreen ("item has no QML
  engine"): `grabToImage` the `header`, `pages` and `footer` items and stitch the PNGs,
  or wrap the window's children in one `Item` (with a night `Rectangle` first) in the
  copy and grab that: then the drop-down lists show too. The grab is asynchronous, so
  wait a second before changing the page again. Mount the wizard's words in too
  (`installer/translations` and `system_files/usr/share/oni-blue/i18n/OniI18n.qml` as
  `installer/OniI18n.qml`) when the image predates them.
- Languages (ONI-165): every word goes through `i18n.tr()`, a language button on the
  welcome screen switches it, and the picked language becomes the installed system's
  language. See Translations → The installer wizard.
- **Unattended test install** (tests only, ONI-173). `VM_AUTOINSTALL=scripts/autoinstall.example.json
  scripts/run-vm.sh` boots the ISO on a new empty target disk and installs with no
  typing; after the restart, the installed system logs the account in to Hyprland.
  - Trigger: QEMU's fw_cfg file `opt/oni-blue/autoinstall` (`-fw_cfg
    name=...,file=answers.json`), read by `oni-install autoinstall` (root) from
    `/sys/firmware/qemu_fw_cfg/by_name/opt/oni-blue/autoinstall/raw` (it loads
    `qemu_fw_cfg` if needed). Only whoever starts the VM can set it: not a USB stick,
    not a disk, not the network, and real computers have no fw_cfg. A kernel argument
    was ruled out: anyone can edit it on a stick's boot menu. The shared folder was
    ruled out: it needs a mount, and a disk could carry the same file. Nothing on the
    published ISO changes; without the fw_cfg file the wizard waits for a person.
  - Answers (`scripts/autoinstall.example.json`): `disk` (must be one the Disk screen
    lists), `encrypt`, `username`, `password` (also the disk password, as in the
    wizard), `fullname`, `hostname`, `timezone`, `keymap`, `weather` and
    `weathercity`, `walls` (`"all"` or a list of ids), `light`,
    `from` (windows, mac, gnome or default), `naturalscroll` (touchpad) and `mousenatural`
    (mouse wheel) (left out: follow `from`; an old `tbleft` is ignored),
    `cmdcopy`, `notch`, `lang` (a DMS language code, or `""`/`en` for none: the language button),
    `avatar` (an id from `avatars.json`; left out: no picture, so a test install is the
    same every time),
    `countme`, `brewanalytics`, `netcheck`, `serial`, `autologin` and `reboot` (these three
    default to true), `unlock` (`password`, `pin` or `tpm`; `pin` and `tpm` need
    `encrypt`. Left out: `pin` when `encrypt` is true and a `pin` is given, as the
    wizard starts; else `password`) and `pin` (4 to 12 digits, for `pin` and `tpm`). `fastfetch` (the terminal logo, default true; false
    leaves `~/.config/oni-blue/fastfetch-off`).
    Everything privacy-related is off unless the file says so; weather defaults to
    off here (the wizard starts on "Find my city once"). Bad answers are refused whole,
    with the reason in `/run/oni-install/autoinstall.log` and the journal.
  - The wizard (`shell.qml`, "Unattended test install" block) asks `autoinstall` at
    start. With answers it waits about 8 s for the disk, wallpaper and browser lists
    and the network check, sets what each screen would, then calls the same
    `confirmErase()` and `install()`. So `finish` gets the same `account.json`. It
    restarts 5 s after the Done screen. It shows no text of its own; its log lines
    (`autoinstall: ...`) are English, in the live session's journal.
  - Test-only extras, like `scripts/make-disk.sh` disks (`scripts/vm-test-layer/`), and
    only when the fw_cfg answers are there and valid: `oni-install start` adds the
    serial login (`console=ttyS0,115200n8 console=tty0`, `ttyAMA0` on ARM), and
    `finish` adds greetd's automatic login (`[initial_session]` in
    `/etc/greetd/config.toml`, Hyprland through uwsm) for the account, then labels it.
    `scripts/vm-exec.sh` and `scripts/vm-checks/run.sh` then work on the installed
    system (login from the answers, oni / oni in the example). A normal install never
    gets either.
  - With `"encrypt": true` the installed system asks for the disk password at boot:
    type it in the VM window. The example file doesn't encrypt.
  - The VM keeps the ISO after the restart; the disk boots first through the "Oni Blue"
    boot entry `boot_setup` makes. If the ISO ever boots again with the same fw_cfg,
    it installs again.
  - Offline test, no VM: `scripts/test-autoinstall/run.sh` (about 45 s). It checks the
    backend's answers on the host, then runs the real `shell.qml` offscreen in the
    installer image with a fake sudo/backend: with answers it must hand `finish` the
    expected `account.json` and restart; without, it must touch no disk.
- Known traps, already handled:
  - The copy (`bootc install to-filesystem`) writes each image layer to a temporary
    file before it goes to the disk, in `$TMPDIR`, else `/var/tmp`. In the live system
    `/var/tmp` is the root overlay in `/run`, a tmpfs of 20% of the RAM (1.6 GB with
    8 GB). A test ISO of an image that wasn't repacked (`ONI_RECHUNK=0`) has a 2 GB layer
    and failed there with "no space left on device" (VM, 2026-12-08). The published
    image's biggest layer is 531 MB compressed, more unpacked, so a PC with 4 GB would
    fail the same way. `TMPDIR=/tmp` wasn't enough: the copier (containers/image, through
    bootc's image proxy) ignores `TMPDIR` and always uses `/var/tmp` for its
    `container_images_*` files. It failed for someone in UTM on a Mac (4 GB, UTM's default,
    2026-12-09), and in a 4 GB VM with the 45.20261210.111 ISO. So for the copy
    `oni-install` binds `/tmp/oni-copy` over `/var/tmp` (`/tmp` is its own tmpfs, 50% of
    the RAM) and undoes it afterwards, also when the copy fails. It turns off only swap on
    the target disk now, not the live system's zram, which backs `/tmp` when memory runs
    short. The fixed installer finished in that 4 GB VM in 330 s, even with no swap at all.
    Test: `VM_RAM=4G VM_ISO=<ISO> scripts/run-vm.sh --iso`; on its text console, `sudo
    /usr/libexec/oni-blue/oni-install start /dev/vda` runs the disk and copy steps alone.
  - The thrash guard (Low memory) is off on the stick: `installer/build.sh` links
    `/etc/tmpfiles.d/oni-blue-mglru.conf` to `/dev/null`. The copy goes through `/tmp`,
    which is RAM, and on a small PC a slow copy beats one the kernel stops halfway.
  - The builder's work folder must be on a real disk
    (`-v …/osbuild:/var/cache/image-builder/store`). Overlay-on-overlay fails when it
    copies the OS image into the ISO.
  - image-builder runs its ISO steps inside the installer image, so that image
    carries squashfs-tools, xorriso and isomd5sum (`installer/build.sh`).
  - `--anaconda` needs `--force-repo` (the builder only knows Fedora's OS names).
  - `bootc install to-filesystem` leaves the new root mounted read-only. The finish step
    remounts it read-write before it adds the account.
  - SELinux labels: `setfiles -r ROOT` needs real paths. In the live session `/mnt`
    links to `/var/mnt`, and with the link it labels nothing ("Not a directory", exit
    255). Until 2026-11-29 that went unseen (output to /dev/null) and the stick's apps
    landed unlabeled (`unlabeled_t`, kmscon denied). Now `realpath` and the log.
  - The ESP's mount point `/boot/efi` (a folder on the `/boot` file system) is labeled
    `boot_t` with `chcon` before the ESP is mounted on it. Once the ESP covers it, no
    relabel reaches it: it stayed `unlabeled_t`, and systemd-logind was denied a
    `getattr` on it at every start (found 2026-11-29).
  - GRUB on the stick reads the kernel and the live initramfs before anything else
    shows: about a minute at USB 2 speed when the initramfs was 264 MB (107 MB of it
    NVIDIA firmware). `installer/build.sh` leaves graphics drivers and network out of it
    (the splash uses simpledrm until the live system loads the real driver) and fails
    the build past 160 MB. While GRUB reads, each entry prints "Starting the installer"
    in GRUB's text window (`starting.cfg` from `render-grub-theme.py`, run by
    `theme-iso.sh`). That window is an opaque black box GRUB sizes to at least 80 x 24
    characters of its font, and Fedora's signed GRUB has no `background_image` or
    `background_color` command: text through `echo` is all it can show. Test a slow
    stick with `VM_ISO_MBPS=5 scripts/run-vm.sh --iso` (and a fresh VARS file so the
    ISO boots first).
  - Done screen: `oni-install unplug-watch` finds the stick under `/run/initramfs/live`
    and starts a watcher from a copy of bash in `/run` (bash builtins only: once the
    stick is out, nothing on it can be read). When the stick's `/sys/class/block` entry
    goes, it restarts with sysrq (emergency sync, then reboot); the new disk is already
    synced and closed. The wizard sees the same thing in `/sys` and shows "Restarting".
    A DVD or a VM's disc prints `STICK none` and the screen keeps its Restart button.
  - Install times (owner, 2026-12-02): the Install time pill counts only while the copy
    runs or the finish step works, so it pauses while Oni Blue waits for the person. The
    Done screen puts the recovery key, then the stick, on the left and `Times` in a card
    on the right, with a smaller mark (owner, 2026-12-03). `Times`: start to finish in
    large type on its own, then two bars on
    one time line, "Oni Blue" (copy, an outlined "waiting for you" gap, finish) and "Your
    choices" (during the copy, after it), each part with a hover tip. The line under it
    says what the choices added: only the time after the copy ended (zero if Install came
    first). Everything counts from the copy's start (`tCopy0`; owner 2026-12-03): before
    it nothing runs, so the disk screens aren't counted.
    The clocks are seconds on the wizard's own `tick`, not `Date.now()` (the wall clock
    jumps when the time syncs); `tChoices0` is set when the person leaves the welcome
    screen. A failed copy and Try again start Oni Blue's times over; the choices keep
    counting. Right to left, time runs right to left.
  - The installed system is `ostree/deploy/<stateroot>/deploy/<checksum>.<n>`. Look for
    exactly that; a loose "any folder under deploy/" also matches `<stateroot>/var/cache`.
  - `/proc`, `/sys` and `/dev` are bound into the new system with `--rbind` and then
    `--make-rslave`. Without rslave, unmounting them also unmounts the live system's
    `/dev/pts` (sudo then fails with "unable to allocate pty").
  - The live session doesn't start DMS or the start-up screen (owner, 2026-11-29: keep
    it light; the installer covers the whole screen anyway). "Try Oni Blue first"
    starts both with `systemctl --user start`, opens the welcome guide
    (`/usr/libexec/oni-blue/welcome`) once DMS answers `dms ipc` (up to 40 s), then
    closes the installer; the "Install Oni Blue" app opens it again.
    `oni-welcome-guide.service` stays as it is. `installer/build.sh` checks that the
    app's icon (`oni-blue-install.svg` in hicolor) and its `Icon=oni-blue-install` line
    are there, and refreshes the hicolor icon cache.
  - The live session has no login screen: `installer/build.sh` turns greetd off (it
    would take tty1). tty1 logs `liveuser` in (a `getty@tty1` drop-in;
    `kmsconvt@tty1` is masked, because Fedora's kmscon owns tty1 otherwise) and
    `/etc/profile.d/oni-live.sh` starts Hyprland with `uwsm start -g -1` (no
    `uwsm check may-start`: it waits for the whole boot and said no on a laptop,
    leaving a bare login prompt). The script shows "Starting Oni Blue...", starts the
    desktop again if it closes, and after three quick failures prints help (the
    "safe graphics" menu entry) and the log path. Before 2026-12-01 the image had GDM:
    with its auto-login it held the boot splash for 10 s before it counted a
    non-GNOME session as started, and in the live boot it then opened its own login
    screen and Hyprland crashed ("CBackend::create() failed"). Starting Hyprland
    before the splash quits fails too (DRM "Permission denied"). Installed systems log
    in at greetd's login screen, after the splash (greetd starts after
    `plymouth-quit-wait.service`).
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
- **No text flash at shutdown.** The same `sed` starts uwsm through
  `systemd-cat -t uwsm`. uwsm prints "Selected compositor ID" and "Created unit…"
  lines; on the login screen's console they showed for a moment at every shutdown,
  between the desktop closing and the shutdown animation. They are in the journal now
  (`journalctl -t uwsm`). The test-only auto-login (`oni-install`, `vm-test-layer`)
  uses the same command.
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
  there; test the backdrop by stopping the login screen (`systemctl stop greetd`) from a
  text console.
- **The start-up screen.** `oni-startup-screen.service` (user, Hyprland only) runs
  `qs -p /usr/share/oni-blue/startup/shell.qml` next to DMS: a night overlay with the
  mark turning (OniMark `cycle`), "Starting your desktop" (first login: "Setting up
  your desktop" and a line about apps being added; the live USB, which has
  `/usr/libexec/oni-blue/oni-install`: "Getting the installer ready"). The mark fades in after 0.6 s, so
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
- **Downloads wait for the internet.** The Flathub apps wait with
  `nm-online` instead of giving up.
- **A notice while apps download.** `flatpak-install` writes how it's going to
  `/run/oni-blue/apps` (`waiting N`, `installing N`, `done N` or `retry N`; nothing
  when there's nothing to download). `oni-apps-status.path` (user, global) runs
  `/usr/libexec/oni-blue/apps-status` when that file changes, and the `.service` runs it
  at login: one `notify-send` per state per session. At login it runs before DMS can
  show notices, so the unit is `After=dms.service` and the script waits for
  `org.freedesktop.Notifications` on the bus; a state counts as shown only once
  `notify-send` succeeds. The welcome guide reads the same
  file (Apps chapter). Owner's laptop, 2026-11-29: first boot was offline and the
  apps were silently missing; this says why.
- **Not on the login screen.** The login screen runs as its own user (`greeter`, uid
  880) with a user manager, so `systemctl --global enable` units start there too.
  Every `oni-*` user unit with an `[Install]` section has `ConditionUser=!greeter` (the
  build checks it). Not a group: `dms-greeter sync` adds people to the `greeter` group.
  Found 2026-11-29 under GDM: the app notice showed on the login screen.
- **The list of included apps.** `flatpaks.list` (Flathub) and `packages.txt` (RPM).
  When one changes, update the welcome guide's `HAVE` list in `guide.js`, the table in
  `docs/GUIDE.md` → Already on your computer, and `docs/FEATURES.md` → Apps.
- **Apps from the stick.** The installer copies the Flathub apps into
  `/var/lib/flatpak` (Installer ISO → Apps on the stick). `flatpak-install` counts an
  app that's already installed as done, so with all of them there it exits at once,
  with no internet and no notice. It still installs what's missing: an app a later OS update adds to
  `flatpaks.list`.

## Login screen

Since 2026-12-01 (ONI-126) the login screen is DMS's own greeter (`dux-greeter`, from the
Dux COPR, same version as `dms`) under greetd (Fedora). Before, it was GDM, which is
GNOME Shell, so the whole GNOME desktop stayed in the image. `build-packages.sh` removes it
(`gdm`, `gnome-shell`, `mutter`, `gnome-session`, `gnome-control-center`, `nautilus`,
`ptyxis` and the rest, plus what only they needed) and checks they're gone. Kept:
`malcontent-libs` and `libtinysparql` (Flatpak and GTK need them), `accountsservice`,
`gvfs`, `gsettings-desktop-schemas`. `oo7` (the keyring), `xdg-desktop-portal-gtk` and
`pam_oo7` came in, because only GNOME pulled the old ones in.

- **Files.** `/etc/greetd/config.toml` (ours, `/etc`, so it's the computer's own after
  install): `vt = 1`, `user = "greeter"`, `command = "/usr/bin/dms-greeter --command
  hyprland --cache-dir /var/cache/dms-greeter -C /etc/greetd/dms-hypr.lua"`. The build
  enables `greetd.service` (the `display-manager.service` alias) and checks the line.
  Never `dms-greeter enable` at build: it writes the file its own way and keeps a backup.
- **Users.** `/etc/sysusers.d/dms-greeter.conf` and `greetd.conf` pin `greeter` to 880
  and `greetd` to 881 (same names as the packages' own files, so ours win). Dynamic
  ids would differ per build and leave `/var/cache/dms-greeter` with an old owner after
  an update. `build-packages.sh` runs `systemd-sysusers` on them before the install.
- **Keyboard.** DMS's greeter has no layout setting; it runs its own Hyprland.
  `oni-greeter-keyboard.service` (system, before greetd, every boot) runs
  `/usr/libexec/oni-blue/greeter-keyboard`: once, it writes `/etc/greetd/dms-hypr.lua`
  with the layout from `/etc/X11/xorg.conf.d/00-keyboard.conf` (`localectl`), else the
  installer's `/etc/vconsole.conf`, else `us`. It never rewrites that file; edit it as
  root. Every boot it adds `-C` back if `dms-greeter sync` wrote the command line
  without it. With `-C`, the greeter's own base settings aren't loaded, so the file sets
  `DMS_RUN_GREETER` itself. The build tests the helper on a fake folder.
- **No Hyprland notices.** The file loads `/usr/share/oni-blue/hypr/greeter.lua` (ours,
  updates with the OS): `ecosystem.no_update_news` and `no_donation_nag`, so Hyprland's
  "updated" screen never shows before login (owner, 2026-12-02). A file written before
  that line existed gets it appended once; nothing else in it changes.
- **The look.** Out of the box the login screen looks like a new account's desktop:
  `/usr/lib/tmpfiles.d/oni-blue-greeter.conf` links `/var/cache/dms-greeter/settings.json`
  and `session.json` to `/etc/skel`'s DMS files, and `colors.json` to
  `/usr/share/oni-blue/greeter/colors.json`. `build.sh` makes that file with
  `dms matugen generate` from the default dark wallpaper (as `nobody`: matugen refuses
  root). tmpfiles' `L` never replaces a file that's there, so the person's own sync wins.
- **No weather before login (2026-12-20).** The greeter starts its weather fetch once
  `settings.json` has loaded, without waiting for `session.json`, so until then it has
  DMS's default place (New York, `SharedSessionSpec.js`) and asked Open-Meteo for it,
  showing the PC's address (`GreeterContent.qml` `initWeatherService`, greeter 2.2.1, the
  same in 2.1.2). `WeatherService` fetches nothing while `lockScreenShowWeather` is false,
  and that key is in `settings.json`, so it's there before the fetch can start. `/etc/skel`
  seeds it false, and `lockScreenWidgetInstances` (DMS's default lock widgets, with
  `lock_status` `showWeather: false`): DMS copies the widget's value into the key whenever
  the list changes, so both must agree. Weather is off on new accounts' lock screens too
  (no place is set yet anyway); `oni-install` turns both back on when the person picks a
  place. The build checks both keys, and that the list still has DMS's ids and widget
  types. The real fix (wait for `session.json`) is DMS's to make; never patch it.
- **Changing it (the person's choice).** DMS Settings → Greeter and `dms-greeter sync`
  copy one account's wallpaper, theme and settings to the login screen. Sync links that
  account's DMS files into `/var/cache/dms-greeter`, adds the account to the `greeter`
  group and gives that group read access (ACLs) to the home folder's path to them.
  That's a clear action the person takes, never automatic: the login screen's user can
  then read those settings files. `cli-policy.json` doesn't block `sync` (only `switch`
  and `migrate`). Sync also removes `[initial_session]` when DMS's Greeter auto-login is
  off, so test disks lose their automatic login after a sync.
- **Sessions.** The greeter lists `/usr/share/wayland-sessions` by `Name=` and picks the
  last one used, else the first. `build.sh` names `hyprland-uwsm.desktop` "Oni Blue",
  hides the plain `hyprland.desktop` (`NoDisplay`; uwsm reads only `Hidden`), and
  tmpfiles seeds `/var/cache/dms-greeter/.local/state/memory.json` with Oni Blue once.
- **First user picked.** `oni-install` writes that `memory.json` in the new system with
  the installer's account as `lastSuccessfulUser` (uid 880, the pinned `greeter`), so the
  login screen opens on it. dux-greeter rewrites it after each login
  (`greeterRememberLastUser`, on by default).
- **Safe mode.** "Oni Blue (safe mode)" (`oni-blue-safe.desktop`, names in every
  language) runs `/usr/libexec/oni-blue/safe-mode`: DMS and Hyprland with `/etc/skel`'s
  settings in a temporary folder (`XDG_CONFIG_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME`)
  and `/usr/share/oni-blue/hypr/safe-mode.lua`, which never loads the person's
  `hyprland.lua`. A notice says nothing is kept and points to `ujust reset-desktop`.
  The greeter remembers the last session, so the notice also says to pick Oni Blue
  next time. OS problems: roll back in the boot menu (greenboot does it too).
  Since DMS 2.2, DMS starts the system's autostart entries when nothing else will
  (`dms autostart status`): in a normal login uwsm's systemd does, but safe mode has no
  uwsm or session target, so DMS starts the ones in `/etc/xdg/autostart` (Solaar,
  `xdg-user-dirs`, VM guest agents), with the temporary settings. The person's own
  `~/.config/autostart` isn't read there. Read from DMS's source
  (`core/internal/autostart`), not yet seen in a VM.
- **Keyring and automatic login.** `pam_oo7` is in Fedora's `/usr/lib/pam.d/greetd`
  (`-auth` and `-session`). Logins go through our `/usr/lib/pam.d/oni-greetd` (the PIN
  login, `[general] service` in `config.toml`), which ends with `substack greetd`, so
  Fedora's file and `dms-greeter sync --auth`'s block in it keep working. See PIN and TPM. At login `pam_oo7` hands the typed password to `oo7-daemon-login`; the user
  service `oo7-daemon` takes it and opens the keyring. Fedora leaves that service off
  (GDM's session started it), so `build.sh` enables it for every account, and its
  drop-in skips the `greeter` user. Without it there's no Secret Service at all and
  apps can't keep passwords (tested 2026-12-01). greetd's `[initial_session]`
  (automatic login) runs no auth step, so there's no password (a greetd 0.10 limit). On
  an encrypted disk `oni-autologin-keyring.service` opens the keyring with the password
  typed at start-up (Saved passwords → One password at start-up); without encryption it stays
  locked and asks on first use (gcr's prompt, "Unlock Keyring"). The person can
  turn auto-login on themselves (the login screen's user menu, DMS Settings ->
  Greeter); test installs use it (the fw_cfg answers, `scripts/vm-test-layer`).
- **Auto-login from the login screen (2026-12-03).** Ticking it there only leaves a note,
  `/var/cache/dms-greeter/.local/state/auto-login-sync-pending`. After login the
  account's DMS reads and deletes it, turns `greeterAutoLogin` on and runs
  `dms-greeter sync --autologin`. Without passwordless sudo it shows "Auto-login change
  needs a sync": Apply changes in Settings -> Greeter asks for the password, then the
  next start skips the login screen. `/var/cache/dms-greeter` is `0750 greeter`, so the
  account must be in the `greeter` group (as DMS's sync does): `oni-install` adds it, and
  `.local/state` is `0775` (tmpfiles and `oni-install`) so the note can be deleted.
  Before this, a fresh install's tick did nothing at all. Installs from before it: turn
  auto-login on in Settings -> Greeter once (the sync adds the group).
- **Per-account Sync (2026-12-03).** DMS's Sync button and auto-login run
  `dms-greeter sync --profile`, which writes `/var/cache/dms-greeter/users/<name>/`. It
  needs that folder, writable by the `greeter` group; only an administrator's full sync
  makes it, so without it DMS said "Not linked" and "Profile sync failed: you must be in
  the greeter group with write access". tmpfiles makes it the same way (`2770
  greeter:greeter`). An account made before `oni-install` added the group needs it once:
  `sudo usermod -aG greeter <name>`, then log out and in (or a full sync, which adds it).
- **PIN login and TPM (ONI-192, ONI-117).** See PIN and TPM below. Automatic login
  still gets no password (`[initial_session]` runs no auth step). The keyring opens from
  the start-up password instead (Saved passwords → One password at start-up). Recheck if
  greetd adds an auth step.
- **Greenboot.** `10-oni-blue-desktop.sh` checks `greetd` and `dms-greeter` are there,
  greetd is enabled and `config.toml` runs `dms-greeter`. `dms-greeter uninstall`
  turns greetd off, so greenboot then rolls back. Don't run it; switch sessions in the
  greeter instead.
- **Live USB.** greetd is off there (`installer/build.sh`); tty1 logs in.
- **Updates.** Check with `oni-update-dms` (dux-greeter moves with DMS) and
  `.claude/rules/dms.md` → The login screen. Never patch the greeter.
- **Gaps.** No screen reader at the login screen (GDM had Orca). Switching user means
  logging out.

## PIN and TPM

ONI-192 and ONI-117 (2026-12-01, redone 2026-12-02). The installer's Disk screen asks
how the disk unlocks: **Don't encrypt**, **Password at start-up** and **Password at
start-up, PIN at the login screen** (`pin`, the default, owner). Picking an encrypted
choice shows the password fields right under it (`PassFields`). One password opens the
disk and the account, like a Mac. Its rule (owner, 2026-12-02): with a working TPM 2.0
chip at least 6 characters and `strength()` level 2 (not a common one); without, at least
10 and level 3 (`strongOk`, `minPass`; length, not symbols: the start-up screen types with
the installer's keyboard layout). `oni-install finish` checks the same lengths; a test
install (`root.auto`) skips the rule. The Account screen then says the password is set,
with Change, and takes the PIN (4 to 12 digits, typed twice) for `pin`. Without encryption
any password works. `UnlockFlow` draws start-up screen, login screen, desktop, and says a
recovery key comes at the end. When the behaviour changes, fix `UnlockFlow`'s words with it.

**Security rules (audit, 2026-12-02).** The PIN stops working the moment the account's
password changes or the account is locked: every PIN login checks the password it holds
against `/etc/shadow` again. A PIN record names its account's uid and home folder (inode), so a deleted account's PIN
never works for a new account of that name. (A `USERDEL_CMD` hook can't do it: SELinux
keeps `userdel` out of `/var/lib`.) Records without them (none ship) still work. Questions for one account run one at a time (`flock` on `/run/oni-pin/<user>.lock`),
so parallel guesses can't skip the wrong-PIN count. The password handed to the login
screen's keyring lives 5 seconds.

**PIN login (like a phone).** After the full password, a PIN logs in at the login
screen and unlocks the DMS lock screen for a window (72 hours; 8, 24 or 168 in the
settings page, 1 to 720 with `ujust pin window`). The window opens at start-up from the
disk password and at every login or unlock with the full password. It closes at a
restart, when its time is up, and after 5 wrong PINs. The full password always works,
and a broken PIN service only leaves the password. Only on an encrypted disk.

- **`/usr/libexec/oni-blue/oni-pin`** (Python, `-I`) does everything; read its header.
  State: `/var/lib/oni-blue/pin/<user>` (`{"hash","hours"}`, a yescrypt hash through
  libxcrypt, file 0600, folder 0711) and `/run/oni-pin/<user>.json` (until, fails).
  The real password waits in root's user keyring (`oni-pin:<user>`, timed out with the
  window), so a PIN login can still open the keyring (`pam_oo7`).
- **Root's side.** `oni-pin.socket` (`/run/greetd-oni-pin.sock`, 0666, `Accept=yes`)
  starts one short `oni-pin@.service` per question. The name is for SELinux: Fedora's
  policy labels `/run/greetd*.sock` `xdm_var_run_t`, which the login screen (greetd runs
  as `xdm_t`) may write; at `/run/oni-pin.sock` (`var_run_t`) it was denied, and the PIN
  quietly fell back to the password (seen in the VM). The build checks the label. systemd
  ends the instance name in the asker's uid (`<n>-<pid>-<uid>`; systemd 262:
  `<n>-<inode>-<pid>_<pidfd id>-<uid>`), so a person can only ask about their own account. The
  service has `KeyringMode=shared` (root's user keyring) and `RuntimeMaxSec=30`.
  `oni-pin-boot.service` (before the login screen, only when someone has a PIN) reads
  systemd-cryptsetup's cached disk password (the `cryptsetup` key, 150 s) and opens the
  window for each PIN account whose password it is.
- **Login screen.** `/etc/greetd/config.toml` `[general] service = "oni-greetd"` (not in
  greetd's man page; the binary reads `general.service`). `/usr/lib/pam.d/oni-greetd`:
  no PIN for the account → straight to `substack greetd`. Else `pam_exec oni-pin pin`
  asks the socket; a match puts the password in the login's session keyring for 15 s
  (`oni-pin` key), `pam_systemd_loadkey keyname=oni-pin` makes it the authtok and
  `pam_oo7` gets it. Else `pam_unix use_first_pass` checks the typed text as the
  password, and `pam_exec oni-pin open` opens the window. Then `substack greetd`
  (account, session and DMS's sync block stay Fedora's). The fingerprint for a PIN account
  (ONI-203): when greetd's file has DMS's `pam_fprintd` line (Settings → Greeter) and the
  PIN works now, `oni-pin finger-ready` lets `pam_fprintd` (10 s, like DMS's own line)
  try first; a match runs `oni-pin finger`, which asks the socket for the kept password
  (root only, window open, like a right PIN) and hands it on the same way. Anything
  else goes on to the PIN box. Like DMS's own line, a PIN typed before the finger's 10 s
  are up waits for them. Only a match on the `pam_fprintd` line jumps (to `finger`);
  anything else is ignored and a `pam_permit` line skips `finger`. A jump on failure
  would fail setcred (it replays the same lines), so a missing or broken module would
  block the login; a plain `auth` line with a missing module does too. `scripts/test-pin`
  checks: no login without a secret, the PIN still works. `oni-greeter-keyboard` puts
  `service` back if a sync wrote `config.toml` without any (a file naming another
  service, say `"greetd"`, is kept: that turns the PIN login off at the login screen).
- **Lock screen.** DMS uses `/etc/pam.d/dankshell` when it exists (`Modules/Lock/Pam.qml`)
  and `dms auth sync` leaves a file without its "BEGIN DMS" block alone. Ours: the same
  PIN and password steps, then `substack system-auth`. DMS's fingerprint and U2F run in
  their own PAM contexts, untouched. oni-pin's messages (`stdout` of pam_exec, in the
  system language through `oni_i18n`) don't show: DMS's lock and greeter show their own
  "Incorrect password" (DMS 2.1.2, seen in the VM). This is a file DMS reads, not a
  change to DMS (`.claude/rules/dms.md`); if DMS stops reading it, tell the owner.
- **Changing it.** The Security app → PIN (DMS Settings → Plugins → Password and PIN,
  `oniPin`, is only a button that opens it): on, change, how long, off. `ujust pin
  status|set|change|window HOURS|off [NAME]`. Each person sets their own PIN with their
  own password. An administrator turns off another account's PIN as root
  (`ujust pin off NAME`, `sudo oni-pin off NAME`).
- **Fingerprint and security keys (2026-12-02).** DMS finds and uses them, but can't add
  one. The Security app does (Fingerprint and keys): `/usr/libexec/oni-blue/oni-auth` (runs as the
  person) adds the next free finger with `fprintd-enroll -f FINGER` (progress on
  stderr, a JSON line on stdout) or a key with `pamu2fcfg` into
  `~/.config/Yubico/u2f_keys` (another key adds `:credential` to the same line), and
  removes them. fprintd asks for the person's password before it adds or removes a finger
  (polkit `auth_self_keep`, in DMS's own dialog). A key needs the login password too: the
  page asks for it, and `oni-auth key-add|key-remove` read it on stdin and check it with
  `unix_chkpwd`, which answers only for the person's own account. Without it, anyone at
  an unlocked screen could add their own key and use it at the lock screen and for sudo.
  Adding gives up after two minutes for a finger (`timeout 120 fprintd-enroll`, DMS's
  password prompt included) and one for a key (`timeout 60 pamu2fcfg`), with
  `{"ok":false,"why":"timeout"}`. After an add the page sets DMS's own `enableFprint` or `enableU2f`, as
  the person asked by clicking. DMS's probe (`Common/settings/Processes.qml`) looks for
  `pam_fprintd.so` and `pam_u2f.so` (packages `fprintd-pam` from the base, `pam-u2f`
  and `pamu2fcfg` ours) and runs `fprintd-list`. DMS Settings → Lock Screen → "Use
  system PAM authentication" must stay off: on, DMS uses only `dankshell` (password and
  PIN) and shows "Managed by the primary PAM source" for both. The login screen: DMS
  Settings → Greeter (`dms-greeter sync`); for PIN accounts too (ONI-203, next to Login
  screen above). sudo: our
  `/etc/pam.d/sudo` tries a registered key (`pam_u2f cue`), then an enrolled finger
  (`pam_fprintd`, 10 s), then the password; with neither added it goes straight to the
  password (`scripts/test-pin` checks this, and that an empty password fails). Not in
  `system-auth` (authselect `with-fingerprint`): the lock screen's password path includes
  it and would wait for a finger. Never `nouserok` there: an account without a key would
  pass with no password. polkit dialogs stay password only.
  Readers libfprint doesn't drive aren't covered: Goodix `27c6:533c` (Dell XPS 13
  9300/9310, XPS 15 9500) needs the closed `libfprint-2-tod1-goodix` driver, which
  replaces libfprint and has no license to ship; Synaptics/Validity `06cb:009a`
  (ThinkPads) needs python-validity with open-fprintd, which replaces fprintd. Both only
  from personal COPRs. Face unlock (Howdy 3, IR cameras) isn't in the image yet.
  Test without a reader: `scripts/vm-checks/run.sh fingerprint` switches fprintd to
  libfprint's virtual reader (`FP_VIRTUAL_DEVICE`, a drop-in in `/run`, fprintd alone
  permissive in SELinux while it runs), adds a finger through `oni-auth` with the password
  typed into DMS's dialog, then unlocks the lock screen and sudo with it.
- **Tests.** `oni-pin selftest` (build); `scripts/test-pin/run.sh` runs the real PAM
  files with libpam in the image, with a stand-in for the socket (no VM, about 2 min,
  must end "failed 0"; `scripts/build.sh` runs it after every build). It includes
  starts with no password check (the greeter itself, automatic login): greetd stops on
  anything but success from setcred. `scripts/test-autoinstall/run.sh` checks the `unlock` and `pin`
  answers and `finish`'s choice.

**The password through the TPM chip (2026-12-02).** Like a Mac's Secure Enclave, as far
as a TPM goes: the chip holds the disk's key and only gives it for the right password,
and it counts wrong tries (dictionary-attack lockout), so a short password can't be
guessed at start-up. A copied disk has no plain password slot to guess at offline.

- **Slots.** `systemd-tpm2` (the password is its PIN: `--tpm2-with-pin=yes`, `NEWPIN=`
  sets it, `PIN=` unlocks) **with no PCRs** (`--tpm2-pcrs=`), so firmware, Secure Boot
  and Oni Blue updates never lock anyone out; plus a `systemd-recovery` slot (the
  recovery key). No plain password slot. Without a chip: a plain password slot plus the
  recovery key. systemd-cryptenroll reads the new PIN from `NEWPIN` only: with `PIN`
  alone it waits for a prompt (hung in swtpm, 2026-12-02).
- **Trade-off.** No PCRs means the chip doesn't check the boot chain: someone who can
  boot their own system on this computer can ask the chip, but still only with the
  password, and the lockout counts every try. A signed UKI with PCR 11 would close that
  (future work; the initramfs isn't signed today).
- **The lockout password.** Most chips ship with an empty one, and then anyone can reset
  the wrong-try count (`tpm2_dictionarylockout --clear-lockout`). `oni-install`
  (`tpm_lockout`) sets a random one when it's empty and saves it on the encrypted disk,
  `/var/lib/oni-blue/tpm/lockout` (root, 0600). An already set one is left alone.
- **Installer.** At start the wizard runs `oni-install tpm-check` (a real enrolment on a
  20 MB LUKS file in `/run`); "TPM yes" sets `hasChip`, and `start --encrypt --tpm` adds
  `tpm2-device=auto` to `rd.luks.options` and
  `systemd.setenv=SYSTEMD_CRYPTSETUP_USE_TOKEN_MODULE=0` (libcryptsetup's token module
  asks the PIN again and again and never offers the password; systemd's own TPM2 code
  asks once, seen in the VM, systemd 262). `finish` enrols the chip, makes the recovery
  key and prints `RECOVERY <key>` (never logged or saved), then removes the temporary
  key. If enrolling fails there and the password has 10 characters, a plain slot is used
  instead (logged); else the install stops with a message. The Done screen shows the key
  until "I've saved it"; the stick card (and its restart on unplug) waits for that.
- **Start-up.** Plymouth (`oni-blue.script`) shows "Please enter TPM2 PIN" as the usual
  password prompt. A wrong password falls through to systemd's passphrase prompt, which
  only the recovery key opens; the splash says so ("That password didn't work. Type your
  recovery key, or restart to try again").
- **PIN window.** `oni-pin boot` reads both `cryptsetup` (a plain disk password) and
  `tpm2-pin` (the chip's PIN, our password) from root's keyring.
- **Changing it: one tool.** `oni-passwd.socket` (`/run/oni-passwd.sock`) runs
  `oni-pin serve-disk` as root per question (`oni-passwd@.service`: not sandboxed like
  `oni-pin@`, it writes `/etc/shadow`, `/etc/crypttab`, the LUKS header, the chip and the
  kernel line). The login screen's socket never answers these, and this one answers
  nothing else (`DISK_OPS`). Each checks the account's password first (2 s wait when
  wrong). Disk work needs the main account (`/etc/oni-blue/main-account`, see Security
  app); everyone else changes their account only, and the disk is never tried for them.
  - `password`: the disk first, then the account (`chpasswd`); if the account fails, the
    disk goes back. Plain slot: `luksChangeKey`, when the old password opens it (tested
    without the chip). Chip: one `systemd-cryptenroll --unlock-tpm2-device=auto
    --wipe-slot=tpm2` with `PIN=old NEWPIN=new`; it fails without harm (one wrong try
    on the chip) when the disk has another password. The PIN window gets the new one.
  - `recovery`: a new key, the old one wiped (`--wipe-slot=recovery --recovery-key`).
  - `chip`: enrol the chip with the password, unlocked by the password or the recovery
    key (`--recovery`, after a new motherboard or a cleared chip), wiping old chip and
    plain password slots in the same call (the recovery key stays); then the kernel
    arguments and crypttab, and the lockout password if the chip has none.
  - `chip-reset`: `tpm2_dictionarylockout --clear-lockout -p file:<lockout>` (any admin).
  - `reset NAME`: an admin sets another account's password (`chpasswd`), never their own
    or the main account's. That account's PIN goes off and its keyring is kept aside.
  - Where: the Security app (Password, Accounts), `ujust password
    change|status|recovery|chip [--recovery]|chip-reset`, `oni-pin password|disk|reset|...`.
  - One account opens the disk (owner, 2026-12-03). Several TPM PINs for several
    accounts were considered and dropped: systemd-cryptsetup's own TPM path stops at the
    first wrong PIN, and every wrong try counts on the chip's lockout. Other accounts log
    in at the login screen after the main password opened the disk, like an Android
    phone's other users.
  - Changing the password elsewhere (`passwd`, GNOME tools) changes the account only:
    the disk keeps the old one. The page then says "The disk keeps its own password".
- **Tested in swtpm** (`output/tpmtest*.sh`, the installer image, 2026-12-02): enrol, new
  PIN in one call, new recovery key (old one dead), another chip only opening after the
  recovery key re-enrols it, plain to chip, `luksChangeKey`, lockout reset from the file.
- **On real hardware** (owner's laptop, USB install, 2026-12-03): `systemd-cryptenroll`
  lists `tpm2` and `recovery`, and the password opens the disk at start-up through the chip.
- **VM test.** `VM_TPM=1 scripts/run-vm.sh` adds a TPM 2.0 (swtpm, its state in
  `output/tpm`). Check: install with the chip, start-up with the password, a wrong one
  going to the recovery prompt, the PIN window after start-up, `ujust password`.
- **Retired.** The PCR 7 helper `/usr/libexec/oni-blue/tpm`, `oni-tpm-enroll.service`
  and `ujust tpm` (a separate start-up PIN, enrolled at first boot) went on 2026-12-02.

## Privacy defaults

Owner's rule (2026-11-29): nothing privacy-related (location, data sent to a service,
tracking, sharing) is on or pre-selected by default. Ask in the installer, or leave it
off with an obvious way to turn it on. When unsure, ask the owner. One exception, the
owner's call (2026-11-29): the installer's weather question starts on its location choice
(shown on the same screen, one tap to change). Since 2026-12-01 that choice is "Find my
city once" (RAM plan item D). Since 2026-12-02 nothing is sent until the person presses
"Find my city now" on the Privacy screen: then BeaconDB and OpenStreetMap are asked once,
and nothing follows them afterwards. Install without the press leaves the weather off.

| What | Default | Where it's set | Turn on |
|---|---|---|---|
| Location (GeoClue's agent) | Off. The installer's "Find my city once" (starts picked) sends nothing until "Find my city now" is pressed; then it asks BeaconDB for the place and OpenStreetMap's Nominatim for its name once, on the Privacy screen, shows "Found: …" with Change, and writes DMS's `weatherLocation` and `weatherCoordinates` once. Offline, it switches to typing a city | `build.sh` (`Hidden=true`); `oni-install place` and `finish` | `ujust location on` (weather follows you: DMS Settings → Weather → Auto location) |
| Fedora's install count (countme) | Off, unless switched on in the installer | `build.sh`: `systemctl disable rpm-ostree-countme.timer` | `ujust countme on` |
| Homebrew analytics | Off, unless switched on in the installer; set once | `brew-setup.service.d/10-oni-blue.conf`: `homebrew.analyticsdisabled` in Homebrew's own git config, skipped when `/etc/oni-blue/homebrew-analytics-on` exists | `brew analytics on` |
| NetworkManager's connectivity check (fedoraproject.org every 5 min) | Off, unless switched on in the installer | `/usr/lib/NetworkManager/conf.d/50-oni-blue-connectivity.conf` (`enabled=false`, after Fedora's 20-) | `ujust connectivity-check on` (D-Bus property `ConnectivityCheckEnabled`, kept by NetworkManager) |
| DMS screen time log | Off | `/etc/skel` DMS settings | DMS Settings → Digital wellbeing |
| Launcher web search (what you typed goes to the engine you pick, on Enter only; no suggestions) | Off | `oniLauncher` plugin default (`webOn`), also `false` in `/etc/skel` plugin settings | DMS Settings → Plugins → Oni Launcher (PRIVACY tag on the row); `ujust privacy` shows it |
| ArtCraft's source in Bazaar (getartcraft.com saw your internet address when Bazaar or the daily update asked for its app list) | Gone (owner, 2026-12-14: its apps didn't work well enough to offer). It was on from 2026-12-02. The image no longer has `/usr/share/flatpak/remotes.d/artcraft-oci.flatpakrepo`, and `flatpak-install` deletes the source once at boot, unless an app still comes from it. `ujust privacy` lists it only then | `flatpak-install` (`retired-remote:artcraft-oci` in `/var/lib/oni-blue/flatpaks-seen`) | `ujust artcraft off` removes its apps and the source |
| GNOME Web search suggestions (what you type in the address bar goes to DuckDuckGo) | Off | The Flatpak's GSettings keyfile in `/etc/skel/.var/app/org.gnome.Epiphany/config/glib-2.0/settings/keyfile` (`use-search-suggestions=false`), seeded once; the person's own setting wins | GNOME Web's Settings → Search, or `ujust privacy` |
| Night light's place (sunset times) | Time mode, 18:00 to 06:00, unless the weather answer gives a place: then setup asks the weather's own service once (Open-Meteo for a city; for "Find my city once", the same place the wizard found) and DMS works out sunset on the computer. DMS's "Use IP Location" (ip-api.com) stays off | `oni-install` (finish, `night_place`) writes `session.json` | DMS Settings → Displays → Gamma control → Location |
| Mail and map links (the link's address, subject and text, or the place, go to the site) | None picked: a click asks which site (Gmail, Outlook / OpenStreetMap), and nothing opens on Cancel | `hyprland-mimeapps.list` → `oni-web-ask.desktop` | DMS Settings → Default apps → Mail, Maps |
| Computer name | `oni-blue-<random word>`, never the person's name | installer `newHostName()` | Settings, or the installer's Account screen |
| Newer presets (Your Style app: one file from raw.githubusercontent.com; GitHub sees your internet address) | Nothing downloaded; the shipped presets are used | `presets update` runs only from the app's **Check for newer presets** button (PRIVACY tag next to it) | Press the button; `ujust privacy` says whether a file was downloaded |

### Privacy in setup: always visible

Owner's rule (2026-11-29): the person always knows where privacy is touched, on every
setup screen.

- A choice that sends something off the computer, uses location, signs in to an account
  or is seen by others on the network shows a `PrivacyNote` next to it (blue PRIVACY
  tag plus one line: who gets what). Today: Account (computer name) and the Privacy
  screen itself (weather, sharing).
- Using a device on the computer, with nothing leaving it, isn't a privacy item (owner,
  2026-12-04): the installer's Wi-Fi QR scan turns the camera on only while it's open
  and keeps the picture in RAM, so it has no `PrivacyNote` and isn't on the Privacy
  screen.
- The Privacy screen's "Also in setup" row lists the choices from the other screens,
  with what was picked and a Change button (`privacyElsewhere` in `shell.qml`).
- `installer/build.sh` fails when a screen has a `PrivacyNote` but no `page:` entry in
  `privacyElsewhere`.
- Adding, changing or removing such a choice: update its note, `privacyElsewhere`,
  `ujust privacy` and the table above in the same change.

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

## Microphone level

Owner, 2026-12-25: Claude heard them only after a wait, or when they shouted. Chromium's
automatic gain (WebRTC) changes the **system's** mic level through PipeWire's PulseAudio
part. Loud speech turned a fake mic from 100% to 67% in 12 seconds; quiet speech at 42% got
no help for 18. WirePlumber saves the level, so it stays down for every app.

- `/usr/share/pipewire/pipewire-pulse.conf.d/60-oni-mic-level.conf`: PipeWire's own
  `block-source-volume` for Chromium browsers (they call themselves `<Browser> input`) and the
  Electron apps we know by name. They still even out the voice in software. An app that's
  missing: add the `application.process.binary` or `application.name` that `pactl list clients`
  shows. Not every app: Zoom and sound mixers have their own mic slider.
- The person's own slider is separate: Oni Audio, DMS and `wpctl` talk to PipeWire directly.
- To undo it for an app, a rule of your own in
  `~/.config/pipewire/pipewire-pulse.conf.d/90-mine.conf` (the line is in our file). A file
  with our file's name doesn't replace it: PipeWire adds up every file's rules, and the last
  one that matches wins, quirks and all. So an app in PipeWire's own rules
  (`pipewire-pulse.conf`: Teams, Firefox) needs those quirks repeated.
- **Check:** `build_files/check-mic-level.sh` runs in every build. By hand, seconds:
  `podman run --rm -v ./build_files:/ctx:ro,z localhost/oni-blue-dx:dev bash /ctx/check-mic-level.sh`.

## Privacy controls (bar, ONI-209, 2026-12-03)

Oni Blue's `oniPrivacy` plugin replaces DMS's `privacyIndicator` in the bar for new
accounts (`/etc/skel`; older accounts add it in DMS Settings → Bar → Widgets). DMS's
widget only shows icons. Owner's calls (2026-12-03): any click opens the popout (no
left/right difference, nothing toggles from the bar); every microphone is muted; Camera
off gives apps a black picture so they keep running *and* detaches USB cameras for apps
that open the device themselves; it stays off after a restart; where a camera can't be
detached, tell the person rather than break anything. Nothing starts muted or off.
The plugin's README has the person-facing side.

**Microphones.** `node.audio.muted` on every Audio/Source node (Quickshell's PipeWire,
the same property DMS's audio panel sets), so apps get silence and keep their stream.
The choice is saved in plugin state (`micsMuted`); while it holds, a microphone that
appears is muted too. Unmuting any one elsewhere ends it.

**Camera off, in order:**

1. `camera-switch off` (runs as the person, from DMS) starts `oni-camera-off.service`
   (user): `camera-black` runs `gst-launch-1.0 videotestsrc pattern=black ! videoconvert !
   pipewiresink mode=provide`, a Video/Source named `oni-camera-off`, "Camera off" in the
   person's language. Its caps are left open, so it takes each app's format and size
   (fixed caps made apps fail to negotiate). About 22 MB, only while off.
2. `camera-black --ready` waits for the node, then sets PipeWire metadata `default`
   `oni.camera-off` = 1.
3. WirePlumber's hook `scripts/oni/camera-off.lua` (a `select-target` hook after
   `linking/find-best-target`) sends every camera stream to the black node while that key
   is set, and rescans when it changes. Streams whose target isn't a camera (screen
   shares) are left alone. Streams with `node.dont-reconnect` (GStreamer's `pipewiresrc`)
   have their old link removed first, or they end up linked to both. If the black node is
   missing, the stream gets nothing: privacy first.
4. `pkexec /usr/libexec/oni-blue/camera off` writes `/var/lib/oni-blue/camera-off` and
   unbinds every uvcvideo control interface (class 0e, subclass 01). If that fails, the
   service is stopped again and the switch reports an error.

On is the reverse: `camera on` removes the file and probes the interfaces back, then
`camera-switch` waits (3 s at most) for PipeWire to list a v4l2 or libcamera source and
only then stops the black picture, whose `ExecStop` clears the metadata key, so each
app's stream goes back to a camera.

**Staying off:** `oni-camera-off-boot.service` (system, early) detaches at start-up when
the file exists; `70-oni-camera-off.rules` detaches a uvc camera bound later (plugged
in, or a driver reload) via `camera detach IF`; `oni-camera-off.path` (user, enabled
globally) starts the black picture at login. The WirePlumber config loads the script
through a virtual `custom.oni-privacy` (required) that only *wants* it, so a script error
never stops WirePlumber and sound.

**Edge cases:**
- Cameras uvcvideo doesn't drive (Intel IPU6/IPU7 and other MIPI cameras behind
  libcamera, virtual cameras): not detached. `camera status` lists them as `kept`
  (minus the ISP plumbing and OBS's virtual camera), and the popout says apps that open
  the device themselves can still see them.
- An app holding `/dev/video*` while off: `privacy-apps users` (never root) finds it in
  `/proc/*/fd`; the popout names it with Close (`SIGTERM` to its main process). It runs
  every 3 s while the popout is open, or while the camera is off and it found an app or a
  camera is `kept`. With the camera on and the popout closed it doesn't run, and what it
  found is dropped.
- Close for a Flatpak app: PipeWire has only its process id inside the sandbox, so Close
  runs `privacy-apps close-app <app id>`: `SIGTERM` to the app, the oldest child of each
  sandbox's `child-pid` (from `flatpak ps`). That `child-pid` is bwrap as the sandbox's
  pid 1, with no signal handlers, so the kernel drops a `SIGTERM` sent to it from outside
  (until 2026-12-09 Close did nothing for Flatpaks). `flatpak kill` would send `SIGKILL`.
  The `privacy` VM check closes a Flatpak running `sleep`.
- Root helper safety: through pkexec (`PKEXEC_UID` set) it only takes `off` and `on`;
  `detach` checks the interface name and does nothing unless the file exists.
  `com.onitsoga.oniblue.camera.policy` is `allow_active yes` for that exact path only.
- Which source feeds each app: Quickshell's `Pipewire.links` stays empty for video and
  its `isStream` is false for video streams (Quickshell 0.3.2), so the daemon finds apps
  by `media.class` (`Stream/Input/Video`, as DMS's PrivacyService does) and asks
  `pw-dump | jq` for links every 2 s, only while an app reads video.
- Screen shares: a video stream fed by a source that isn't a camera
  (xdg-desktop-portal-hyprland's); Stop is `pw-cli destroy` on the source node.

**Tests:** `scripts/test-camera-off/run.sh` runs PipeWire, WirePlumber and the hook in
the image with two fake cameras, a screen share and four apps (17 checks; `scripts/build.sh`
runs it when one of its files or the PipeWire packages changed).
`scripts/vm-checks/run.sh privacy` checks the plugin in the VM: mute and unmute, a mic
plugged in while muted, Camera off and on through pkexec with an app moving to black and
back, a screen share listed and stopped, and DMS's log. The VM has no USB camera, so the
detach itself is only tested against a fake sysfs (`ONI_CAMERA_SYS`). Test microphones: a
null sink with `media.class=Audio/Source` has no output ports, and while one exists
WirePlumber links nothing at all; the check uses GStreamer's `audiotestsrc ! pipewiresink
mode=provide` instead (`snd-dummy` works too).

## Firewall

Oni Blue's own nftables rules replace firewalld (2026-12-01, owner): the same protection,
nothing running. firewalld stayed installed, off, until 2026-12-20, when it left the image
(owner) so DMS 2.2 hides its Firewall page, which drives only firewalld or ufw (DMS →
Known DMS and Dux Files bugs). Measured in the VM that day: firewalld 2.5.2 running took
54 MB resident (43 MB PSS, 40 MB by its cgroup); ours keeps nothing in memory and reloads
in under 0.1 s.

- Rules: `/usr/share/oni-blue/firewall/oni-blue.nft`, one table, `inet oni_blue`. It
  matches Fedora's `FedoraWorkstation` zone (`/usr/lib/firewalld/zones/`): incoming TCP and
  UDP 1025-65535 (sets `open_tcp`, `open_udp`), dhcpv6-client, mdns, samba-client (udp
  138), ICMP, forwarding refused, the rest rejected with `admin-prohibited`, loose IPv6
  reverse-path check. **One change: port 22 (ssh) is closed** (owner, 2026-12-01).
- Loaded by `oni-firewall.service` (oneshot, before `network-pre.target`) through
  `/usr/libexec/oni-blue/firewall load`. Never `flush ruleset` (Fedora's
  `nftables.service` does, on reload and stop): it would wipe libvirt's, Podman's
  and Tailscale's rules. The file creates and deletes our table first, so a
  reload replaces only ours. The build fails if any of our files runs `flush ruleset`, and
  loads the rules in a throwaway network namespace (`unshare -rn`).
- Bridges: in nftables a drop in any table is final, so their own "accept" rules can't
  help them. Our table allows DHCP and DNS into, and forwarding through, `virbr*`
  (libvirt), `podman*`, `cni-*`, `docker*`, `br-*` (set `bridges`),
  `tailscale0` (forward only) and `ct status dnat` (published container ports). Add a new
  bridge name there when a new tool appears. Forwarding is out of bridges and hotspots
  only (`iifname`): the network can't open connections into containers or
  hotspot clients by routing through this PC (audit, 2026-12-02); replies and published
  ports still come in.
- Hotspot (NetworkManager "shared" connections; firewalld had its `nm-shared` zone):
  `/usr/lib/NetworkManager/dispatcher.d/50-oni-blue-firewall` puts the interface in the
  set `nm_shared` on up and takes it out on down. It notes it in `/run/oni-blue/nm-shared/`,
  so a reload keeps it.
- The person's rules: `/etc/oni-blue/firewall.d/*.nft`, never shipped by the image, so
  updates keep them. They load in the same nft call as ours. If one has an error, ours load
  alone (the firewall is never down) and `ujust firewall status` names the error. That
  still counts as loaded: the service stays active, so rule changes keep applying and the
  Security app shows the firewall on. Their own nft rules go in the chains
  `local_input` and `local_forward` (they run before the open ports and the bridges).
- Rules (owner, 2026-12-07): `/etc/oni-blue/firewall-rules.json`, `{"version": 1,
  "rules": [{id, name, ports, proto, on, icon?, about?}]}`. Each has a name, ports
  (`22`, `80, 443`, `1714-1764`), `tcp`/`udp`/`both` and on or off. On opens its ports;
  off closes them, even above 1024; where an on and an off rule overlap, on wins. Ports no
  rule names keep the default. `load` turns the rules into the `open_tcp`/`open_udp` sets
  (jq: `[[1025, 65535]]` minus the off ranges, plus the on ranges, merged) and loads them
  in the same nft call as the table. A range nft can't take (a typo in a hand-edited file:
  `80-70000`, `8o`) drops alone (`iv` in `IV`), so the rest still loads; the Security app
  reads ranges the same way (`ivs`).
- The defaults: `/usr/share/oni-blue/firewall/default-rules.json` (SSH 22/tcp, Web server
  80 and 443/tcp, LocalSend 53317, KDE Connect 1714-1764, Syncthing 21027 and 22000,
  Steam 27031-27037; the last four TCP and UDP). All off. Names and `about` lines are
  translated in the Security app (`DATA_TERMS` in `scripts/check-translations.py`).
  `flatpaks` and `paths` name the app, for the first load below. `paths` are the
  commands a package layered with rpm-ostree (or Homebrew's syncthing) puts there:
  `/usr/bin/kdeconnect-cli`, `/usr/bin/syncthing`, `/usr/bin/steam`. The build fails if
  one is in the image, since its rule would start on everywhere. The image never ships
  `/etc/oni-blue/firewall-rules.json` (build check).
- The first load as root without that file writes it: the defaults, with the rule on for
  an app already installed (a system or per-account Flatpak, or a path), so an update
  doesn't close a port that was open before. Old `add`/`delete element` lines in
  `local.nft` (what `open` and `close` wrote before rules) become rules, matched to a
  default rule with the same ports and protocol or named "Port N". Of those lines the last
  for each port and protocol counts, and a TCP and a UDP line that agree become one line
  for both (the old Apps card wrote two, so KDE Connect's close lines match its rule). A
  close line that overlaps a default rule whose app is here turns that rule off: on wins,
  so leaving it on would reopen a port closed before the update. The new rules file and
  `local.nft` without those lines are both written first, then moved in, so a full disk
  changes neither and the next boot tries again. Not handled, on purpose: Web server's two
  old lines (80/tcp, 443/tcp) become "Port 80" and "Port 443" rules (the ports stay open as
  before), and one old close line covering part of an app rule (22000/tcp alone) turns the
  whole rule off. Only a PC on a build from before 2026-12-07 can meet either, and it errs
  closed. The unit's `ProtectHome=read-only` lets the first load see apps installed per
  account (`~/.local/share/flatpak`, Homebrew in `/var/home/linuxbrew`); `true` hid
  `/var/home`, and their rules started off. The helper sets `umask 022`: the Security app
  reads the rules file as the person, even after a `sudo` from a `umask 077` shell, and each
  load makes a file saved that way readable again. At boot that
  is `oni-firewall.service`, whose `ProtectSystem=full` keeps `/etc` read-only except
  `/etc/oni-blue` (`ReadWritePaths`; `tmpfiles.d/oni-blue-etc.conf` makes the folder).
  Without that line the save failed at every boot until the first change (VM, 2026-12-08).
- Commands (root, through pkexec from the app): `rule-save ID|new NAME PORTS tcp|udp|both
  on|off`, `rule-on ID on|off`, `rule-delete ID`. Each checks its input (name 1-40
  characters, no control characters; ports 1-65535, ranges, commas, at most 100
  characters) and reloads. `rule-delete` refuses (exit 4) an off rule with ports above
  1024: they're open when no rule names them, so deleting it would open them (the Security
  app hides Delete there). `open 8080/tcp` and `close 8080/tcp` still work for `ujust
  ssh` and scripts: every rule with exactly those ports and protocol turns on or off, else
  a new "Port 8080" rule is added. `close` changes nothing and exits 5 when another rule
  that's on opens the port (Web server for `close 80/tcp`): on wins, so it would stay
  open. The message names the rule. ssh: `ujust ssh on` (opens 22, enables sshd). When
  even our own rules won't load after a change, the change is undone and the command
  exits 1, so the Security app shows the rules in force (a new rule saved twice was
  added twice before 2026-12-09).
- Tests: `build_files/build.sh` loads the rules in a throwaway namespace (8080 open,
  53317 closed by its off rule, an old `open 22` line moved to the SSH rule, KDE Connect's
  old TCP and UDP close lines still closed with the app there, a broken personal file that
  still counts as loaded, a saved rule with a typo that still loads, `rule-delete` keeping
  an off rule above 1024) and runs `list` as `nobody` (six rules, writes nothing).
- firewalld instead: `sudo rpm-ostree install firewalld`, restart, then `ujust firewall
  use-firewalld` (disables ours, enables firewalld; our unit has
  `Conflicts=firewalld.service`). Without the package, `use-firewalld` says how and
  changes nothing. `ujust firewall use-oni` returns, with or without the package. The
  choice is a symlink in `/etc`, so updates keep it.
- PCs that had switched to firewalld before it left (2026-12-20): their "enabled" link
  points at a unit that's gone, and ours is off, so they'd start with no firewall.
  `oni-firewalld-gone.service` runs at boot only then (`ConditionPathIsSymbolicLink=` on
  that link, and no `firewalld.service` installed): `firewall firewalld-gone` removes the
  dead links, enables ours with `--no-reload`, queues its start (still before
  `network-pre.target`) and writes `/var/lib/oni-blue/firewall-back`. Each account then
  gets one notice (`oni-firewall-back.service`, user, `firewall-back-notice`, every
  language): ours is back on, and ports opened with `firewall-cmd` must be opened again
  (firewalld's rules went with it). Seen: `~/.local/state/oni-blue/firewall-back-seen`, which
  holds the note's text (the switch's time): shown again only for a different note
  (switched again after a rollback), whatever the clock says; an account
  whose home was made after the note never gets it. With the SSH server enabled, the step
  also turns our SSH rule on: firewalld's FedoraWorkstation zone let SSH in, and a PC
  reached over SSH must not lock its owner out at that boot.
  Someone who turned the firewall off (`off`) from ours has no firewalld link, so it stays
  off. Before 2026-12-20, `off` after `use-firewalld` left firewalld running (so the PC
  was protected), and the step turns ours on there; `off` now stops firewalld too.
- bcvk VMs of the image (`scripts/make-iso.sh`'s builder, CI's boot test) get in over
  ssh, so they boot with `--karg systemd.mask=oni-firewall.service`. Only those
  throwaway VMs; never an installed system. make-iso.sh also makes `/var/roothome`
  before tmpfiles there (systemd 262's `provision.conf` writes `/root/.ssh` first).
- Fedora changes the zone: compare `FedoraWorkstation.xml` and the services it names
  (firewalld's package, no longer in the image: `dnf download firewalld` in a `fedora`
  container) with `oni-blue.nft` after a Fedora version bump.
- VM test: `nft list ruleset` (ours plus libvirt's, no firewalld), a NAT VM gets DHCP and
  reaches the internet, Podman with `-p`, 8080 reachable and 22
  and 445 refused from the host, the SSH rule on kept after a reboot and an update, a
  broken personal file, `systemctl --failed` empty, LocalSend's rule on at first load
  when only an account has its Flatpak, `rule-delete` keeping an off rule above 1024, a
  typo in the saved file (the table still loads), and `close` refused inside an on rule's
  range (`scripts/vm-checks/check-firewall.sh`). Hotspot needs real hardware.

### Security app (2026-12-03; was the Firewall app, ONI-191, 2026-12-02)

**Security** in the launcher: our own Quickshell app, like Wallpapers, with a menu on the
left. One place for everything about getting in and keeping others out. Owner (2026-12-03):
its own window and button, working with DMS (DMS's settings change only through `dms ipc`),
intuitive, nothing left to guessing. It runs only while open: closing the window quits
`qs`, nothing loads with DMS. The DMS plugin page Settings → Plugins → Password and PIN
(`oniPin`) is now only a button that opens it.

| Page | What it does | Who sees what |
|---|---|---|
| Password | Change your password (`oni-pin password`). Main account: also the disk's, plus the recovery key and the security chip (set up again, forget wrong tries) | Everyone; the disk cards only for the main account |
| PIN | Turn on, change, how long it works, off (`oni-pin set\|window\|off`) | Everyone, own account |
| Fingerprint and keys | Add or remove (`oni-auth`); after an add, DMS's `enableFprint` / `enableU2f` through `dms ipc call settings set` | Everyone, own account |
| Auto-login | One switch: DMS's own `greeterAutoLogin` (`dms ipc call settings set`). DMS then applies it its own way (`dms-greeter sync --autologin`, which needs the administrator's password: DMS's toast and Settings → Greeter → Apply changes). The page reads `/etc/greetd/config.toml` and shows "One more step" with a button to that DMS page until `[initial_session]` names the person | The main account only; others read why |
| Saved passwords | The keyring open or locked, opening it, fixing one that opens with an older password, a password manager, and who answers ssh for keys (`passwords`, below) | Everyone, own account |
| Accounts | Every account (uid 1000+, a real shell): you, the main account, admins. An admin resets another account's password (`oni-pin reset NAME`); adding, removing and admin rights stay in DMS Settings → Users (a button). The rows rebuild only when `getent`'s answer changes, so a failed reset keeps what the admin typed | Admins (wheel) |
| Firewall | The firewall page, as below | Everyone (changes ask through pkexec) |

**Who may do what** (oni-pin decides; the window only hides what doesn't apply):

- **The main account** is the installer's, named in `/etc/oni-blue/main-account`
  (`oni-install`). Older installs: the first admin by uid (it made the disk). Only its
  password opens the disk, so only it changes the disk's password, the recovery key and the
  chip (`main` in `oni-pin disk --json`; `no("main")` otherwise), and only it may log in
  automatically. Owner (2026-12-03): one password for the main account and the disk, like
  an Android phone's owner; other accounts never touch the disk. On a disk that isn't
  encrypted no password opens it, so the window calls the main account Administrator and
  leaves the disk out of Accounts and Auto-login (2026-12-09).
- **Other accounts** change their own password and PIN; the disk is never tried (a second
  admin's change used to try the chip and cost a wrong try).
- **Admins** reset another account's password, never their own (change it as usual) and
  never the main account's (the disk would no longer match). Their PIN goes off, and their
  keyring (`~/.local/share/keyrings/login.keyring` and `v1/login.keyring`) is renamed
  `*.before-reset-<date>`: it can't open with the new password, and nothing is deleted.
  The next login starts an empty one. The window says so before the button.

| Piece | Where |
|---|---|
| The window | `system_files/usr/share/oni-blue/security-app/shell.qml` (`FloatingWindow`, title `Security`, app id `com.onitsoga.OniBlue.Security`; tiles like any window, like Wallpapers). Pages are `Page` items shown by `root.view`; the menu is `SideItem`s, like Wallpapers' sidebar. Words in `translations/<lang>.json` through `OniI18n.qml` (a link to `../i18n/OniI18n.qml`). Colors and font from DMS's cache (`~/.cache/dms/dms-colors.json`, `dms-typography.json`), icons from DMS's Material Symbols font |
| Launcher | `/usr/libexec/oni-blue/security-app [page]` (`password`, `pin`, `finger`, `autologin`, `passwords`, `accounts`, `firewall`): focuses the open window (`hyprctl clients -j`, title and class), else `ONI_SECURITY_PAGE=page exec qs -n -p …/shell.qml`. `com.onitsoga.OniBlue.Security.desktop` runs it, icon `security-high`, keywords for firewall, password, PIN and the rest. `firewall-app` is gone (build check) |
| Title bar | None (`com\.onitsoga\.OniBlue\.Security	nobar` in `hypr/hyprbars-defaults.txt`): it draws its own maximize and close (`/usr/share/oni-blue/qml/OniWindowButtons.qml`), like Wallpapers |
| Passwords | Typed into the window (like DMS's own forms), sent on `oni-pin`'s stdin, one per line, never on a command line. One change at a time (`job()`); the answer shows as a note at the bottom (`why` maps `oni-pin`'s and `oni-auth`'s reasons). While a change runs, Escape, the close button and Super+Q don't quit (`quit()`): the note says "Wait until this finishes." above the job's own line, and after Super+Q the window comes straight back, since Quickshell can't refuse a compositor close (VM test: `scripts/vm-checks/run.sh closeback`). Quitting mid-change would kill the helper: a new recovery key would never show, and a new password would leave the keyring on the old one |
| Testing | `scripts/test-security/run.sh [OUT]`: every page for the main account, a second admin, a standard account and the main account on a disk that isn't encrypted (`plain`), offscreen with stand-in helpers (`bin/`), no QML errors, pictures in OUT. `ONI_PIN_CMD`, `ONI_AUTH_CMD`, `ONI_DMS_CMD`, `ONI_PASSWORDS_CMD`, `ONI_FIREWALL_CMD` swap the helpers, `ONI_GREETD_CONFIG` the login screen's file, `ONI_SECURITY_PAGE` the page, `ONI_SECURITY_SHOT=<png>` saves the window and quits |

**The Firewall page** (the policy stays Fedora Workstation's, no ufw, no deny-all; a quick
DMS dash tab version is parked, not shipped, in `docs/design/firewall/dash-tab/`):

| Piece | Where |
|---|---|
| Reading | Every 3 s while that page is open and the window has focus, and at once when it gets focus back (nothing runs while it's behind other windows or on another workspace), as the person (no root): `/usr/libexec/oni-blue/firewall list` → `{"state": "on"\|"firewalld"\|"off", "other": bool, "rules": [...]}` (`state` from `systemctl is-active`; `rules` from the saved file, or what the first load would write; `other` is true when `firewall.d` holds other files or rules). Only output that changed replaces the lists, so an open editor keeps what was typed. `ss -Htulnp` for Listening now (program names only for the person's own programs; root's show as "System service"). `ip -j -4 addr show scope global` and the hostname for the addresses, without VM and container bridges. The chips change only when the addresses do: ip's lifetimes count down, so its text differs on every read |
| Changing | `pkexec /usr/libexec/oni-blue/firewall rule-save\|rule-on\|rule-delete ...`, `off` (`systemctl disable --now oni-firewall.service`: stays off after restarts) and `use-oni` (on, and back from firewalld). Polkit action `com.onitsoga.oniblue.firewall` in `/usr/share/polkit-1/actions/` (`exec.path` annotation, `auth_admin_keep` for the active session, message in all 23 languages). DMS's polkit agent asks; firewall changes never take a password typed into the window (build check: pkexec). pkexec exit 126 (prompt closed) shows "Nothing changed." The result shows in the note at the bottom (`say()`), seen wherever the page is scrolled |
| Rules | One row per rule: icon, name, its `about` line, ports, protocol, **Edit** and a switch (`ruleOn`). Edit swaps the row for `RuleEditor` (name, ports, TCP / UDP / TCP and UDP, Save, Cancel, Delete that asks twice); **Add a rule** opens it empty, on TCP and UDP, and a new rule saves on. `saveRule` checks name and ports like the helper does (`normPorts`) and marks the wrong field. A default rule's name shows translated and stays the English key unless it's renamed (then `about` goes) |
| Port state shown | Worked out in the window (`portOpen`): an on rule that covers the port opens it, else an off rule closes it, else 1025-65535 is open (the default sets in `oni-blue.nft`) |
| Listening now | Programs on localhost are folded under "Only this computer can reach": the firewall plays no part there. Network basics the firewall always allows (DHCP, mDNS, NetBIOS 138) are hidden (`basics`). UDP at 32768 and above is skipped as client sockets (a `shortcut:` in the code). Open/Close turns over the rule that decides the port (`listenSet`), or adds one named after the program. When two rules that are on open the port, Close turns neither off and the note names them: on wins, so one off wouldn't close it |

**To update it:**

- `oni-pin` gains or changes a reason (`why`): add it to `why` in `shell.qml` and every
  language. A new page: an entry in `pages`, a `Page` with that key, a stand-in in
  `scripts/test-security/bin/` if it calls a new helper, and the launcher's page list.
- DMS renames `greeterAutoLogin`, `enableFprint`, `enableU2f`, the `settings` IPC
  (`get`, `set`, `openWith`) or the `greeter` and `users` tabs: follow it here
  (`oni-update-dms`). DMS's sync writes `[initial_session]`; the page only reads it.
- The default policy changes (`oni-blue.nft` sets): change `portOpen()` (1025), the
  `[[1025, 65535]]` in the helper's `rules_nft`, and the status text in the window, then
  every language.
- The rules file changes shape: bump `version`, and teach the helper to read the old one.
  The window only reads `list`'s JSON.
- An app changes its ports, or a new app is worth a default rule: edit
  `default-rules.json` (all `"on": false`; the build checks). It reaches existing installs
  only if they have no saved file yet; a new name or `about` line is a new string in all
  23 `translations/<lang>.json` (`scripts/check-translations.py`). Ports from the apps'
  own docs: LocalSend 53317, KDE Connect / GSConnect 1714-1764, Syncthing 22000 + 21027,
  Steam Remote Play 27031-27036/udp + 27036-27037/tcp.
- `ss` or `ip` change their output: `parseSs()` and `addrProc` in `shell.qml`.
- Quickshell renames `FloatingWindow`, `Process`, `StdioCollector` or `FileView`, or DMS
  moves its cache files or icon font: follow it, as for Wallpapers.
- Build checks in `build_files/build.sh` (after the firewall's): launcher, window, no
  `firewall-app`, `ss`/`ip`/`qs`, title bar line, `.desktop` Exec, `pkexec` setuid, the
  policy's `exec.path`, firewall changes through pkexec, `list` run as `nobody` on a sample
  `local.nft`, and `OniI18n.qml` with the other apps. `oni-pin selftest` covers reset and
  the main account.
- VM test: `scripts/vm-checks/run.sh firewall` (opens the window on the Firewall page, one
  window on a second launch, the SSH rule through DMS's prompt, a new rule saved, edited
  and deleted, off and on, nothing left after closing, no QML errors). By hand: change the password as the main account (the
  disk too: restart), as a second account (the disk stays), reset a second account's
  password as an admin, turn the PIN on, flip Auto-login and press Apply changes in DMS.

### Saved passwords (owner, 2026-12-07)

Owner: Claude Desktop said "no system keyring is available" on another PC. People use
1Password, Bitwarden, Proton Pass or just the keyring; the system should know which,
it should be changeable at any time, and it belongs in the Security app.

**Why the keyring was locked.** The keyring is oo7-daemon (`oo7-daemon.service`, user
unit, enabled in the build; it holds `org.freedesktop.secrets`). Its login collection
opens at login through `pam_oo7` with the login password. `oni-pin password` (the
Security app and `ujust password`) and DMS's Users page change the password with
`chpasswd` as root, which never tells the keyring, so it stayed on the old password and
stayed locked at the next login. Apps that store sign-ins with libsecret (Claude Desktop,
VS Code) then asked for an old password, or said there was no keyring.

**What changed:**
- `oni-pin password` re-keys it as the person after a change (`keyring_follow` →
  `passwords rekey`, old and new on stdin). `--json` answers `"keyring"`: `ok`, `old`
  (it was locked and on another password: the app and the terminal point to Saved
  passwords) or `service` (no keyring running). An open keyring follows whatever
  password it was on: oo7 doesn't check the old one while it's open.
- `passwd` re-keys it too: `-password optional pam_oo7.so` before `postlogin` in
  `/etc/pam.d/passwd` (`build.sh`; tested: old and new reach pam_oo7's chauthtok).
- An admin's reset (`oni-pin reset`) sets the keyring aside, as before. DMS's Users
  page still can't follow; the login notice catches it.
- **Login notice** (`oni-passwords-check.service`, user unit, `graphical-session.target`):
  `passwords login-check` waits 10 s, and if the login collection is still locked says
  "Your saved passwords are locked" with **Fix it** (opens the page) and **Don't show
  again** (`~/.local/state/oni-blue/keyring-check-off`). Skipped with auto-login (nothing
  typed, so locked is normal) and when no keyring file exists yet.

**The helper**, `/usr/libexec/oni-blue/passwords` (Python, as the person, session bus via
`gi`; secrets only on stdin):

| Command | What it does |
|---|---|
| `status` | JSON for the page: `service` (who holds the Secret Service name), `login` (`open`, `locked`, `none`), `autologin`, `ssh`, `sshState` (each agent: `ok`, `closed`, `off` or `sandbox`, below), `sshReady` (`ok` as true and false), `managers` (`here`: `package`, `home`, `flatpak` or empty), `clis` (each command line: true when it runs; a wrapper counts only when its app's Flatpak is installed) |
| `unlock` | Opens it (`UnlockWithMasterPassword` on oo7's `org.gnome.keyring.InternalUnsupportedGuiltRiddenInterface`, a `plain` session) |
| `rekey` | Old, new: opens it with old first (oo7 doesn't check old while it's open), then `ChangeWithMasterPassword` |
| `repair` | Same, after checking new is the login password (`/usr/sbin/unix_chkpwd`, setuid, answers only for your own account) |
| `start-over` | Login password: stops oo7-daemon, renames `login.keyring` and `v1/login.keyring` to `*.before-start-over-<date>`, restarts it (a restart, not a start: a keyring request in between brings it back on the old file), opens the new empty one with that password (a login collection with no file takes the first password). If that fails, it puts the old files back before it answers, so "Nothing changed" is true |
| `ssh-agent NAME` | `keyring`, `1password` or `bitwarden`: writes `~/.config/oni-blue/ssh-agent` and sets `SSH_AUTH_SOCK` in systemd's and D-Bus's environment for apps started from now on |
| `ssh-env` | At login: `gcr-ssh-agent.socket`'s drop-in (`10-oni-blue.conf`) runs it after gcr's own `ExecStartPost` (which sets the keyring's agent, and stays: ssh keeps an agent if the helper fails). It changes `SSH_AUTH_SOCK` only when another agent was picked and its app is still installed (`ssh_choice`), so a removed app gives the keyring's back, and most logins, the greeter's too, run no `flatpak list` or `systemctl` |
| `install NAME` | `bitwarden`, `keepassxc` or `secrets` from Flathub (`--system`; Bitwarden and KeePassXC publish theirs there, GNOME Secrets lives there) |

Agent sockets: the keyring's `$XDG_RUNTIME_DIR/gcr/ssh`, 1Password's
`~/.1password/agent.sock`, Bitwarden's `~/.bitwarden-ssh-agent.sock` (Flatpak:
`~/.var/app/com.bitwarden.desktop/data/.bitwarden-ssh-agent.sock`). Each manager's own
setting turns its agent on. `status` connects to each socket and says what ssh would get
(owner, 2026-12-08: the page showed "turn on its agent" in red while 1Password said "SSH
agent configured correctly", and didn't say why; "maybe we should be more explicit"):
- `ok`: something answers.
- `closed`: the socket is there but nothing answers: the app isn't running. Open it.
- `off`: no socket: its agent is off. The page names the manager's setting.
- `sandbox`: 1Password from Flathub. Its agent stays inside the Flatpak's sandbox (no
  home access, so `~/.1password/agent.sock` exists only in there), even while 1Password
  says it's set up. 1Password's forum has asked for Flatpak SSH agent support since 2024,
  and its staff say the Flatpak doesn't offer it. The page says so and offers **Switch to
  1Password's package** (`ujust install-1password`), which then asks to remove the Flathub copy
  (its vaults are in the account; the native app signs in once). The Password manager row
  says the same, with a **Switch** button. `ujust passwords` prints the same states.
- Not `ok` shows red with **Check again**. After a terminal install, the page looks again
  every 3 seconds for 10 minutes, so it turns to Installed by itself.

**Password managers on the page:**
- 1Password: `ujust install-1password` in a terminal (its RPM, from 1Password's own repo:
  the SSH agent, the CLI's app integration and system unlock don't work in the Flathub
  build, even though 1Password verified it there in March 2026). See ujust install commands. Its browser extension can't reach the app from a
  Flathub browser, which is what we ship: 1Password says the browser and the app must both
  be native. The extension signs in on its own instead. The page said "browser link" until
  2026-12-08.
- Bitwarden, KeePassXC and GNOME Secrets: Flathub, installed from the page. GNOME
  Secrets opens the same KeePass files as KeePassXC, with fewer settings.
- Bitwarden's "Unlock with system authentication" needs its polkit action
  (`com.bitwarden.Bitwarden.unlock`), which a Flatpak can't install: the image ships
  Bitwarden's own file, unchanged, in `/usr/share/polkit-1/actions/` (GPL-3.0, from
  `bitwarden/clients`; the header comment says where).
- Proton Pass (owner, 2026-12-08: "not only... the command line utilities, but the actual
  desktop applications with them as well"): `ujust install-proton-pass` in a terminal. It
  runs `ai-tools install proton-pass`: pass-cli first, then the app from the `.deb` that
  Proton's own version file names (`proton.me/download/PassDesktop/linux/x64/version.json`,
  the newest `Stable` release, checked against its `Sha512CheckSum`), unpacked into
  `~/.local/share/oni-blue/apps/proton-pass` like the AI Tools apps, with the keyring flag
  (it's Electron) and the daily update. The row lives in ai-tools under "Password
  managers", which the AI Tools window and `ujust ai` list don't show. Proton builds the app
  for x86 only: on ARM the recipe installs pass-cli and says so. Its Flathub build
  (`me.proton.Pass`) isn't Proton's (unverified), so Bazaar hides it.
  The program is `usr/lib/proton-pass/Proton Pass`, with a space: menu entries quote it
  the Desktop Entry way (double quotes, `exec_quote` in ai-tools; DMS's launcher and `gio`
  read that), and `TryExec=` stays unquoted.
- Installed ones open with `uwsm app -- <desktop id>`. The helper picks the first of each
  manager's entries that's there and not hidden, as launchers do. 1Password 8.12 renamed
  its entry to `com.onepassword.OnePassword.desktop` and still ships `1password.desktop`
  with `Hidden=true`, which uwsm refuses ("Entry ... is hidden"), so Open did nothing until
  2026-12-08. Checked in the VM on 1Password 8.12.48: Open shows its window.
- **Other password managers**, a card of links to each maker's download page (owner,
  2026-12-07: "get all the popular ones in there. Dashlane, if there are Linux versions"):
  Dashlane, NordPass, LastPass and RoboForm work through their browser extensions; Keeper
  and Enpass also have a Linux app on their website. None is on Flathub from its maker,
  so the image doesn't install them. Links checked 2026-12-07.

**For apps and AI agents** (owner, 2026-12-07: "install the related CLI tools so apps
can use it easily... Claude can use it without an issue"). Each manager's command line,
on every account's PATH, so an agent can fetch a secret without anyone pasting it:

| Command | Manager | From |
|---|---|---|
| `op` | 1Password | `ujust install-1password` (`1password-cli`) |
| `bw` | Bitwarden | The Bitwarden Flatpak's own `/app/bin/bw` (x86_64 only), through a wrapper |
| `rbw` | Bitwarden, unofficial | Fedora. Works without the app. Fedora's 1.13.2 has no SSH agent (that's 1.14) |
| `pass-cli` | Proton Pass | `ujust install-proton-pass` (with the app; `install-proton-pass-cli` for pass-cli alone), Proton's installer into `~/.local/bin` |
| `keepassxc-cli` | KeePassXC and GNOME Secrets files | The KeePassXC Flatpak, through a wrapper (it can read files anywhere in your home) |
| `pass`, `gopass` | The Unix password store | Fedora |
| `lpass` | LastPass | Fedora (`lastpass-cli`) |
| `secret-tool` | The keyring | Fedora (libsecret) |

- `/usr/libexec/oni-blue/bin/bw` and `keepassxc-cli` link to `flatpak-cli`, like the
  slicers' commands (3D printing and maker boards). With the app installed it runs `flatpak
  run --command=...`, sharing the folder it starts in and the folder of every path in its
  arguments: Bitwarden's Flatpak sees only Downloads, so `bw export -o ~/backup/x.json`
  and `bw import ... ~/pw.csv` need that. Without the app it says which one to install
  (and, for bw, that rbw works now) and exits 127. On ARM, Bitwarden's Flatpak has no
  `bw` (Flathub builds it for x86 only): the wrapper says so, and the page doesn't show it
  as Ready.
- That folder goes last on PATH, so a real install wins: `/etc/profile.d/oni-blue-bin.sh`
  for shells, `/usr/lib/environment.d/60-oni-blue-bin.conf` for apps started from the
  desktop (Claude Desktop, the AI Tools window). The build checks both, and that sourcing
  the profile file twice adds it once.
- The page shows each with Ready, or Install where we can install it. Install gets the
  desktop app with its command line (owner, 2026-12-08): `op` comes with 1Password, `bw`
  and `keepassxc-cli` with their Flatpaks, `pass-cli` with Proton Pass. Its hint names the commands that hand a secret to a program
  without printing it: `op run`, `pass-cli run`, `gopass env`.

**Browsers and Electron apps** (owner, 2026-12-08). Chromium picks where to keep secrets
by the desktop's name, and Hyprland isn't one it knows. Two parts of it answer differently:
- Chromium's newer key code (`os_crypt_async`, `FreedesktopSecretKeyProvider`) picks the
  keyring on a desktop it doesn't know. Browsers use it for saved passwords and cookies,
  and Electron apps for cookies. Checked 2026-12-08 on Hyprland with no flag: Chromium 158
  and Chrome 158 from Flathub saved cookies with the keyring's key (`v11`, not `v10`), and
  so did Slack. Browsers need nothing.
- Electron's `safeStorage` (an app's own tokens and keys) still uses the older code in
  Electron 45, which falls back to "basic": a key that's the same on every computer.
  Signal's own program, started with nothing set, kept its database key in plain text.
  Electron's main branch dropped the older `safeStorage` methods in September 2026, so
  this may go away as apps update; the VM check prints a note when it does.
- ONI-299 (2026-12-07) added `--password-store=gnome-libsecret` to Flathub browsers'
  flags files, before the first point was known. It was taken out on 2026-12-08. A line
  it left behind (under `# ONI BLUE: keep saved passwords and cookies in the keyring`)
  says what the browser does anyway; deleting it changes nothing.

`/usr/libexec/oni-blue/electron-keyring` sets the store for the Electron apps it knows. It
runs at login (`oni-electron-keyring.service`) and when `exports/share/applications`
changes in `/var/lib/flatpak` or `~/.local/share/flatpak` (`oni-electron-keyring.path`).
Flatpak writes those entries last, once the app's files are in place, so Signal has its
setting before its first start. `electron-keyring --list` shows what it found.
- Flatpaks get one variable in the account's Flatpak override (`flatpak override
  --user`, kept in `~/.local/share/flatpak/overrides/<id>`), only for the apps in its
  `ENV_APPS` list and only when the app may talk to `org.freedesktop.secrets` (its
  `metadata`, then the system's and the account's overrides). An override that already
  sets or unsets that variable (yours or the system's) stays; flatpak writes an unset one
  as `NAME=` plus `unset-environment=NAME;`.
  - Signal (`org.signal.Signal`): `SIGNAL_PASSWORD_STORE=gnome-libsecret`. Flathub's
    launcher passes it as `--password-store`; its own default is `basic`, with a warning
    at the first start that this skips. Signal moves an older account's plain-text
    database key into the keyring and keeps the plain copy until a restart proves the
    keyring's copy opens. After that, a start on `basic` stops at "Database error" until
    the variable is back, so the script puts ours back if the override file is deleted.
    Opt out before the move: `flatpak override --user --env=SIGNAL_PASSWORD_STORE=basic
    org.signal.Signal`.
  - Slack (`com.slack.Slack`, which calls `safeStorage`): its launcher passes nothing.
    After `XDG_CURRENT_DESKTOP` and `DESKTOP_SESSION`, Chromium checks
    `GNOME_DESKTOP_SESSION_ID`, which the script sets; nothing else in the app reads it
    (GTK and portals read `XDG_CURRENT_DESKTOP`). Chromium in Slack then takes the desktop
    for GNOME wherever it asks, proxy settings included: a proxy set only in `http_proxy`
    may stop applying to Slack. Opt out: `flatpak override --user
    --unset-env=GNOME_DESKTOP_SESSION_ID com.slack.Slack`.
  - Not Discord: its Flathub package has no `org.freedesktop.secrets` permission, and
    granting it would let Discord read every secret in the keyring.
  - Add an app only after reading its launcher and what it does when the store changes.
- VS Code (`ujust install-vscode`, `/usr/bin/code`) reads `"password-store"` from
  `~/.vscode/argv.json`. The script writes the file with it if it's missing (VS Code then
  keeps it), or adds the key after the opening brace of an existing one. A file that
  already mentions `password-store` stays, and so does one it can't parse (JSON with
  comments and trailing commas). Without it VS Code can't encrypt on Hyprland (its trace
  log says "Encryption is available: false") and keeps secrets in memory only, so
  sign-ins such as GitHub's are gone at its next start.
- VM check `electron-keyring` (24 of 24 on 2026-12-08): installs Signal and Slack from
  Flathub (a rerun takes them out first), and checks:
  - the variable appears by itself, and a person's own value or unset variable stays;
  - Signal moves an older plain-text key into the keyring and opens it after a restart;
  - Signal's program on its own picks basic, and the keyring with `GNOME_DESKTOP_SESSION_ID`;
  - Slack runs with it;
  - VS Code (Microsoft's tarball, linked as `/usr/bin/code` for the test) gets the key in
    `argv.json`, and can encrypt with it but not without it.

**One password at start-up** (owner, 2026-12-08: one password at start-up, and every app
discussed working with the keyring). How the pieces fit:
- Keyring: oo7-daemon (`pam_oo7`), with GNOME Keyring's D-Bus API, so apps can't tell.
- Signing in: the login screen (password or PIN); auto-login is optional, main account
  only. Disk and login password are one (`oni-pin password` changes both).
- With auto-login the keyring keeps the login password. On an encrypted disk the password
  typed at start-up opens it (below); without encryption it asks once.
- Browsers: nothing to set. Flathub's Chromium and Chrome pick the keyring by themselves
  (measured above).
- Electron apps' own sign-ins: Signal, Slack and VS Code (above), Claude Desktop and Hermes
  Desktop (`ai-tools`).
- SSH agent: the keyring's (gcr), 1Password's or Bitwarden's, picked on the page.
- 1Password: `ujust install-1password`; locks with the screen (below). Its browser
  extension can't reach the app from a Flathub browser, so it signs in on its own.

Added:
- **Auto-login opens the keyring with the start-up password**, as GDM does.
  `oni-autologin-keyring.service` (root, every start, `Type=exec`, before the login
  screen, `KeyringMode=shared`) runs `/usr/libexec/oni-blue/autologin-keyring` for
  greetd's `[initial_session]` account. It drives the PAM service `oni-keyring-open`:
  - `pam_systemd_loadkey` takes the password systemd-cryptsetup keeps in root's keyring
    for 150 s (`cryptsetup`, or `tpm2-pin` with the chip);
  - `pam_unix use_first_pass` checks it's the account's;
  - `pam_oo7` stashes it, and once `/run/user/<uid>/oo7-pam.sock` exists (up to 300 s)
    the session step hands it to oo7-daemon, as at a typed login.

  A program can't set `PAM_AUTHTOK` itself, hence the PAM service. oo7 takes the socket
  from root or the account only. With no key or another password nothing happens, and the
  keyring asks when an app needs it. The Security app's Auto-login page and the guide say so.
  When `pam_oo7`'s session step fails, the journal says so and the unit fails (it used to
  log the handover either way).
- **1Password locks when the screen locks.** 1Password's own setting doesn't notice a
  lock on Hyprland. DMS's lock screen sets logind's `LockedHint`, and
  `oni-1password-lock.service` (user, `graphical-session.target`, only where
  `/usr/bin/1password` or `/opt/1Password/1password` exists) runs
  `/usr/libexec/oni-blue/lock-1password`. That script watches the session with
  `gdbus monitor` and runs `1password --lock` (timed out) when 1Password is running. It
  never starts 1Password itself. Memory: 1.5 MB (`MemoryCurrent`, VM, 2026-12-08), and
  only on PCs with 1Password.

Left out, and why:
- **A keyring with no password.** A plain-text file of every app's sign-ins.
- **Browser flags.** They change nothing here.
- **Placing the 1Password extension.** Flathub browsers take extensions from their store,
  and the link to the app wouldn't work anyway.

VM check `keyring-apps` (35 pass on 2026-12-08): auto-login with no key, a wrong one,
`cryptsetup` and `tpm2-pin` (stand-ins for systemd-cryptsetup's); the lock with a stand-in
`1password` (the real one needs an account); Chromium and Chrome from Flathub with no flag
(`v11` cookies); the backend Electron's older code picks (`Selected backend for OSCrypt` at
`--v=1`): Claude Desktop and Signal pick `GNOME_LIBSECRET`, and Slack gets its variable but
picks only when someone signs in, which the check can't do; Discord, Bitwarden and KeePassXC
start.

Real start-up, 2026-12-08: a fresh encrypted install with a TPM chip (`VM_TPM=1`, the
unattended installer, password typed at "Please enter TPM2 PIN"). On 45.20261207.94 the
keyring stayed locked after auto-login; with these files it said "handed the start-up
password to oni's keyring" 2 s after the login screen started, and `secret-tool store`
worked with no prompt.

**Should the keyring sync with a password manager?** (owner, 2026-12-07). No. Every
desktop has two layers: the system keyring, where apps keep their own sign-ins
(Keychain on macOS, Credential Manager and DPAPI on Windows, the Secret Service here),
and the password manager, where you keep yours. None syncs the two. Apps write
machine-specific tokens to the keyring all the time; copying those into a vault adds
clutter, and a vault that answered every app's keyring call would have to stay unlocked.
Here the keyring is oo7-daemon, GNOME Keyring's successor with the same D-Bus API and
file format, so anything written for GNOME Keyring works (Hermes's optional keyring use
goes through that API; Hermes keeps its API keys in `~/.hermes/.env`). KeePassXC can
act as the Secret Service instead (its own setting), but only one program can hold that
name, so oo7-daemon would have to stop; we don't set that up.

**To update it:**
- oo7 renames or drops the guilt-ridden interface (`UnlockWithMasterPassword`,
  `ChangeWithMasterPassword`): `unlock_with()` and `change()` in the helper. Check
  "Incorrect secret" is still the wrong-password error.
- A manager moves its socket, desktop file or Flathub id: `agents()` and `MANAGERS` in
  the helper, `managers` in `shell.qml`. A command line: `CLIS` in the helper, `cliRows`
  in `shell.qml`, the wrappers. A link: `otherManagers` in `shell.qml`.
- Bitwarden changes its polkit file (`apps/desktop/resources/com.bitwarden.desktop.policy`
  upstream): copy it again.
- `ujust passwords [status|ssh NAME]` does the terminal side.
- Tests: `scripts/test-security/run.sh` (stand-in `bin/passwords`: locked with auto-login,
  locked, open with 1Password); VM: `scripts/vm-checks/run.sh passwords`.

## Idle memory (RAM)

Goal (README principle 4): little RAM in use right after login with nothing open.
"Used" means `MemTotal - MemAvailable` (what `free` and DMS show).

**Measure it.** Install from the ISO into a VM, log in, reboot, log in again, wait 3
minutes, then run `scripts/vm-mem-report.sh` as root inside the VM (README → Testing
in a virtual machine shows how; it writes back to `output/vmshare/`). It lists used RAM, each process's private memory, cgroups, kernel
slabs, running services and boot times. Measure after a reboot. Restarting DMS in
place doesn't give a fair reading: Hyprland keeps about 120 MB more after each DMS
restart, and the screen stops updating after you switch to a text console and back.
With the SPICE viewer (the default when `remote-viewer` is installed) the VM has a
vdagent channel, so `spice-vdagent` (the VM's guest agent) runs and starts GVFS's five
volume monitors plus GNOME Online Accounts (about 25 MB). Real hardware has no SPICE:
leave them out when you compare, or measure with `VM_HEADLESS=1` or `VM_GTK=1`
(found 2026-12-01 by stopping the monitors and restarting each login process).

**Where it goes** (2026-11-29, 8 GB VM, 1280x800, after login):

| | Software drawing (`VM_NOGL=1`) | GPU drawing |
|---|---|---|
| Used | 1241 MB | 1083 MB |
| DMS (`qs`), private | 318 MB | 205 MB |
| Hyprland, private | 123 MB | 75 MB |

- The kernel's share is fixed: about 110 MB of slab, `min_free_kbytes` and other
  reserves count as used. The kernel set `min_free_kbytes` to 66 MB (for large pages);
  Oni Blue sets 16 MB (`/usr/lib/sysctl.d/60-oni-blue-memory.conf`, ONI-133), which
  still keeps room for network and disk drivers. A file in `/etc/sysctl.d/` named after
  `60-oni-blue-memory.conf` (for example `99-mine.conf`) wins; `60-local.conf` loses, and a
  file with the same name replaces all three settings in it. Low memory has the rest.
  firewalld (off since 2026-12-01, out of the image since 2026-12-20; 54 MB resident when
  it ran, measured 2026-12-20): our own nftables rules guard the network the same way,
  with no program running (see Firewall).
- Screen size barely matters: 2560x1600 used 12 MB more than 1280x800 (`VM_RES`).
- DMS is the biggest part. Its windows load on demand already (LazyLoader). DMS sets
  its own allocator options (`MALLOC_CONF`), so changing them saved nothing.
  `QSG_RENDER_LOOP=basic` saved nothing. Turning off our six DMS plugins made no
  measurable difference.
- DMS's shell files: the `dms` program carries its own copy of the shell and unpacks it
  into `/run/user/<uid>/dms-shell/<rev>` at the first start of each login (1845 files,
  about 53 MB in DMS 2.2.1). `/run/user` is memory, so that's 53 MB per logged-in user
  until logout, which can only go to swap. Until DMS 2.2 the dms package also installed
  the same files on disk (`/usr/share/quickshell/dms`), and `DMS_SHELL_DIR` in
  `dms.service.d/10-oni-blue.conf` made DMS read that copy instead (owner approved
  2026-12-01; measured 2026-11-29: 1060 MB used before, 1015 MB after). DMS 2.2 ships no
  such folder, so the setting went, as planned ("remove the setting, don't copy files
  in"). Another way, not taken: unpack DMS's files at build time into `/usr` and point
  `DMS_SHELL_DIR` there (`/usr/share/oni-blue/dms-shell`, copied unchanged from
  `dms doctor`'s unpacking, checked byte for byte). The owner said "not now"
  (2026-12-20), so `.claude/rules/dms.md` still bans it. Read from the 2.2.1 source, not
  measured: it would save about 36 MB per user, not 53, for about 53 MB more image.
  DMS checks only that `shell.qml` is there (`shellapp.go`), never the version, so
  nothing would catch a folder from another dms. And dux-qt-runtime copies every
  `.qml`/`.js` file whose time is 1 or less into `$XDG_RUNTIME_DIR/quickshell/vfs`
  (`toolsupport.cpp`); ostree sets every file time in `/usr` to 0, so about 16 MB would
  still land in memory per user. DMS's own unpacking stamps real times, so the runtime
  only links to it.
- DMS is two programs: the shell (`dms qs -p /run/user/<uid>/dms-shell/<rev>`, the big
  one, on dux-qt-runtime; before DMS 2.2, `qs -p`) and its helper `dms run` (about 90 MB
  PSS, but only about 10 MB its own; the rest is its program file, shared and
  reclaimable). DMS's process list names both after the first
  menu entry whose Exec runs `dms`, so our entries never do: "Help: Keyboard Shortcuts"
  runs `/usr/libexec/oni-blue/keyboard-help` (the build checks). Before that, DMS
  showed up there as two "Help: Keyboard Shortcuts" (owner's laptop, 2026-11-29).
- DMS's screen frame and background blur (`frameEnabled`, `blurEnabled`) together cost
  about 48 MB in `qs` and 15 MB in Hyprland. New accounts start with both on: the frosted
  bar and panels (owner, 2026-11-29) and the connected frame (owner, 2026-11-30). Window
  opacity and blur are DMS's settings (see Window glass).
- Other always-on parts: GeoClue 21 MB (only after `ujust location on`; otherwise it
  stops 60 s after login, checked 2026-11-29), Xwayland 17 MB (Hyprland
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
  `build_files/build.sh`). Setup never starts it (it finds the city once,
  then stops); `ujust location on` does. The owner's rule: nothing
  privacy-related (location, data sent to a service) is on or pre-selected by default.
  GeoClue looks the place up at BeaconDB (nearby Wi-Fi, or the internet address).
- Without a fix from GeoClue, the daemon's `GetLocation()` asks ip-api.com once. It runs
  only when something wants a location: weather with Auto location
  (`Services/LocationService.qml` subscribes only then), or night mode and the automatic
  theme set to "Use IP Location". None of those is on in /etc/skel. Night mode with a
  latitude and longitude (what the installer writes) asks nothing: upstream
  `core/internal/server/wayland` `getLocation()` returns them first (checked 2026-11-30).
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
  chronyd (systemd-timesyncd off), NetworkManager, PipeWire, one password
  agent (DMS), one notification daemon (DMS), screenshots and color picking through
  DMS (grim, slurp and hyprpicker stay as tools, not running). GNOME parts that run
  do jobs DMS doesn't: the GTK portal (file pickers), gvfs (trash, phones, network
  shares), accessibility and dconf.
- The login screen (DMS's greeter and its own Hyprland, user `greeter`) exits after
  login; only the small greetd daemon stays (not measured yet). GDM, before 2026-12-01,
  kept about 2 MB and started colord.

**Cut so far:** GDM and the GNOME desktop (2026-12-01, greetd and DMS's greeter
instead; not measured yet), tuned (power-profiles-daemon instead), ModemManager, firewalld (our
nftables rules instead, 2026-12-01; 54 MB resident when it ran, measured 2026-12-20), the second
password agent (hyprpolkitagent: about 40 MB, and it blocked DMS's own prompt), DMS's
Digital wellbeing for new accounts (`wellbeingEnabled: false`: it logged app use to
disk every minute), DMS's frame for new accounts (2026-11-29; frame and background blur together, software
drawing: 1232 MB used before, 1166 MB after; background blur came back the same day for
the look), the second clipboard history
(cliphist, 2026-11-29). Before adding anything that runs at every login, measure it this
way. Differences under about 20 MB are within the noise between two boots.

The low-memory notice (2026-12-20) keeps `journalctl -f` and a bash loop running: about
1 MB private (journalctl measured 0.6 MB anon, 1.7 MB PSS, no CPU at rest), no disk
writes. Its Python lookup runs only when something is closed.

**DMS settings that don't help at idle** (checked in its source): the audio visualizer
runs `cava` only while music plays; the CPU and RAM bar widgets poll the daemon every
3 s but hold almost nothing; wallpapers are decoded at screen size, so a 4K file costs
no more than a small one.

### RAM saver

`/usr/libexec/oni-blue/ram-saver` (`ujust ram-saver on|off|status`, and `seed` from the
installer) turns off DMS's `frameEnabled`, `frameBlurEnabled` and `blurEnabled`, sets
`hyprlandWindowOpacity` to 100 and disables the `windowTransparency` plugin. Owner,
2026-12-01: blur and transparency only; shadows, the dock and animations stay.

- While DMS runs it changes things only through DMS's IPC (`settings get|set`,
  `plugins status|enable|disable`). The installer writes the new account's files
  directly, since DMS isn't running yet. Nothing in DMS is changed.
- What it changed is saved in `~/.local/state/oni-blue/ram-saver.json`. `off` puts a key
  back only if it still holds RAM saver's value, so a later change in DMS Settings stays.
  No record (an account made before this): `off` uses `/etc/skel`'s values.
- A key DMS refuses (renamed in an update, or locked by policy): `on` undoes the keys it
  already set and names the key. After a DMS update, check the four keys still exist in
  `Common/settings/SettingsSpec.js` (`oni-update-dms`).
- Recommended (picked in the installer, said by `status`) when MemTotal is under 5.5 GiB
  or there is no GPU render node (`/dev/dri/renderD*`), the same test the installer runs
  (`ram-saver recommend`). It never switches by itself.
- Tests: `scripts/test-autoinstall/run.sh` (the installer's seed); in the VM, `on`, then
  change a key in DMS Settings, then `off`: that key stays yours.

## Low memory

Goal (owner, 2026-12-19): when RAM runs out, the desktop stays usable. The pointer moves,
`Ctrl+Shift+Esc` opens DMS's task manager, and the program using the memory is closed
within seconds instead of the desktop freezing for minutes. Nothing here writes to the
disk, and every part reaches installed PCs with a normal update and restart.

**What went wrong before** (the owner's PC, 30 GB of RAM, 2026-12-14 to 12-19). The 8 GB
zram was full, much of it old files in `/tmp`, which is RAM too and which no close can
free. With swap full, the kernel can only drop program files and read them back (MGLRU's
`get_swappiness()` is 0 when no swap is free): 2 TiB re-read in five days, and the
desktop stalled for minutes at a time. systemd-oomd never acted: 80% memory pressure for
20 s never held. The kernel's OOM killer acted three times, late. Twice it picked a
0.6 GB Electron renderer (`oom_score_adj` 300), once while two 4 GB `node` processes
lived on. Each time systemd then stopped the whole app (`OOMPolicy=stop`).

**What ships:**

| Part | File | What and why |
|---|---|---|
| Thrash guard | `/usr/lib/tmpfiles.d/oni-blue-mglru.conf` | MGLRU `min_ttl_ms` 1000: when kswapd can't keep even the last second of use in RAM, the kernel runs its OOM killer at once. The kernel doc's value for desktops (`Documentation/admin-guide/mm/multigen_lru.rst`; 3000 risks early kills). `w-`: no error on a kernel without MGLRU. SELinux allows it (`systemd_tmpfiles_t` may write `sysfs_t`). Off on the live stick (`installer/build.sh` links it to `/dev/null`): the install copies through `/tmp`, and a slow copy beats a half-written disk |
| Swap tuning | `/usr/lib/sysctl.d/60-oni-blue-memory.conf` | `vm.swappiness = 180`: zram is far faster than reading files back, so idle app memory goes to zram before program files are dropped (200 would mean app memory only). `vm.watermark_boost_factor = 0`: a boosted kswapd reclaims file pages only (`sc.may_swap = !nr_boost_reclaim` in `balance_pgdat`), which can trip the guard while zram still has room. Neither changes MemAvailable (ONI-133) |
| zram | `/usr/lib/systemd/zram-generator.conf` | zstd (about 30% more in the same RAM than lzo-rle and lz4; Fedora's kernel builds it in on every arch). Size `max(min(ram, 8192), min(ram / 2, 16384))`: Fedora's up to 16 GB of RAM, then half of it, at most 16 GB (tested with the real generator: 4 GB → 3.9 GB, 16 GB → 8 GB, 32 GB → 15.6 GB, 64 GB → 16 GB). Written over the file from Fedora's `zram-generator-defaults`, its only file. The package stays, so Fedora's off switch, `rpm-ostree override remove zram-generator-defaults`, still deletes it. Removing the package from the image would turn zram back on for anyone who used that switch: rpm-ostree drops an override whose package left the image, and nobody is told. The build checks the package still owns the file Never ship a drop-in in `zram-generator.conf.d`: it would turn zram back on for someone who turned it off with an empty `/etc/systemd/zram-generator.conf` |
| `/tmp` age | `/usr/lib/tmpfiles.d/tmp.conf` (edited by `build.sh`), `oni-blue-tmp.conf` | Files unused for 3 days (systemd's 10). Edited in systemd's own file, so a person's `/etc/tmpfiles.d/tmp.conf` still replaces it; a separately named file would beat theirs and log a duplicate line at every run. `oni-blue-tmp.conf` keeps Chromium and Electron's `SingletonCookie` (without it the next launch kills the running app: Chromium bug 40912479, fixed upstream 2026-12-12; drop the two lines once apps ship the fix) and Java's `hsperfdata_*` |
| Session floor | `/etc/uresourced.conf` (edited by `build.sh`) | `[ActiveUser] MemoryMin=1280M` (Fedora's 250M). uresourced gives it to the active user's slices and, through `[SessionSlice]`, which follows `[ActiveUser]`, to `session.slice`; at most 10% of RAM (`MaxMemoryMin`). Whole numbers only: uresourced reads `1.25G` as 0. Keep `CPUWeight=` and `IOWeight=` under `[ActiveUser]` (the build checks them): uresourced may read a missing one as 0. An `/etc` file: a PC whose copy was never edited takes the new value in the update's merge; an edited copy keeps its own |
| Shell | `/usr/lib/systemd/user/dms.service.d/30-oni-memory.conf` | `Slice=session.slice`, as uresourced does for gnome-shell, PipeWire, dbus and gvfs (its `00-uresourced.conf` drop-ins). `MemoryMin=384M`. `RestartSteps=5` and `RestartMaxDelaySec=10s`: each restart waits longer, from 1.23 s up to 10 s, so quick repeated kills never reach the start limit (5 starts in 10 s). The wait doesn't come back down: from the 6th automatic restart of a login each one waits 10 s, until `dms restart` (systemd resets the count only on a start by hand, and DMS sends no `RESTART_RESET=1`). A restart while locked costs two starts (`oni-dms-relock.service`, Sleep and battery), and a DMS stopped at the limit leaves a locked screen with no lock screen |
| Compositor | `/usr/lib/systemd/user/wayland-wm@.service.d/30-oni-memory.conf` | `MemoryMin=256M` (Hyprland and Xwayland use about 200 MB). uwsm already runs it in `session.slice` |
| oomd's reach | `/usr/lib/systemd/user/-.slice.d/50-oni-oomd.conf`, `session.slice.d/50-oni-oomd.conf`, `app.slice.d/50-oni-oomd.conf` | Fedora's `slice.d/10-oomd-per-slice-defaults.conf` watches every user slice at 80% for 20 s, the user's root slice (`user@UID.service`) and `session.slice` too. `ManagedOOMMemoryPressure=auto` there, since oomd's pick under them can land on the compositor, DMS, PipeWire or dbus; `app.slice`, `app-graphical.slice`, `background.slice`, the user's `user.slice` and `system.slice` stay watched. `ManagedOOMSwap=auto` on `app.slice` answers Fedora systemd 262.3's `app.slice.d/10-oomd-app-slice-swap-defaults.conf`: with RAM and swap over 90% it closes the whole app holding the most swap, often an idle one, and ignores `avoid` |
| One process per close | `/usr/lib/systemd/user.conf.d/50-oni-blue.conf` | `DefaultOOMPolicy=continue`: a kernel close takes one process, not its unit (one tab, not the browser; a program run in a terminal, not every terminal window; Xwayland, not the session). Login sessions work this way since systemd 253. DMS still comes back: `dms run` exits with 128+signal when `qs` dies (dux-go `shellapp/supervise.go`), so `Restart=on-failure` applies |
| Plugin launches | oniLauncher (Run, terminal, links), What's new, Security | Through `/usr/libexec/oni-blue/launch`, so each gets its own unit (uwsm's, with `ExitType=cgroup`) instead of running inside DMS's protected one. launch doubles every `$` first, since systemd expands `$` in a unit's command line (a Run command like `$HOME/bin/x` would vanish). In safe mode, which has no uwsm and keeps its settings folders in memory, launch starts the app in place with `setsid -f` |
| Notice | `/usr/libexec/oni-blue/oom-notice`, `oom-notice-app`, `/usr/lib/systemd/user/oni-oom-notice.service` | Says which app was closed, with its icon and a **System Monitor** button (`dms ipc call processlist open`). systemd's user manager writes `<unit>: The kernel OOM killer killed some processes in this unit.` (`MESSAGE_ID=fe6faa94e7774663a0da52717891d8ef`) or `systemd-oomd killed N process(es)` (`d989611b15e44c9dbf31e3c81256e4ed`) to the person's own journal, which every account can read (persistent journal, split by user). `journalctl --user -f -n0 -o cat --output-fields=USER_UNIT` follows just those; it waits 3 s so one close that logs a few lines (`app.slice` repeats it) gives one notice per app, and names an app again only after 10 minutes, kept in memory: nothing is written. `oom-notice-app` turns the unit into the app (patterns below), with Python's GioUnix for the menu name in the person's language and the icon; PyGObject is loaded only per close (about 37 MB for 0.1 s). A unit still running after the 3 s lost one process: "Part of … was closed", the tab or window may need to reload. In `session.slice`, so it runs under the session's floor. Units that are no app say nothing: slices, `dms.service` (a terminal DMS starts runs in there), systemd-run's `run-p…` |

**Who gets closed.** The kernel picks by size plus `oom_score_adj` (one point is
(RAM + swap) / 1000: 46 MB on 30 GB of RAM with its 15 GB of zram). Chromium and Electron
set their renderers to 300 and everything else is at 200, so renderers go first unless
the hog is about 4.6 GB bigger. With `DefaultOOMPolicy=continue` that costs a tab, not
the app. Kernel 7.3 can't pick by cgroup (BPF OOM isn't merged). Kills show as
`invoked oom-killer` in `journalctl -k`.
Every account sees its own: `journalctl --user MESSAGE_ID=fe6faa94e7774663a0da52717891d8ef`
(kernel) or `d989611b15e44c9dbf31e3c81256e4ed` (oomd); `journalctl -k` needs wheel or adm.

**From a unit to an app** (`oom-notice-app`, first match wins; systemd writes `-` in an id
as `\x2d`): `app-dms-<id>-<base36>.scope` (DMS's dock and launcher, so oniLauncher too;
`LaunchUnit.js`), `app-Hyprland-<id or command>@<8 hex>.service` (`uwsm app -t service`:
our `launch`), `app-Hyprland-<id or command>-<8 hex>.scope` (`uwsm app`: key bindings),
`app-<id>@autostart.service`, `app-flatpak-<id>-<n>.scope`, `app-<id>-<pid>.scope`
(Chromium and Electron move into one of their own; Helium's is `org.chromium.Chromium`,
so the process name, while it's still in the scope, is tried before the id). Then the menu
entry: `<name>.desktop`, else one whose `StartupWMClass` or program matches, else the id's
last part. A wrapper (`sh`, `env`, `flatpak`…, `WRAPPERS`) never matches a program: a
command typed into the launcher's Run box runs as `sh -c` and is named "sh". GLib skips an entry whose program isn't installed. If DMS stops naming its launch
scopes this way (`DMS_DEFAULT_LAUNCH_PREFIX`, set inside the `dms` program), its launches
stay in `dms.service` and say nothing.

**Not used** (checked against kernel 7.3, systemd 262 and Fedora 45, 2026-12-19):
- `OOMScoreAdjust` on DMS or the compositor: children inherit it (`systemd-run --scope`
  and `uwsm app` scopes run the app in place), so every app they start would rank below
  PipeWire and dbus, and the kernel would close the session before an app hog. Another
  distribution's -500 on its session units has the same flaw.
- `ManagedOOMPreference=avoid`: no oomd rule watches the session any more.
- `vm.page-cluster = 0`: next to no effect on zram on kernel 7.3 (swap-in from a
  synchronous device skips readahead). `vm.watermark_scale_factor`: raises "used" RAM
  (ONI-133).
- Disk swap, zswap with a swapfile, zram writeback: they write memory to the disk (wear,
  and plain text on unencrypted installs). Revisit zswap once virtual swap is in Fedora's
  kernel. Recompression: zram-generator 1.2.1 never schedules it, writes a second
  algorithm's options where the kernel rejects them, and ignores `(type=idle)`; with zstd
  first it saves about 3%. `zram-resident-limit`: swap writes fail at the cap and reclaim churns.
- earlyoom, nohang, lower oomd limits, OOMRules: a second killer, or faster whole-unit
  kills; the guard already acts in seconds.
- A smaller `/tmp` (`size=25%`): the size is a cap, not memory in use. systemd tried 10%
  and went back to 50% after small installs broke, and the live installer copies through
  `/tmp`.
- cgroupify for browsers, per-app `MemoryMax`, `MemoryHigh` on `app.slice`, sched_ext,
  realtime Hyprland (removed upstream 2026-11-04), BFQ, SysRq f (the kernel's same pick),
  a force-kill key (`Ctrl+Shift+Esc` opens the task manager).

**Limits.** No close frees `/tmp` or `/dev/shm` (both RAM): only the 3-day age does, and a
busy AI tool can still keep days of scratch there. GPU memory (GTT) counts for no process.
DMS's own launches that skip a scope (a terminal from its launcher, custom commands) still
run inside `dms.service` and share its floor. Safe mode and the login screen run outside
these units: only the kernel parts apply there. `systemd-tmpfiles-clean.timer` counts time
awake, so a laptop that sleeps a lot cleans less often. `rpm -V systemd uresourced zram-generator-defaults`
lists `tmp.conf`, `uresourced.conf` and `zram-generator.conf` as changed: on purpose.

**Checks.** `build.sh`: every file and its settings, the two in-place edits (it stops if
Fedora changes those lines), that Fedora's package still owns `zram-generator.conf`, `CONFIG_LRU_GEN_ENABLED` and `CONFIG_ZRAM_BACKEND_ZSTD` in every kernel, and
that Fedora's oomd drop-ins sort before ours (systemd applies drop-ins by name, last
wins). `self-test`: zstd, the guard, DMS's slice. In a VM after `vm-update`:
`scripts/vm-checks/check-round.sh` (it also checks that launch hands a command over with
its `$` intact); `oomctl dump` lists no `session.slice` and no bare
`user@1000.service`. The notice: `scripts/test-oom-notice/run.sh` offline (CI runs it), and in the VM
`scripts/vm-checks/check-oom-notice.sh` fills RAM from a scope named like a DMS launch of
Wallpapers and checks the notice names it. Then fill RAM from a terminal with data zram can't shrink:

```sh
python3 -c 'import os; a = [os.urandom(64 << 20) for _ in iter(int, 1)]'
```

Within seconds the kernel closes that `python3` (`journalctl -k`), the pointer keeps
moving, `Ctrl+Shift+Esc` opens and the terminal stays open.

**Re-check after updates:**
- systemd: Fedora's oomd files (`slice.d/10-oomd-per-slice-defaults.conf`,
  `app.slice.d/10-oomd-app-slice-swap-defaults.conf`) and `oomctl dump`.
- Fedora's `zram-generator-defaults` (its changes no longer reach us; the build stops if
  the file moves to another package) and zram-generator releases.
- uresourced: the build stops if `MemoryMin=250M` changes; read the new file.
- Kernel: `min_ttl` in `mm/vmscan.c`, watermark boost (an upstream RFC would remove it),
  BPF OOM (it could let the kernel pick by cgroup).
- Chromium and Electron: drop the `SingletonCookie` lines once apps ship the fix.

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
  Oni Blue's by folder, the others by average brightness (light from 0.30, `LIGHT`), or
  **any**: colorful (Hasler-Süsstrunk colorfulness from 65, `ANY_COLOR`) and neither
  very dark nor very light (brightness 0.22 to 0.58, `ANY_BRIGHT`). On the 2026-11 set
  that's 15 pictures. The wizard marks them ◐ and has an Any chip.
- The owner's sorting wins over those guesses:
  `installer/files/usr/share/oni-blue/wallpapers/groups.json`, as
  `{"file.webp": {"tone": "dark" | "light" | "any", "style": "Name"}}` (either key may be
  left out; keys starting with `_` are notes). A new style name becomes a new heading
  after the seven known ones. The build fails on a name that isn't in `inspired/`, or on
  any other tone, so rename or delete a picture and its line together. The owner sorts
  on the "Oni Blue wallpaper groups" artifact (2026-11-30): each card saves to the
  artifact's store (`choices/<name>`), which Claude reads back with ArtifactData and
  turns into `groups.json`. A picture marked "leave out" is deleted from `inspired/`
  instead, after the owner confirms.
- Oni Blue's own entries have `"always": true` (the build checks there's a dark and a
  light one). The installer's Wallpapers screen shows only the others, all picked.
  `finish` copies the always ones and the kept extras into `~/Pictures/Wallpapers/Dark`,
  `Light` or `Any` by their look, with a link to each Any one in Dark and in Light
  (`Dark/x.webp -> ../Any/x.webp`), and points DMS there (`wallpaperPath`, `wallpaperPathDark`,
  `wallpaperPathLight` in `~/.local/state/dms/session.json`): Oni Blue's default pair
  (always there), else the first one copied. If only one look is kept, both modes use it. DMS rotates through the folder
  of the current wallpaper, so it shows only what's there. The person can delete or add
  pictures; updates never touch the home folder. The backend copies only ids that are
  in the list.
- Why links: DMS shows one folder per mode, both in its picker (DDash's wallpaper tab
  lists files only, no subfolders) and in rotation (`wallpaper next` and cycling stay
  in the current wallpaper's folder). Its lister follows file links, and folder links
  only when recursive, so a file link per picture is what both see. A picture added to
  `Any` later gets its links from `oni-wallpaper-any.path` (user, global) running
  `/usr/libexec/oni-blue/wallpaper-any`. It runs only when Any changes (never at
  login), remembers linked names in `~/.local/state/oni-blue/wallpaper-any.seen` (the
  installer writes the first list) so a deleted link stays deleted, leaves a name
  already in Dark or Light alone, and removes its own links to pictures gone from Any.
  The Wallpapers app (below) makes and removes the same links under the same lock.
- `Super+Shift+W`: `dms ipc call wallpaper next` (skel `binds.lua`). Random because
  skel `session.json` seeds `wallpaperCyclingRandom: true` (DMS Settings → Wallpaper →
  Cycling → Random); the same setting makes the 15-minute rotation random.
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
  on the ISO, never in an update. Installed PCs don't get new ones; a download on
  request was scrapped (owner, 2026-12-03, ONI-109).

## Wallpapers app

Owner, 2026-11-30: an app so people add, sort and group their own wallpapers without
touching files. "Super duper user friendly." In the launcher as **Wallpapers**.

- Two parts:
  - `/usr/libexec/oni-blue/wallpapers`: Python. With no arguments (or files) it opens
    the window (`qs -n -p /usr/share/oni-blue/wallpapers-app/shell.qml`). With a
    command it does one job and prints JSON: `list`, `thumbs`, `analyze`, `pick`, `add`,
    `add-builtin`, `look`, `pause`, `resume`, `group-*`, `use`, `trash`, `restore`,
    `cleanup`, `flatten`, `fix-folders`, `fix-current`, `show`, `apply-pending`, `clean-bridges`, `mode`.
    `wallpapers --help` lists them.
  - `shell.qml`: Quickshell. It only shows and asks; every change is one helper call.
    Colors and fonts from DMS's cache.
- One window: `qs -n`. Started again while open, the helper calls the window's
  IpcHandler (`qs ipc -p … call wallpapers open '[files]'`) and focuses it with
  `hyprctl` (app id `com.onitsoga.OniBlue.Wallpapers`). It tiles
  like any window (owner, 2026-12-14; it floated before).
- Folders (the same as before): `Pictures/Wallpapers/Dark`, `Light`, `Any`. "Both" in the
  app is Any, with a link in Dark and in Light. The base is the XDG Pictures folder's
  `Wallpapers` if that exists, else `~/Pictures/Wallpapers` (the installer's path).
  `ONI_WALLPAPERS_DIR` overrides it for tests.
- Out of rotation ("Paused"): `Wallpapers/Paused/Dark|Light|Any`. It's next to the mode
  folders, not inside, so DMS never lists it, not even with recursive cycling on.
- Groups: `Wallpapers/.groups.json`, next to the pictures, so they move with the folder.
  `{"version": 1, "groups": [{"name", "paused"}], "pictures": {"file.webp": {"groups", "group", "qh", "hand"}}}`.
  A picture can be in several groups (ONI-164): `groups` is the list. `group` is the
  first one, still written so an older image after a rollback reads it; a file with only
  `group` (ONI-156) loads as a one-item list. `qh` is a quick hash (size, first and last
  64 KB): a picture renamed in Files keeps its groups. `hand: true` means the person
  paused it themselves. Written only when the person changes something. An unreadable
  file is kept as `.groups.json.bad` on the next change, never thrown away. The
  installer's `finish` writes the first one from the styles in `index.json` (Anime,
  Pixel Oni, Oni Blue…), only if there's none, in the same shape.
  - Commands: `group-set NAME ID…` (only that group, `""` for none), `group-add`,
    `group-remove`, `group-new`, `group-rename`, `group-delete`, `group-pause NAME on|off`.
  - Pause rule: a picture is out of rotation when it's paused by hand or any of its
    groups is paused. Resuming a group brings back only pictures with no other paused
    group and no `hand`. A picture already paused when its group pauses, with no paused
    group to explain it, gets `hand` (pictures paused before ONI-164 have no mark).
    Resume (or Use now) clears `hand`. Deleting a paused group leaves its pictures
    paused, as the dialog says, now marked `hand`.
  - Trash and Undo keep every group (the undo list carries `groups` and `hand`).
  - The window's G menu shows a check per group for the selected pictures (all, some,
    none). A click adds or removes and the menu stays open. Tiles show all groups;
    search matches any of them.
- Links and `wallpaper-any`: the helper makes and removes the `Dark/x -> ../Any/x` links
  itself, under the same lock (`flock` on `~/.local/state/oni-blue/wallpaper-any.seen.lock`)
  and updates the same seen list. So a link the person deleted stays deleted, and
  asking for Both again (A) brings it back on purpose. A real file in Dark with the
  same name as an Any picture is a clash: the app shows it, and Fix renames the Any one
  (" (2)") and links it.
- Light or dark: the two cards on top are buttons. The one that's on says "On now"; the
  other says "Switch to light mode" (or dark), shows "Switching…", then a toast. A click
  runs `wallpapers mode light`: DMS's own IPC `dms ipc call theme light` (the Control
  Center tile does the same; `Common/Theme.qml` IpcHandler `theme`), checks the answer,
  waits for `theme getMode` to match (DMS switches after its screen transition), then
  runs `apply-pending` so a picture picked for that mode shows at once. DMS not running:
  a plain message, nothing changes. DMS files are never written. With DMS's automatic
  light/dark on (`themeModeAutoEnabled`), the toast says DMS still switches by itself.
  With one wallpaper for both modes (`perModeWallpaper` off) both cards show it.
- Use now on a picture the mode doesn't show (a Light one while dark): a choice, not a
  single button. "Switch to light mode and use it" (marked, Enter) runs
  `use light ID --make-fit`, then `mode light`; "Add it to dark mode too" runs
  `use dark ID --make-fit` (it becomes Both). A paused picture gets the same two, plus
  a line that either one resumes it. `use` answers `needs`: `both` (look doesn't fit),
  `resume` (only paused) or `link` (a Both picture whose link in that mode was
  deleted), with `look` and `paused`. The menu's "Use in light mode" keeps one confirm.
- Setting the wallpaper: only DMS's IPC, `dms ipc call wallpaper set PATH`, which sets
  the current mode's wallpaper. The path given is always inside that mode's folder
  (`Dark/x.webp`, the link for a Both picture), so DMS keeps rotating in the right
  folder. DMS 2.1 has no IPC for the other mode, and it doesn't reload `session.json`
  when the file changes (its FileView has no `onFileChanged`), so writing the file
  while DMS runs would be lost. "Use in light mode" while dark saves the choice in
  `~/.local/state/oni-blue/wallpaper-next.json`. `oni-wallpaper-next.path` watches
  DMS's `session.json` (DMS saves it on a mode switch) and runs
  `wallpapers apply-pending`; the service has `ConditionPathExists` on that file, so
  nothing runs without a pending choice. It also keeps what DMS had for that mode: if
  DMS has another one at the switch (picked in DMS since), DMS's choice wins and the
  pending one is dropped. DMS's `session.json` is DMS's own and never
  written here, not even when DMS isn't running: then the choice is saved as pending
  the same way. Per-screen
  wallpapers on: it says so and changes nothing.
- The current wallpaper is kept on a real file. After a move, pause or trash, if a
  mode's wallpaper path is gone or was the picture changed, the helper sets the same
  picture's new path in that mode, else another picture of that mode (random when
  DMS's Random is on). Wallpapers outside the folder (Oni Blue's set in `/usr`) are
  left alone. `fix-current` does the same after a delete in Files.
- Bridges (after ONI-166's "Theme worker failed"): DMS runs its theme worker (matugen)
  on each mode's saved path without checking the file is there, both for a run it had
  queued and at the next switch to the other mode (2.1.2 `syncWallpaperForCurrentMode`).
  So a change that moves a picture DMS still uses leaves a bridge first thing: a link at
  the old path to the picture's new place (its copy in the Trash, if trashed). Listed in
  `~/.local/state/oni-blue/wallpaper-bridges.json`, skipped by `list`, and a real
  picture that needs the name replaces it in one step. A bridge goes 10 s after DMS
  uses another wallpaper there: `wallpapers clean-bridges --wait` runs in the background
  after a change and after `apply-pending`. Test without a VM:
  `scripts/test-wallpapers/run.sh` (a fake `dms`; must say `failed 0`; give it an older
  copy of the helper to see the bug).
- Adding: copy, never move (except a picture lying loose in `Wallpapers/` itself, which
  DMS never shows: "Sort them" moves it). `analyze` reads each picture once and
  suggests a look with the installer's numbers (`LIGHT`, `ANY_COLOR`, `ANY_BRIGHT`: keep
  them the same as `installer/build.sh`). Cancel, or new pictures while `analyze` runs,
  stops it first; the new pictures start when it exits (`analyzeNext`), and the window
  drops its late lines. The question dialog's id is `choiceDlg`: as `choice` it hid the
  window's own `choice` property, and "Add pictures" did nothing. Duplicates: same size, then sha256. Name
  clashes: " (2)". Copies land as hidden `.adding-*.part` and are renamed, so DMS and
  `wallpaper-any` never see half a file.
- Formats: what DMS lists (`Common/WallpaperFormats.js`): jpg, jpeg, png, webp, gif,
  bmp, avif, jxl, heif, exr, svg, and videos (mp4, webm, mkv, mov, m4v, avi). `.jpe`
  and `.jfif` are saved as `.jpg` (same bytes). HEIC and TIFF are decoded and saved as
  JPEG (PNG with transparency), because DMS doesn't list them; HEIC needs a decoder
  (no HEVC in Fedora's libheif), else the app says to save it as JPEG. Over 16K (270
  megapixels) is refused; over 40 megapixels gets a memory warning. If DMS adds a
  format, add it to `IMAGE_EXT`.
- Thumbnails: `~/.cache/oni-blue/wallpapers/thumbs/` (0700), 512×320 JPEG, named by a
  hash of path, size and modification time (a changed picture gets a new one).
  Pillow first, then GdkPixbuf (glycin: AVIF, JPEG XL, HEIF, SVG), then ImageMagick;
  `ffmpegthumbnailer` for videos. Up to 4 worker processes. `info.json` keeps sizes.
  Old ones are deleted on the next run. When none can be made, the window shows the
  file itself (Qt's kimageformats may read it).
- Remove is `gio trash`, with Undo (the window keeps the list; `restore` finds each in
  `~/.local/share/Trash/info` by its path and puts it back, with its links). Nothing
  is deleted for good. `cleanup` removes only broken links.
- Live: the window watches the folders (`FolderListModel`) and DMS's `session.json`,
  and reloads `list` (about 0.1 s for 2000 pictures). Nothing polls.
- DMS settings stay in DMS: rotation interval, Random and per-screen are shown and
  linked (`dms ipc call settings openWith wallpaper_cycling`), never copied.
- Test without a desktop: checks like ONI-156's `test_helper.py` run the helper with a fake
  HOME and `ONI_WALLPAPERS_DMS` pointing at a fake `dms`. For pictures of the window,
  `ONI_WALLPAPERS_CMD` swaps the helper, `ONI_WALLPAPERS_SHOT=file.png` saves one and
  quits, `ONI_WALLPAPERS_DEMO='{"view": "dark", "select": [ids], "menu": true}'` sets the
  scene (more keys: `groups` opens the G menu, `use` an id runs Use now and shows the
  choice, `mode` switches like a card click, `switching` draws "Switching…"),
  `QT_QPA_PLATFORM=offscreen`. The fake `dms` needs `theme getMode|light|dark`. Run the
  container as root (no `--userns=keep-id`: it chowns the whole image and holds
  podman's lock for many minutes); run the helper checks as `--user 1000`, so the
  read-only folder check means something.
- After a DMS update: check `wallpaper` IPC still has `get` and `set`, `theme getMode`,
  `theme light` and `theme dark` (they answer the mode's name),
  `settings openWith wallpaper_cycling`, the `session.json` keys (`perModeWallpaper`,
  `isLightMode`, `wallpaperPath*`, `perMonitorWallpaper`, `wallpaperCycling*`) and
  `WallpaperFormats.js`. If DMS gets a "set for mode" IPC, use it in `set_wallpaper()`
  and drop `oni-wallpaper-next`.

## Fonts

Owner's picks (2026-12-01): Atkinson Hyperlegible Next for text, Atkinson Hyperlegible
Mono for code and the terminal, IBM Plex Sans Light for display text. All Fedora packages
(`build_files/packages.txt`: `atkinson-hyperlegible-next-fonts`,
`atkinson-hyperlegible-mono-fonts`, `ibm-plex-sans-fonts`).

- DMS: `fontFamily`, `monoFontFamily`, `displayFontFamily` in the skel `settings.json`
  (keys in `DCommon/Common/settings/SharedSettingsSpec.js`). DMS's `fontWeight` is one
  shift for all three, so the Light weight comes from the family name "IBM Plex Sans
  Light", which fontconfig resolves to `IBMPlexSans-Light.otf`.
- GTK: `font-name`, `document-font-name`, `monospace-font-name` in
  `90_oni-blue.gschema.override`.
- Everything else: `/usr/share/fontconfig/conf.avail/52-oni-blue-fonts.conf`, linked from
  `/etc/fonts/conf.d/`. 52 loads after the user's `50-user.conf` (so theirs wins) and
  before Fedora's Noto rules (57), so sans-serif and monospace mean Atkinson.
- Ghostty: `font-family` in its skel config. Ghostty has Nerd Font symbols built in and
  draws box lines itself, so the prompt's icons don't need a Nerd Font.
- Missing letters: Atkinson covers Latin (de es fr it nl pt sv pl tr hu), not eo, vi,
  Cyrillic, Greek, Arabic or Hebrew. Those fall back to Noto Sans, Noto Sans Arabic,
  Noto Sans Hebrew and Noto CJK (checked with `fc-match ':lang=ru'`). IBM Plex Sans has
  eo, vi, Cyrillic and Greek, so the clock keeps Plex there.
- The build checks the three families are installed and that `fc-match sans-serif` and
  `monospace` give Atkinson.
- Inter stays for the title bar glyphs (`bar_text_font`) and the boot menu.

## Shell (fish)

- Our defaults: `system_files/usr/share/fish/vendor_conf.d/oni-blue.fish` (starship,
  zoxide, eza, bat). The user's `config.fish` loads after it and wins.
- `cd` is zoxide (`alias cd z`). zoxide 0.9.8 copies fish's `cd` from
  `$__fish_data_dir/functions/cd.fish`, which fish 4 no longer has (its functions are
  inside the binary). That broke `cd` in every terminal. Our file copies fish's own `cd`
  to `__zoxide_cd_internal` first, so zoxide skips that step.
- When zoxide is updated, run `zoxide init fish | grep cd.fish`. If nothing matches,
  zoxide fixed it, and our copy step can go.
- `build_files/build.sh` fails the build if `cd /usr` in an interactive fish doesn't end
  in `/usr`.
- **ujust tab completion** (fish and bash): `/usr/libexec/oni-blue/ujust-complete` holds
  the list. Without arguments it prints every command with its description (the last
  comment line above each recipe, the same one `ujust` prints, so keep that line a
  short summary). With a command it prints that command's choices; `ai install`
  offers the tools not installed, `ai remove` and `ai update` the installed ones.
  `ujust.fish` in `/usr/share/fish/vendor_completions.d` and `ujust` in
  `/usr/share/bash-completion/completions` only call it. A recipe that gets a new
  choice needs it in `choices()` too: `ujust-complete --check` (run by the build) fails
  when a listed word is gone from its recipe (or the script the recipe runs), or when a
  recipe with an argument has no choices and isn't in `FREE`.

## Terminal logo (fastfetch)

- Layout: `system_files/etc/xdg/fastfetch/config.jsonc` (system default; the user's
  `~/.config/fastfetch/config.jsonc` wins). Logo files come from
  `build_files/render-icons.sh`: `logo.png` (the mark on dark, 512 px) and `logo.txt`
  (256-color text art drawn by chafa at build time) in `/usr/share/oni-blue/fastfetch/`.
- Why a pre-drawn text logo: fastfetch's own `chafa` and `kitty` modes need the
  terminal's pixel size. A terminal that doesn't report it makes fastfetch fall back
  to its built-in logo, which is Fedora's (`ID_LIKE=fedora`). `file-raw` never does.
- On terminal open: `system_files/usr/share/fish/vendor_conf.d/oni-blue-fastfetch.fish`,
  only in Ghostty (`TERM_PROGRAM=ghostty`), once per window (`ONI_FASTFETCH_SHOWN`), and
  not when `~/.config/oni-blue/fastfetch-off` exists. It draws the text logo too: a
  kitty-protocol image keeps its pixel size on zoom and doesn't move on resize, so it
  overlapped the text (owner, 2026-12-02). `ujust fastfetch on|off|status`; the installer's switch
  writes the same file.
- Width (owner, 2026-12-03): fastfetch cuts lines at the window's width when it prints
  (`disableLinewrap`, on by default), but Ghostty rewraps them when the window gets
  narrower later, which tears the logo. Every line stays under 80 columns: key width 9,
  short formats (CPU without its clock, GPU without "[Integrated]", disk without the
  filesystem, packages as system / Flatpak / brew). Under 80 columns the fish hook passes
  `--logo-position top`. A window made narrower than its lines after printing still
  rewraps; every fetch tool does that.
- The **OS** line is `NAME` plus "(Fedora `VERSION_ID`)", not `PRETTY_NAME`, which
  already holds the build number (Software updates → Version label).
- The **Version** line is the build number, from `/usr/lib/os-release` `VERSION`
  (Software updates → Version label).
- `build.sh` checks both logo files and that fastfetch prints "Oni Blue" with our layout.
- After a fastfetch update: run `fastfetch` in Ghostty and in a console (Ctrl+Alt+F3).
  Both must show our logo, never Fedora's. Check the module names still exist
  (`fastfetch --list-modules`).

## Welcome guide

- Its own window, `/usr/libexec/oni-blue/welcome` (Python, GTK 4, libadwaita, WebKitGTK
  6.0): the system web engine, so it opens before any browser is installed and adds no
  download (Help and GNOME's apps pull it in; `packages.txt` lists it so it stays).
  Menu entry `com.onitsoga.OniBlue.Welcome.desktop` (the app id; one window, a second
  start brings it forward). Links that leave the guide open in the default browser.
  Theme choice and tour ticks live in `~/.local/share/oni-blue/welcome`.
- It tells the page which apps really open each file type (`window.oniDefaults`, from
  GIO's defaults; `welcome --defaults` prints it), so "What opens your files" names
  them. Without it (the page on the web), the examples name Oni Blue's own apps and no
  browser. `welcome --check` is the build and self-test check.
- It opens in a window. **"Let's begin" asks: full screen or in a window** (owner,
  2026-11-30), and the guide remembers the answer (`S.view`) and opens that way next
  time. The title bar shows only in a window; F11 or the guide's own button switches any
  time. The page posts `'close'`, `'fullscreen'` (switch), `'fullscreen-on'` and
  `'fullscreen-off'` to the `oni` script message handler; the app calls
  `window.oniFullscreen(bool)` back when F11 changes it.
- The page: `system_files/usr/share/oni-blue/guide/`
  (`index.html`, `guide.css`, `deck.css`, `guide.js`, `icon.svg`, `walls/`). No build
  step, no network. `docs/GUIDE.md` is the text version for GitHub; keep the two saying
  the same things.
- **It's slides, never a scrolling page** (owner, 2026-11-30). Everything sits on one
  1600 × 900 stage (`#stage16`) scaled to fit the screen, so it keeps 16:9 at any size.
  Each slide is a `<section class="slide" id="s-NAME" data-name data-ch>`; `data-ch` is its
  chapter in the top bar (`CHAPTERS` in `guide.js`). A slide's content must fit the stage
  at 1600 × 900: check it with a screenshot, never let it scroll (a long list goes in a
  `.scrollpane`). `#NAME` in the address opens that slide; old anchors map in `OLD`.
- Flow: where you're coming from (Windows, Mac, Linux or new) → how well you know each
  name → what Oni Blue is → its pieces → Hyprland → DMS → Silverblue → apps → everyday →
  ready. Text for one path only uses `data-for="windows|mac|linux|new"`. Each chapter ends
  with a check slide (`data-check`): "comfortable yet?" marks the chapter in the top bar
  (✓ or …). It's all in `localStorage` (`oni-guide-v1`); Reset keeps only the theme.
- `deck.css` is the slides (stage, top bar, transitions, layouts); `guide.css` is the
  demos inside them. Motion follows `prefers-reduced-motion`.
- **Diagrams hold still** (owner, 2026-11-30): pointing at a part lights it and changes
  the text beside it, but nothing moves, grows or changes size, so the eye can follow
  what lit up. Info cards next to a diagram have a fixed height. Pointing works both
  ways: at the list or at the picture (the pieces, the Quickshell layers). Diagrams
  people follow with their eyes don't tilt under the pointer.
- **What to try first glows** (owner, 2026-11-30): `HINTS` in `guide.js` names, per
  slide, the thing to click and a short label ("Open an app", "Click Super"). It glows
  (`.tryglow`) with a small pill (`.tryit`, `'end'` puts it at the target's right end)
  until the person uses that slide; `S.tried` remembers it, Reset clears it.
- **Search on every slide** (owner, 2026-11-30): the Search button in the top bar, `/`
  or Ctrl+K, and "Looking for something?" on the first slide. It searches slide titles
  and the items on them (`FIND` in `guide.js`; `ALIAS` adds the words people use, like
  "wifi" or "start menu"). Picking a result goes to that slide and lights the item; the
  search then docks to one side and stays open (arrows switch sides, the X or Esc
  closes it, and the Search button flashes to show where it went).
- **Skip what you know** (owner, 2026-11-30): "I know it" on the What you know slide
  ticks that chapter (`S.fromKnow`) and **Next** goes past it (`step()` in `DECK`); its
  tooltip says what it skips. Inside a chapter, **Skip to X** beside Next jumps to the
  next chapter you haven't said you know. The chapter bar still opens a known chapter,
  and inside one Next goes slide by slide.
- **Tooltips** (owner, 2026-11-30): `TIP` in `guide.js`. Any element with `data-tip`,
  `title` or (for icon buttons) `aria-label` gets one quiet label after a short wait,
  instantly once one has shown. `title` is moved to `data-tip` so the browser's own
  doesn't double it. Labels that change (theme, full screen) use `TIP.set`.
  `TIP.flash` shows one on its own: after someone picks full screen, the full-screen
  button pulses and says how to leave (click it or F11).
- **Lists are grouped, not boxed** (owner, 2026-11-30): rows of the same kind (the
  checks' takeaways, What you know, notes beside a demo, the help questions, first ten
  minutes, Where did everything go) sit on one panel with hairlines between them, like a
  settings page, drawn the way DMS draws a grouped list: each row its own tile, 2px
  apart, tight inner corners and rounded outer ends. The chosen row gets a tint and its
  corners open up; never a bar down one side. A box of its own is for something that
  stands alone (an info card, a demo). Cards whose picture
  already has a tile (five things, plugins) have no outer box. An icon beside a title
  sits on its line, never alone in a corner.
- **Depth, like our DMS** (owner, 2026-11-30: "feel like our DMS"): the tokens at the
  top of `guide.css` come from DMS 2.0's Theme and our seeded `settings.json`.
  Surfaces have no outline: they sit one tone up (`--panel`, `--panel-2`, `--panel-3`;
  in light mode raised surfaces are lighter than the paper) and cast DMS's elevation
  shadows, an offset key shadow plus a soft ambient one (`--e1` resting, `--e2`
  hovered, `--e3` floating, `--e4` the big demo screens). Hover and press are state
  layers (`--hover`, `--press`, 8% and 12% of the text color), never an accent border;
  picked is `--picked`. Radii are DMS's at our radius strength 38 (`--r-xs` … `--r-xl`).
  Buttons are pills that close toward a rounded square while pressed, like DMS's;
  segmented choices are DMS's connected button group. Floating things (tooltips,
  popovers, search) are blurred with a hairline edge, as our DMS has blur and blur
  borders on. Motion uses DMS's curves (`--back-out` is its expressive spatial spring,
  `--fx` its effects curve), and slides arrive like its Depth effect. If the DMS
  look or our `radiusStrength` changes, change these tokens, not single rules. The
  Title bars demo draws the DMS dash on our plugin's tab (`TitleBarsTab.qml`); keep
  them alike. In the demo the dash sits over the big window on the left so the two on
  the right stay in view: a pick shows at once on their window as **Open X again to
  drop its bar** (Hyprland applies the rule when a window opens, so reopening is the
  real step). The windows behind are not dimmed, as our DMS doesn't darken behind
  popouts.
- **Demos hold still** (owner, 2026-11-30): nothing a demo says or does may move the
  layout. The status line under a demo (`.live`) keeps two lines free, and the title
  bars one is fixed at two; write messages that fit. No bouncing buttons; a dashed
  outline or a tint says "here" instead.
- **Choice cards are centered** (owner, 2026-11-30): where you're coming from and what
  you want to install are cards, not pills: icon on its tile, name, line under it, all
  centered.
- **Type in the guide** (owner, 2026-12-01): the desktop's fonts. Text is Atkinson
  Hyperlegible Next, big headings IBM Plex Sans Light (`--display`, weight 300), code and
  terminals Atkinson Hyperlegible Mono (`--mono`), never labels, counts or badges. The
  demo desktops (`.desk` and the other DMS pictures) use `--dms-font`, the same text face
  DMS gets on Oni Blue. All are system fonts; Noto fills in other scripts. When the
  desktop's fonts change (Fonts section), change `guide.css` too.
- **One moment per slide** (owner, 2026-11-30): as a slide turns in, its heading comes
  into focus (a short blur) and then its `<em>` word lights to the accent, the way the
  logo's dots fade to lit blue. Keep one `<em>` per heading; reduced motion shows it
  lit at once. The small chapter label above a heading stays gray (only its icon is
  blue), so the heading's word is the one blue thing at the top of a slide.
- **The logo is for the start and the end** (owner, 2026-11-30): the quick-check slides
  show their own chapter's icon (`CHIC`), which spins on "Yes"; the logo stays on the
  welcome, "what it is", ten minutes and the end. Mock browser windows draw a page
  (`wbody page`: heading, picture, text), not bare bars. Slide text stays short: the
  details live in `docs/GUIDE.md`, so move a long paragraph there instead of shrinking
  its type.
- **Guide colors and controls work in both themes** (2026-11-30): demo text uses tokens
  (`--accent`, `--d-text`, `--later` for "come back later", `--spy` for private), never
  a fixed dark-theme hex, which drops to about 1.5:1 contrast on the light theme.
  Everything you can press shows the pointing hand, as in DMS. A pop-up that is closed
  is `visibility: hidden`, not only see-through, so Tab never reaches it. Timers that
  drive a demo run only while its slide is on: each tick rewrites text, and the stage's
  observer re-scans the page on every change.
- **Super is drawn as the key** (owner, 2026-11-30): the slide after "where you come
  from" (`s-super`) shows the Super key. Windows and Mac get theirs (Windows logo, `⌘`);
  another Linux is asked, and "I use both" shows both with a slash. The answer is
  `S.superKey` (reset when the place you come from changes); `superKind()` falls back to
  the path. Everywhere else the word never shows: `comboHTML` draws Super with
  `superCap()`, `<kbd data-superkey>` becomes it, and `superize()` swaps the word
  "Super" in any text on the stage for the key. "Super key" stays in words (it names the
  key), and anything inside `kbd`, `code` or `.nosk` is left alone. Write "Super" or
  `{Super+X}` in copy as before; the key is drawn for you. The text guide
  (`docs/GUIDE.md`) keeps `Super` as a word.
- **Small rewards** (owner, 2026-11-30): buttons give a little when pressed, big ones
  catch the light on hover, icons wiggle when you point at their row, and `burst()`
  throws comets for "Yes, I've got it", each first-ten-minutes tick, finishing that
  list and a perfect quiz. None of it runs with reduced motion.
- **Icons are Phosphor** (duotone, MIT), from one sprite inside `index.html` between
  `<!--ph-->` and `<!--/ph-->`. In the page, `<svg class="ph"><use href="#ph-NAME"/></svg>`;
  in `guide.js`, `ph('NAME')`. Buttons and chips get an icon by their label
  (`LABEL_ICON`), chapters by `CHIC`. After using a new icon, run
  `scripts/guide-icons.py` with Phosphor's `assets/duotone` folder to refresh the sprite.
- **The demos follow light and dark**: their colors are the `--d-*` variables in
  `deck.css` (dark values in `:root`, light in `:root[data-theme="light"]`), and the
  desktops show the procession wallpaper of the same theme (`--d-wall`). A new demo uses
  those variables, never fixed colors.
- `walls/` holds small copies of the colorful "Any" wallpapers for the Colors slide (it
  rotates every 5 seconds there). Their colors in `WALLS` are measured from the pictures.
- **Opens once at a new account's first login** (owner, 2026-11-30). `/etc/skel` has
  `.local/state/oni-blue/welcome-guide-pending`; `oni-welcome-guide.service` (user,
  global, Hyprland only) runs when that file exists, after `dms.service` is ready and
  2 s for the start-up screen to fade. It removes the file first, then opens the guide
  with `launch`, so a crash or a closed window never brings it back. Only new accounts
  have the file (skel is copied once), so an update never opens it on an existing one.
  Never on the live USB (`ConditionPathExists=!/usr/libexec/oni-blue/oni-install`).
  The old first-login app picker was `oni-welcome.service`; the build checks it stays gone.
- Shortcuts in the guide come from `system_files/etc/skel/.config/hypr/dms/binds.lua`.
  When a bind changes, change the guide's keyboard data in `guide.js` too.
- The guide's mark is split into parts in `index.html` (`#m-frame`, `#m-comets`,
  `#m-center`) so it can move them. When the logo changes, run
  `branding/logo/sync_guide_mark.py` after `build_logo.py`; it also copies the app icon
  to `icon.svg`.
- Wallpapers load from `../../backgrounds/oni-blue/` (that is
  `/usr/share/backgrounds/oni-blue/` in the image).
- Test the page with `.claude/launch.json` → "guide" (a local web server; a `file://`
  page in the browser pane loads without scripts): no console errors, no network
  requests. Then in the VM: open Welcome to Oni Blue from the launcher, check the
  frosted glass and "What opens your files".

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
  `scripts/build.sh` sets `<fedora>.<date>.devHHMM`, so a test VM sees each local build
  as a new version. Both also pass it as the build arg `IMAGE_VERSION`, and the
  Containerfile's last step writes it to `/usr/lib/os-release` as `VERSION`,
  `IMAGE_VERSION` and `OSTREE_VERSION` (fastfetch's Version line reads `VERSION`), and
  `PRETTY_NAME` becomes `ONI BLUE DX 45.YYYYMMDD.N`. DMS's Software updates shows
  `PRETTY_NAME` on its System packages line and in the updates panel; DMS reads no
  other version for the system, and we don't change DMS. The boot menu entries use
  `PRETTY_NAME` too. The theme on installed PCs is never rewritten, and its menu has
  room for about 456 px of text in Inter SemiBold 22: `ONI BLUE DX 45.20261231.1234
  (ostree:1)` measures 447 px, so "(Fedora 45)" stays out of the name (fastfetch's OS
  line adds it back from `VERSION_ID`).
- **The `oni.build=` boot option** (`/usr/lib/bootc/kargs.d/90-oni-build.toml`, the
  same step) keeps the boot menu's numbers right. ostree rewrites the entries only when
  the kernel, the initramfs or the boot options change (`deployment_bootconfigs_equal`
  in ostree; our commits carry no ostree `version`). The initramfs is reproducible, so
  on most nights nothing changes, and the menu kept the number of the build that last
  wrote it. A new boot option each build makes ostree write fresh entries on every
  update. The kernel ignores options it doesn't know. That
  step is last because the number changes every build: nothing before it reruns. Without
  the arg (a plain `podman build`) `VERSION` is just the Fedora version. `build.sh`
  removes Silverblue's own `VERSION` and `OSTREE_VERSION`, which named Silverblue's
  build (45.20261206.0), not ours.
- **On by default (owner, 2026-12-05):** "Check on startup" (`updaterCheckOnStart`) and
  "Notify me on new updates" (`updaterNotify`), in `/etc/skel` only. DMS checks at
  startup only while it polls, and it polls only for its bar widget or `updaterNotify`
  (`pollWanted` in `Services/SystemUpdateService.qml`); the build checks both keys and
  that line. Accounts made earlier keep what they had (Updates never rewrite DMS
  settings): they turn both on in DMS Settings → Software updates.
- **No password.** The image's polkit rule
  (`/usr/share/polkit-1/rules.d/org.projectatomic.rpmostree1.rules`) lets the person at
  the PC check and update. DMS starts the transaction with no prompt (VM, 2026-12-05).
- DMS fetches its own release feed (notes for DMS, from DMS's site) only while
  Settings → Software updates is open, never at the startup check. Oni Blue's own notes
  are in the image: [RELEASES.md](RELEASES.md) → Release notes.
- DMS can't show rpm-ostree's error text; that would need a DMS change. Use
  `rpm-ostree upgrade --check` in a terminal to see the error.
- **Restart to finish (2026-12-05).** After **Install**, DMS says "Up to date" and never
  asks for a restart (DMS 2.2's restart hint, `core/internal/server/sysupdate/reboot.go`,
  matches package names like `kernel` or `systemd`; an image update is one entry named
  after its origin, so it never matches), and the nightly timer stages updates without a word. So
  `oni-update-ready.path` watches `/run/ostree/staged-deployment` (ostree writes it for
  every staged update, from any tool) and `whats-new ready` sends one notification per
  update, with **What's new** and **Restart…** (`dms ipc call powermenu open`, so the
  person still picks Reboot). It runs `dms notify -p -A`, which prints the notification's
  id first. No id means DMS didn't show it, and the next login tries again.
  The notes come before the version line: a DMS popup shows only two lines of text.
  The build checks the units and DMS's `powermenu` IPC. Offline test:
  `scripts/test-whats-new/run.sh` (fake `rpm-ostree` and `dms` in the built image).
  [RELEASES.md](RELEASES.md) → Release notes.

## Graphics (NVIDIA images)

Each edition comes as three images (x86 only for the NVIDIA ones):

| Variant | Image | Driver | Cards |
|---|---|---|---|
| standard | `oni-blue-dx` | Mesa; nouveau for NVIDIA | AMD, Intel, NVIDIA too old for the others |
| nvidia | `oni-blue-dx-nvidia` | NVIDIA's current driver, open modules | GTX 16, RTX 20 and newer (Turing on) |
| nvidia-legacy | `oni-blue-dx-nvidia-legacy` | NVIDIA's 580 driver, closed modules | GTX 900, GTX 10, Titan V (Maxwell, Pascal, Volta) |

The base edition will use the same suffixes (`oni-blue`, `oni-blue-nvidia`,
`oni-blue-nvidia-legacy`); the tools below take the edition from the image name.

### Building them (`nvidia/`)

- `scripts/build-nvidia.sh [nvidia|nvidia-legacy]` builds both (or one) on top of a DX
  image already built (`BASE`, default `localhost/oni-blue-dx:dev`), then repacks them
  (`ONI_RECHUNK=0` skips that). CI runs it on the amd64 runner right after DX. The
  Containerfile is `nvidia/Containerfile`; the context is the repo root, so it can copy
  the Secure Boot key in even onto a DX built before the key existed.
- **The driver:** Universal Blue's akmods images, `ghcr.io/ublue-os/akmods-nvidia-open`
  (current driver) and `akmods-nvidia-lts` (580). Each holds the signed kernel module
  RPM, negativo17's driver RPMs and ublue's `nvidia-install.sh`, which `nvidia/build.sh`
  runs (`MULTILIB=0`: Steam is a Flatpak with its own 32-bit parts). That script reads
  os-release's `ID` for dnf's COPR plugin, so the build sets `ID=fedora` while it runs
  and puts `ID=oni-blue` back (a build check).
- **The kernel:** `build-nvidia.sh` asks for the tag built for DX's own kernel,
  `main-45-<kernel>`. When ublue hasn't built that one yet it takes `main-45`, and
  `nvidia/build.sh` swaps in the kernel that driver was built for (from the same akmods
  image), as Bluefin and Bazzite do. Not tried yet: force it with
  `AKMODS_TAG=main-45-<an older kernel>` to test.
- **Build checks:** the driver's version matches the kmod's; `modinfo -k` finds it for
  the kernel; it's signed with the key in `/usr/share/oni-blue/secureboot` (compare
  `modinfo -F sig_key` with the certificate's **serial**, not its key id: sign-file names
  the key by serial); it's in the initramfs (rebuilt with ublue's dracut setting, which
  loads Intel and AMD graphics first); the suspend setting, kernel arguments and
  os-release names; `nvidia/checks.sh`. A check that pipes into `grep -q` writes to a
  file first: `set -o pipefail` counts the writer's SIGPIPE when grep stops early (that
  failed the initramfs check once).
- **Booting:** `rd.driver.blacklist=nouveau,nova_core` and a modprobe blacklist (kargs
  in `/usr/lib/bootc/kargs.d/00-oni-nvidia.toml`); the legacy image adds
  `nvidia-drm.modeset=1`. No `initcall_blacklist=simpledrm`: without NVIDIA's driver
  (Secure Boot, a PC without the card) the basic display driver still shows a picture.
- **Services:** `nvidia-persistenced` off (it would keep a laptop's NVIDIA chip awake);
  the legacy image turns on `nvidia-suspend`, `-resume` and `-hibernate`.
  `nvidia-cdi-refresh` runs only when the driver is loaded (`ConditionPathExists=
  /proc/driver/nvidia/version`, our drop-in): without it nvidia-smi fails, the unit
  restarts until it gives up, and the self-test counts two failed units. nvidia-settings'
  autostart (it loads X11 settings, nothing for Hyprland) is removed, since it failed at
  every login on a PC without the card.
- **Size:** the driver adds about 1 GB (CUDA libraries, and Xorg as a dependency).
- **Tests:** CI boot-tests each image like DX (`scripts/boot-test.sh`) in a VM without an
  NVIDIA card. Locally: `IMAGE=localhost/oni-blue-dx-nvidia:dev scripts/vm-update.sh`
  switches the test VM to it; the self-test should pass there too. Secure Boot:
  `VM_SECUREBOOT=1 scripts/run-vm.sh` (OVMF with Microsoft's keys). Without an NVIDIA card
  the driver never loads, but `modprobe nvidia` still shows the key check: "Key was
  rejected by service" before enrolling, "No such device" after.
- Credits: README → Credits (ublue's akmods, negativo17, NVIDIA Container Toolkit);
  `scripts/check-credits.sh` scans `nvidia/` too.

### Which image fits (`/usr/libexec/oni-blue/graphics`)

- Cards: display controllers in `/sys/bus/pci/devices` (class 0300, 0302, 0380), named
  from `/usr/share/hwdata/pci.ids`. Everything is read on the PC; nothing is sent.
- An NVIDIA card's family comes from the chip codename that starts its pci.ids name
  ("GA104 [GeForce RTX 3070]"): TU, GA, AD, GB, GH are `nvidia`; GM, GP, GV are
  `nvidia-legacy`; GK, GF, GT, G8x/G9x, NV, C, MCP are too old and stay standard. A card
  newer than the PC's pci.ids goes by its device id: 0x1E00 and up `nvidia`,
  0x1340 to 0x1DFF `nvidia-legacy`, lower too old. When NVIDIA starts a new chip family,
  add its codename to `CURRENT`.
- What fits: any `nvidia` card gives `nvidia`, else any legacy card `nvidia-legacy`, else
  standard. A laptop with Intel or AMD graphics plus NVIDIA gets the NVIDIA image. Not x86:
  always standard.
- The image in use: the booted deployment's `container-image-reference` (`rpm-ostree
  status --json`); `next` is the first deployment when it's another image (a switch
  waiting for the restart). When rpm-ostree doesn't answer: `IMAGE_ID`, then `VARIANT_ID`,
  from `/usr/lib/os-release`, with no channel. On the live USB (`oni-install` is there)
  the image fields are null; the installer reads `cards` and `recommend` from `--json`.
- `graphics` (summary), `--json`, `recommend`, `switch VARIANT [--dry-run]` (root),
  `enroll` (root), `notify` (the login notice). Exit 3 means nothing to do.
- `switch` rebases the next deployment's reference with only the image name changed: the
  same registry, transport (the signature check) and tag, so the channel stays. The same
  variant, or a PC that follows something other than an ONI BLUE image: nothing changes.
- Tests point it at fake data with `ONI_GRAPHICS_SYSFS`, `ONI_GRAPHICS_PCI_IDS`,
  `ONI_GRAPHICS_OS_RELEASE`, `ONI_GRAPHICS_KEY`, `ONI_GRAPHICS_RPM_OSTREE` and
  `ONI_GRAPHICS_MOKUTIL`. pkexec and sudo drop them.

`ujust graphics` shows the summary and offers the image that fits (y/N). With a name
(`standard`, `nvidia`, `nvidia-legacy`) it switches, and asks first when that one doesn't
fit the cards. One admin prompt: `pkexec /usr/libexec/oni-blue/graphics switch NAME`.
Then it offers to restart. `ujust graphics secureboot` queues the key again.

### Secure Boot

- The NVIDIA images' driver is signed with Universal Blue's key,
  `/usr/share/oni-blue/secureboot/ublue-akmods.der` (in every image, so the standard
  image can queue it before a switch). With Secure Boot on, the PC loads the driver only
  after the person enrolls that key in shim's MokManager, once.
- Before a switch to an NVIDIA image, with Secure Boot on and the key not enrolled,
  `graphics switch` runs `mokutil --timeout -1` (MokManager waits instead of going on
  after 10 seconds) and `mokutil --import` with the password `universalblue` twice on
  stdin, as Bazzite, Bluefin and the installer (`oni-install`) do.
- At the restart: choose Enroll MOK, Continue, Yes (it starts on No), type `universalblue`
  (MokManager uses a US keyboard layout), then Reboot. With `--timeout -1` MokManager opens
  straight on its menu, with no "Press any key" screen first. `ujust graphics` prints these
  steps before and after the switch. Tried 2026-12-07 in the Secure Boot VM
  (`VM_SECUREBOOT=1`): before enrolling, `modprobe nvidia` fails with "Key was rejected by
  service"; after, the kernel loads "Universal Blue: ublue kernel" at boot and `modprobe`
  gets as far as the card ("No such device" in a VM without one). The same day, the whole
  path from the download page's NVIDIA ISO (45.20261207.94), on an encrypted disk with the
  password through the TPM (`VM_SECUREBOOT=1 VM_TPM=1 VM_ISO=<ISO>
  VM_AUTOINSTALL=<answers with "encrypt": true> scripts/run-vm.sh`): the installer queued
  the key, MokManager waited at the first start, enrollment went as above, then the chip
  still asked for the PIN and unlocked the disk (no PCRs, so enrolling a key changes
  nothing it checks), and the kernel loaded Universal Blue's key and NVIDIA's module. A
  fresh `VM_AUTOINSTALL` run starts with new Secure Boot settings, or the last run's
  enrolled key would hide the blue screen.
- Missed it: the driver doesn't load and the basic display driver shows the desktop
  (`nvidia/build.sh` keeps simpledrm). The login notice then offers Set up.
- Reading it: `mokutil --sb-state` ("SecureBoot enabled") and `mokutil --test-key`
  ("already enrolled" or "not enrolled"). No mokutil or no EFI: unknown (null), and
  nothing is queued. The build checks that mokutil is in the image.

### The login notice (`oni-graphics-check.service`)

- A user unit for every account but the greeter, never on the live USB. 10 seconds after
  login it runs `graphics notify`, which shows one notification, only when:
  an NVIDIA card fits an NVIDIA image and the PC runs (or switches to) another one;
  the PC runs an NVIDIA image with no card NVIDIA's driver supports (offers standard);
  or it runs an NVIDIA image with Secure Boot on and the key not enrolled.
- Buttons: Switch or Set up (opens `ujust graphics NAME` or `ujust graphics secureboot`
  in a terminal through `launch --terminal`), Not now (asks at the next login), and
  Don't ask again (kept per offer in `~/.local/state/oni-blue/graphics.json` as
  `{"never": ["nvidia"]}`; another card's offer asks again).
- Its words are keys in the shared helper translations
  (`/usr/share/oni-blue/i18n/translations`), every language. Terminal text stays English.
- `Type=exec`, like `oni-whats-new.service`: it waits on the buttons, up to a day.

### NVIDIA images only (`nvidia/system_files`)

- `oni-nvidia-flatpak-sync.service` (`nvidia/build.sh` enables it): Flatpak apps use
  NVIDIA's driver through a matching Flathub part per driver version. At boot, when system
  Flatpak has runtimes and a `flathub` remote, it installs
  `org.freedesktop.Platform.GL.nvidia-<version>//1.4` and `GL32` for the running driver
  (`/sys/module/nvidia/version`, dots as dashes) when they're missing. `flatpak update`
  would fetch them too, but only at its next run; until then Steam's Flatpak can't start
  after a driver update. `Type=exec` like `oni-flatpak-install.service`; offline it tries
  again every 15 minutes.
- `/etc/xdg/uwsm/env-hyprland.d/nvidia`: uwsm sources it after
  `/etc/xdg/uwsm/env-hyprland`. When NVIDIA's driver is loaded and there's no Intel or AMD
  display controller, it sets `LIBVA_DRIVER_NAME=nvidia` and `NVD_BACKEND=direct`, so
  video decodes on the card (libva-nvidia-driver). Laptops with two chips get nothing.
  The person's `~/.config/uwsm/env-hyprland` wins.
- `nvidia/checks.sh`: build checks for these files; `nvidia/build.sh` runs it last.

Offline test, on the host with no image: `scripts/test-graphics/run.sh` (fake sysfs,
pci.ids, rpm-ostree, mokutil, dms, launch, pkexec, systemctl and flatpak; the `ujust`
part needs `just`). It covers AMD, Intel, RTX 3070, GTX 1070, GTX 680, an Intel + RTX 4060
laptop, an RTX 5090 missing from pci.ids and a Titan V, the switch plan, Secure Boot, the
notice and its buttons, German, the recipe, the uwsm file and the Flatpak sync.

## Disk space

Builds and VM tests leave big files behind: VM disks (up to 40 GB each), ISOs, copies of
the OS image for the VM (`output/vmshare/oci`, 24 GB), and podman layers (156 GB once).
None of it is tracked by git and all of it can be rebuilt.

- **`scripts/prune.sh`** lists what it would free; `--do` deletes it. It removes disk and
  ISO images, the VM's image copies, test downloads, old logs, worktree `node_modules`,
  and podman's untagged images, build cache and stopped containers. It refuses while a
  build or VM runs. Run it on the host (podman lives there).
- **It leaves tagged images.** Keep `:dev`, the installer `:dev`, the base images and the
  latest of each name; `podman rmi` the extras (`:vmtest`, `:dev-last-repack`, old akmods tags).
- **While working:** one disk per purpose, overwritten in place; new disk or ISO only for
  installer or USB work; no per-attempt image tags. Details: `.claude/rules/disk-hygiene.md`.
- **Limits:** `output/` 10 GB, podman 60 GB. Prune at the end of each round.
