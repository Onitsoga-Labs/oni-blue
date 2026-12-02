# Launcher (oniLauncher)

Oni Blue's own launcher, as a DMS plugin. Design: `docs/design/launcher.md`.

It runs DMS's own launcher engine (`qs.Modals.DLauncherV2` Controller) for apps, files,
clipboard, settings, power and DMS plugins, and draws its own view on top. It adds:

- an offline calculator and unit conversion (`Calc.js`, no currency);
- Run a command (`>`), with history kept on this computer;
- a Web apps chip and section, grouped by browser and profile (names from oniWebApps);
- chips that fit in one row, then More ▾; the wheel steps through them; the settings
  page picks which show and their order;
- a gear that opens DMS Settings → Plugins → Oni Launcher;
- glass that follows DMS's Window opacity, with DMS's blur;
- web search, **off by default**, with a choice of engine (DuckDuckGo, Startpage,
  Brave Search, Google or a custom `https://…%s` address). It sends only on Enter;
- log out, restart and shut down ask for a second Enter.

## Files

| File | What it does |
|---|---|
| `LauncherDaemon.qml` | Holds the window, the IPC (`dms ipc call oniLauncher …`) and the dock swap. |
| `LauncherWidget.qml` | The dock button: the mark on a disc in DMS's logo color (Settings → Dock), the mark in the matching ink. |
| `LauncherSettings.qml` | DMS Settings → Plugins → Oni Launcher. |
| `DmsBridge.qml` | The only file that calls DMS. Recheck it after a DMS update. |
| `LauncherModel.qml` | State: text, mode chip, sections, selection, actions. |
| `LauncherWindow.qml`, `LauncherPanel.qml`, `PreviewPane.qml` and the small parts | The view. |
| `Model.js`, `Calc.js` | Pure logic. Tests: `bun scripts/test-launcher.js`. |
| `Glyph.qml`, `Icons.js` | Phosphor duotone icons (Material without the font). |
| `translations/<lang>.json` | Our words in DMS's 22 languages (`I18n.trFor("oniLauncher", …)`). |

## How it opens

`/usr/bin/oni-launcher` calls this plugin's IPC. When the plugin is off or "Open this
launcher" is off, it opens DMS's launcher instead. The keys (Super, Super+Space,
Super+R, Super+.) and the touchpad gesture call `oni-launcher`.

`ujust launcher oni` and `ujust launcher dms` switch an existing account: the plugin,
the dock button (DMS's own `launcherEnabled` switch plus our dock widget) and the
launcher lines in `~/.config/hypr/dms/binds.lua`.

## Never

- Never change DMS's files. Everything here goes through DMS's plugin API, its
  settings and its IPC.
- Never write DMS settings at start or on a timer. The dock swap runs only on a click
  in this page or on `ujust launcher`.
