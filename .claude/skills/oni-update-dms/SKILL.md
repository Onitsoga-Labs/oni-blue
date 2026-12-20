---
name: oni-update-dms
description: Check Oni Blue after a DMS (Dux Modular Shell) update, or add a DMS setting, policy key or system integration. Use when the dms package version changes, when DMS Settings shows errors, or when asked to change how DMS behaves on Oni Blue.
---

# Update or adjust DMS

**First, check this still applies.** DMS moves fast. Look up every file, key and path
below in the DMS source for the version in the image (`rpm -q dms` in the image) before
relying on it. If this skill is wrong, fix it and `docs/MAINTAINING.md` → DMS.

**Never modify DMS** (`.claude/rules/dms.md`). Only settings, our plugins, the policy
file and system files DMS reads.

## Get the source

- Source: clone duxlabs-dev/dux-shell at the matching tag into `output/dms-src` (QML in
  `quickshell/`, Go in `core/`). `quickshell/DCommon` is a submodule (dux-qml-common);
  the shell runner (`shellapp/`, `qtruntime/`) is dux-go at the commit in `core/go.mod`.
- Since 2.2 the QML ships inside `/usr/bin/dms` (dms-cli). The exact files the program
  carries: let DMS unpack them, as build.sh does (`dms doctor` as a normal user with
  `XDG_RUNTIME_DIR` set to an empty 0700 folder, then `<that folder>/dms-shell/<rev>/`),
  or on a running desktop read the folder named in `$XDG_RUNTIME_DIR/dms.path`.

## Check after a DMS update

0. dms, dux-qt-runtime, dux-greeter, dux-files and dux-search are pinned in
   `build_files/packages.txt` (2026-12-20, at 2.2.1 and 0.4.88). Move them together:
   they share one Qt runtime library. dux-qt-runtime is pinned by version only, so the
   COPR's rebuilds for a new Fedora Qt come in by themselves; build.sh fails while it or
   `qs` was built against another Qt. docs/MAINTAINING.md → DMS says why. When DMS adds
   or drops a language (`translations/poexports/`), do the same (i18n rule).
1. Seeded settings (`system_files/etc/skel/.config/dms/settings.json`): every key still in
   `Common/settings/SettingsSpec.js`, with the same meaning. If `settingsConfigVersion`
   (`Common/SettingsData.qml`) moved, migrate the seed with DMS's own `migrateToVersion`
   (docs/MAINTAINING.md → DMS, step 3). `pluginViewFilter` is "all" by default since 2.2,
   so nothing seeds DMS's cache; the build fails if that default changes.
   RAM saver (`/usr/libexec/oni-blue/ram-saver`) sets `frameEnabled`, `frameBlurEnabled`,
   `blurEnabled` and `hyprlandWindowOpacity` and uses the `settings` and `plugins` IPC
   (`DMSShellIPC.qml`); the build checks the keys.
2. Plugin API for our plugins (`/etc/xdg/quickshell/dms-plugins/*`): `Modules/Plugins/`,
   `PluginService.qml` (system folder path), `qs.Common`/`qs.Widgets` imports.
3. Policy (`/usr/share/dms/cli-policy.json`): keys still in `core/internal/clipolicy`.
   A broken policy file turns every switch on. Keep it valid JSON.
4. `HasUpdates` in `core/internal/plugins/manager.go` still skips the system plugin folder.
5. `dms.service` drop-ins only say when or how it starts. For `30-oni-memory.conf`
   (docs/MAINTAINING.md → Low memory): the unit still has `Restart=on-failure` and sets
   no `OOMPolicy=`, and `dms run` still exits non-zero when its shell (`dms qs`) is
   killed (`getProcessExitCode` in dux-go `shellapp/supervise.go`: 128 + the signal), so
   a killed shell comes back. Nothing may set `DMS_SHELL_DIR` while no package ships the
   shell on disk (build.sh checks both).
6. Build (it runs `rpm -V dms dms-cli dux-qt-runtime` and reads DMS's files from its own
   unpacking, `$DMS_QML`), VM: Settings opens, Plugins page shows no errors, bar, dock,
   launcher, lock, notifications, Software updates. `journalctl --user -u dms -b` shows
   no QML errors from our plugins.
7. Location: `core/internal/geolocation/client.go` and the `geolocation.NewClient()` call
   in `core/internal/server/server.go`. In 2.2.1 (as in 2.1.2) the daemon opens a GeoClue client at
   every start. GeoClue's agent is hidden in the image and starts only for accounts that
   chose "Use my location", so other accounts get no location. Check that
   `Services/LocationService.qml` still subscribes only when weather and Auto location
   are on, and that `GetLocation()` asks ip-api.com only on demand. If either changes,
   update docs/MAINTAINING.md → Idle memory and tell the owner (privacy rule).
8. Launcher (`oniLauncher`): it runs DMS's launcher engine, so it breaks first when
   `Modals/DLauncherV2/` changes. `DmsBridge.qml` holds most calls into DMS and the other
   files a few more (grep them for `Service.`, `Data.` and `Proc.`); check every name in
   docs/MAINTAINING.md → Launcher against the new source. Then in the VM run
   `output/vmshare/check-launcher.sh`: it loads with no QML errors, the keys and the dock
   button open it, and `oni-launcher` still falls back to DMS's `spotlight` IPC.
9. Login screen (`dux-greeter`, same version as `dms`): `/usr/bin/dms-greeter` still takes
   `-C` and `--cache-dir`, and `dms-greeter sync` still rewrites only the
   `[default_session]` command (`ConfigureGreetd` in DMS's Go source).
   oni-greeter-keyboard adds `-C` back after a sync. Check the cache files it links
   (`settings.json`, `session.json`, `colors.json`, `.local/state/memory.json`) against
   `/usr/lib/tmpfiles.d/oni-blue-greeter.conf`, and its sysusers name (`greeter`) against
   ours. The build checks the rest. docs/MAINTAINING.md -> Login screen.
   Weather before login: `GreeterContent.qml` `initWeatherService` and `WeatherService`
   must still stop on `lockScreenShowWeather` false; the seeded `lockScreenWidgetInstances`
   must match `lockWidgetDefaults()` in `SharedSettingsSpec.js` (the build checks ids and
   count). docs/MAINTAINING.md -> Login screen.
10. Animations: the build runs `generate("hyprland", {})` from `Common/CompositorAnimations.js`
   into `/usr/share/oni-blue/hypr/animations-dms.lua`. If the build fails there, read the new
   generator (its name, arguments, the default preset in `SettingsSpec.js`) and adjust the
   build lines, never the output. docs/MAINTAINING.md -> DMS settings.
11. Firewall page: `core/internal/server/firewall/types.go` `Installed()` must still look only
   for firewalld and ufw, neither of which the image has. If it starts finding something we
   ship (nftables itself), DMS's page comes back and misreads our rules: tell the owner.
