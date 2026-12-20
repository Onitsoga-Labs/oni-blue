---
name: oni-dms-plugins
description: Make or change one of Oni Blue's own DMS plugins (Wisp, Title bars, Gestures, Window transparency, Light or dark, color picker, UPS, emoji, Web apps, Launcher). Use when asked to add a DMS plugin, change a plugin's look or settings, or fix a plugin error in DMS Settings → Plugins.
---

# Oni Blue DMS plugins

**First, check this still applies.** DMS's plugin system changes between versions. Check
`Modules/Plugins/`, `Services/PluginService.qml` and the PLUGINS examples in the DMS
source for the version in the image. Fix this skill and `docs/MAINTAINING.md` when they're
out of date.

## Where things go

- Code: `system_files/etc/xdg/quickshell/dms-plugins/<id>/` (plugin.json, QML, README).
  This is DMS's system plugin folder: updates with the OS, no git update check. Users
  can't write there, so a plugin keeps its data in plugin settings or `~/.local/state`.
- On for new accounts: `"<id>": {"enabled": true}` in
  `system_files/etc/skel/.config/dms/plugin_settings.json`. Seeded once; never rewritten.
- Home-folder plugins are off by policy (`/usr/share/dms/cli-policy.json`);
  `ujust dms-plugins on` lets a user add their own.
- Ids: prefix new ones with `oni` and check the DMS registry has no plugin with that id.
- Build checks: add `test -f` lines in `build_files/build.sh`.
- Docs: a row in `docs/FEATURES.md` (Oni Blue tools, and "Your settings are yours" for a
  new default), a line in README if it's user-visible, a credit in README → Credits for
  any idea or code from someone else (keep their LICENSE next to kept code).

## Writing one

- Read a working example first (ours: `wisp/`, `oniGestures/`, `windowTransparency/`, `oniWebApps/` for a daemon that uses DMS's own `SessionData` functions;
  DMS: `PLUGINS/`).
- A plugin's settings page lives under Settings → Plugins; a plugin can't add a
  sidebar item of its own. System plugins can't be uninstalled, only switched off.
- Hyprland settings from a plugin: let DMS save them, have our Lua read
  `plugin_settings.json`, and run `hyprctl reload` from the settings page (Gestures).
- Use `Theme` colors so it follows the wallpaper. Plain short UI text.
- Every string a person sees goes through `t("...")` (`I18n.trFor("<id>", s)`), with its
  translation in all 22 `translations/<lang>.json`, and the layout mirrors right to left.
  `python3 scripts/check-translations.py` must pass. docs/MAINTAINING.md → Translations.
- Use DMS's current widget names from `qs.DCommon.Widgets` (`DIcon`, `DButton`, …), not
  the old `Dank*` ones: those log a deprecation error per plugin (2.1.2 and 2.2.1). Check
  `Common/Deprecation.qml` callers in DMS's source for the full list.
- Settings: `PluginSettings` with Toggle/Selection/Slider/StringSetting. Read values from
  `pluginData` with defaults; `pluginData` updates live.
- Overlays: `PanelWindow`, `WlrLayer.Overlay`, `WlrKeyboardFocus.None`, `mask: Region {}`,
  and a namespace.
- Glass is DMS's (owner, 2026-11-29): surface alpha `Theme.popupTransparency` (the
  launcher reads DMS's Window opacity, `SettingsData.hyprlandWindowOpacity`, so it
  matches the windows, ONI-174), and DMS's `WindowBlur` (`qs.Widgets`; `blurEnabled` only while it shows). No layer-rule blur, and
  never Hyprland opacity: a plugin changes DMS settings only with `SettingsData.set` on a
  click (see `windowTransparency`). docs/MAINTAINING.md → Window glass.
- Never write DMS's settings files at start or on a timer: updates must not undo a
  user's choice (build check in `build_files/build.sh`).
- Test in the VM: it loads (Settings → Plugins, no error), settings save, and the journal
  (`journalctl --user -u dms`) shows no QML errors.
