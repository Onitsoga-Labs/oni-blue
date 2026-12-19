# Never modify DMS; only adjust its settings

Owner rule (2026-11-28, said twice): DMS itself is never changed. We change what it
reads, never its code.

Allowed:
- DMS's own settings files, seeded once from `/etc/skel`: `.config/dms/settings.json`,
  `.config/dms/plugin_settings.json` and `.local/state/dms/session.json`, using keys DMS
  already has. Look a key up in DMS's source (`Common/settings/SettingsSpec.js`,
  `SessionSpec.js`, `DCommon/Common/settings/Shared*Spec.js`, `DockConfig.js`) first.
- DMS's cache file `.cache/dms/cache.json`, seeded once from `/etc/skel`, for
  `pluginViewFilter` only (owner approved, 2026-11-30; keys in `Common/CacheData.qml`).
- DMS plugins in `~/.config/dms/plugins` (its plugin system).
- Our own plugins in DMS's system plugin folder `/etc/xdg/quickshell/dms-plugins/` (added 2026-11-28).
- DMS's packager policy file `/usr/share/dms/cli-policy.json` (not part of the dms package; keys from
  `core/internal/clipolicy`). The user's `/etc/dms/cli-policy.json` wins over it (added 2026-11-28).
- What DMS reads from the system: `/etc/os-release` (`ID`, `LOGO`), icon themes, our own
  files at our own paths (for example `/usr/share/oni-blue/logo/`).
- A systemd drop-in for `dms.service` that only says when or how it starts.
  `30-oni-memory.conf` (2026-12-19) says how systemd runs it: its slice, memory floor and
  restart pacing (docs/MAINTAINING.md → Low memory). Read as "how it starts"; the owner
  hasn't confirmed that reading yet.
- `DMS_SHELL_DIR=/usr/share/quickshell/dms` in that drop-in, and nothing else: DMS's own
  setting, pointing at the dms package's own unchanged folder, so DMS doesn't unpack a
  48 MB copy into RAM per user (owner approved, 2026-12-01). It was banned before because
  on 2026-11-28 it pointed DMS at a patched copy; patching stays banned.
- The Hyprland files DMS writes (`~/.config/hypr/dms/*.lua`) stay DMS's. Our defaults
  load before them.

Never:
- Patch, sed, overwrite or replace anything in the `dms` or `quickshell` packages
  (`/usr/share/quickshell/dms`, `/usr/bin/dms`), or the copy `dms run` unpacks to
  `/run/user/*/dms-shell/`.
- Point DMS at any other shell folder (`dms run -c`, `DMS_SHELL_DIR` with another path).
- Replace one of DMS's own files at its path with ours.

Checks: the build runs `rpm -V dms` and fails on any change, and fails if a drop-in sets
`DMS_SHELL_DIR` to anything but the package's folder, or that folder isn't the package's,
unchanged, at the program's version. In a VM, `rpm -V dms quickshell` may show only `T` (ostree resets
timestamps); any `S`, `5` or `M` flag means DMS was modified.

## The login screen: dux-greeter (added 2026-12-01)

DMS's greeter (`dux-greeter`, `/usr/bin/dms-greeter`) under greetd is DMS too. Same rule:
configure it, never change it.

Allowed:
- `/etc/greetd/config.toml` (ours, seeded once) and `/etc/greetd/dms-hypr.lua`, the
  Hyprland file it reads through `-C`.
- What `dms-greeter sync` and DMS Settings → Greeter do when the person asks.
- Its cache folder `/var/cache/dms-greeter`: our default links and `memory.json`, from tmpfiles.
- Pinning the `greeter` user's UID by name in `/etc/sysusers.d`.

Never: patch, sed or replace `/usr/bin/dms-greeter` or its files, or run
`dms-greeter enable` or `sync` at build time.

If something can't be done through settings, tell the owner. Don't patch around it.
