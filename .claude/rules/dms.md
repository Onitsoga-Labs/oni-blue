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
  Not seeded since DMS 2.2 made "all" its default (the build checks it stays so).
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
  copy into RAM per user (owner approved, 2026-12-01, for that path only; any other
  folder needs the owner again). DMS 2.2 ships no such folder (2026-12-20), so it isn't
  set now. It was banned before because on 2026-11-28 it pointed DMS at a patched copy;
  patching stays banned.
- Reading DMS's own files where DMS unpacked them: at build time (`dms doctor` as nobody,
  in `/tmp`) for checks, the greeter colors' templates and a copy of its icon font for
  our own windows; on a PC, the running DMS's folder (named in `$XDG_RUNTIME_DIR/dms.path`)
  to run its `scripts/gtk.sh` unchanged, as `gtk-first-apply` ran it from
  `/usr/share/quickshell/dms` before 2.2. Nothing that ships runs DMS from a copy; the
  design mocks in `docs/design/*/mock` render from a scratch copy inside a container, as
  before 2.2 (2026-12-20; read as "what DMS reads from the system"; the owner hasn't
  confirmed that reading yet).
- The Hyprland files DMS writes (`~/.config/hypr/dms/*.lua`) stay DMS's. Our defaults
  load before them.

Never:
- Patch, sed, overwrite or replace anything in the `dms`, `dms-cli`, `dux-qt-runtime` or
  `quickshell` packages (`/usr/bin/dms`, which carries DMS's shell since 2.2,
  `libdux-qt-runtime.so.0`), or the copy `dms run` unpacks to `/run/user/*/dms-shell/`.
- Point DMS at any other shell folder (`dms run -c`, `DMS_SHELL_DIR` with another path).
- Replace one of DMS's own files at its path with ours.

Checks: the build runs `rpm -V dms dms-cli dux-qt-runtime` and fails on any change. It
also fails if `DMS_SHELL_DIR` is set in DMS's drop-ins, in the environment files the user
manager or a login reads (`environment.d`, `user.conf.d`, `/etc/environment`, `profile.d`),
in our Hyprland files, uwsm's env or our helpers; if one of those or a user unit passes
`dms -c` or `--config`; if a drop-in replaces `ExecStart`; or if `/usr/share/quickshell/dms`
comes back. In a VM,
`rpm -V dms dms-cli dux-qt-runtime quickshell` may show only `T` (ostree resets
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
