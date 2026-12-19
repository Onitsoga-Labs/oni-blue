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

- Shell (QML): clone DankMaterialShell at the matching tag into `output/dms-src`.
- Backend (Go): sparse clone into `output/dms-core`
  (`git sparse-checkout add core/internal/<dir>`), same tag.
- Confirm against the installed binary when unsure:
  `podman run --rm localhost/oni-blue-dx:dev sh -c 'grep -a -c <string> /usr/bin/dms'`.

## Check after a DMS update

0. DMS, dux-greeter, dux-files and dux-search are pinned in `build_files/packages.txt`
   (2026-12-19, at 2.1.2: DMS 2.2 drops Quickshell and the `/usr` shell folder). Move them
   together. docs/MAINTAINING.md → DMS says why.
1. Seeded settings (`system_files/etc/skel/.config/dms/settings.json`): every key still in
   `Common/settings/SettingsSpec.js`, with the same meaning. Seeded cache
   (`system_files/etc/skel/.cache/dms/cache.json`): `pluginViewFilter` and
   `cacheConfigVersion` still match `Common/CacheData.qml` (update the build check too).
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
   no `OOMPolicy=`, and `dms run` still exits non-zero when `qs` is killed
   (`shellapp/supervise.go` in dux-go), so a killed shell comes back.
6. Build (it runs `rpm -V dms`), VM: Settings opens, Plugins page shows no errors,
   bar, dock, launcher, lock, notifications, Software updates.
7. Location: `core/internal/geolocation/client.go` and the `geolocation.NewClient()` call
   in `core/internal/server/server.go`. In 2.1.2 the daemon opens a GeoClue client at
   every start. GeoClue's agent is hidden in the image and starts only for accounts that
   chose "Use my location", so other accounts get no location. Check that
   `Services/LocationService.qml` still subscribes only when weather and Auto location
   are on, and that `GetLocation()` asks ip-api.com only on demand. If either changes,
   update docs/MAINTAINING.md → Idle memory and tell the owner (privacy rule).
8. Launcher (`oniLauncher`): it runs DMS's launcher engine, so it breaks first when
   `Modals/DLauncherV2/` changes. `DmsBridge.qml` is the only file that calls DMS; check
   every name in docs/MAINTAINING.md → Launcher against the new source. Then in the VM run
   `output/vmshare/check-launcher.sh`: it loads with no QML errors, the keys and the dock
   button open it, and `oni-launcher` still falls back to DMS's `spotlight` IPC.
9. Login screen (`dux-greeter`, same version as `dms`): `/usr/bin/dms-greeter` still takes
   `-C` and `--cache-dir`, and `dms-greeter sync` still rewrites only the
   `[default_session]` command (`ConfigureGreetd` in DMS's Go source).
   oni-greeter-keyboard adds `-C` back after a sync. Check the cache files it links
   (`settings.json`, `session.json`, `colors.json`, `.local/state/memory.json`) against
   `/usr/lib/tmpfiles.d/oni-blue-greeter.conf`, and its sysusers name (`greeter`) against
   ours. The build checks the rest. docs/MAINTAINING.md -> Login screen.
