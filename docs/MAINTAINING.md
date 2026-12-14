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

The VM window: `run-vm.sh` serves the screen over SPICE on `<sockets>/spice.sock` and
opens virt-viewer's `remote-viewer` on it, when that's installed and QEMU has SPICE
(`-chardev help` lists `spicevmc`); else QEMU's GTK window (`VM_GTK=1` forces it).
Closing the viewer stops QEMU. On x86 the VM gets a USB tablet (the ARM machine already
had one), so neither window grabs the cursor (owner, 2026-11-30: the cursor kept
vanishing in QEMU's window). Screenshots: `screendump` on the monitor still needs
`VM_NOGL=1`, with either window.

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
| Plugins page shows all | `system_files/etc/skel/.cache/dms/cache.json` | DMS's own cache: `pluginViewFilter: "all"` and its `configVersion` (3 in DMS 2.1.2; check `Common/CacheData.qml` when DMS updates). DMS's default is "enabled", which hides a plugin once it's switched off (owner approved, 2026-11-30). Accounts made earlier, or a cleared `~/.cache`, get DMS's default |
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
| Window transparency (`windowTransparency`) | Bar button: solid windows, or DMS's Window opacity | Only sets DMS's `hyprlandWindowOpacity` (100, or the value it remembers in its plugin data). Never Hyprland itself |
| Light or Dark (`oniLightDark`) | Bar button for DMS's light / dark mode | `Theme.setLightMode`, like DMS's Dark mode tile. DMS has no bar widget for it (2.1.2) |
| Title bars (`titleBars`) | Dash tab for hyprbars (`Super+Shift+T`, or Title bars in the launcher): Auto / On / Off per app, buttons | Writes `~/.config/hypr/hyprbars-*.txt` |
| Wisp (`wisp`) | Glowing "Opening …" note when a shortcut opens an app | See below |
| Oni Color Picker (`oniColorPicker`) | `Super+Shift+C` → `dms ipc call oni-color-picker pick`; card, formats, recent colors | Uses hyprpicker, falls back to `dms color pick`. Not DMS's own `color-picker` IPC target |
| Oni Emoji (`oniEmoji`) | Launcher plugin, trigger `:` (`Super+.`) | Data: `unicode-emoji` + `cldr-emoji-annotation`. Recents in `~/.local/state/dms/plugins/` |
| Oni UPS (`oniUps`) | Bar widget + daemon reading NUT (`upsc ups@localhost`) | `oni-setup-ups` sets NUT up and shows the widget |
| Gestures (`oniGestures`) | Settings page for touchpad swipes and pinches | See below. Writes nothing; DMS saves its choices |
| Web apps (`oniWebApps`) | Daemon: labels web apps in the launcher by browser and profile, or hides them | See below. Changes DMS only through `SessionData`'s own per-app functions |

Third-party ideas we rebuilt as our own get a credit line in README.md → Credits, and keep
the original MIT notice next to any code we kept.

### Updates never rewrite DMS settings

Owner rule (2026-11-29): a choice made in DMS stays. DMS's files
(`~/.config/dms/settings.json`, `plugin_settings.json`, `~/.local/state/dms/session.json`,
`~/.cache/dms/cache.json`) are seeded once from `/etc/skel` when the account is made, and the installer writes the
new account's choices once. Nothing at login or after an update writes them. Plugins
change DMS only through DMS (`SettingsData.set`, `savePluginData`), and only on a click.
The build fails if any file in `/usr/bin`, `/usr/libexec/oni-blue`, systemd, profile.d,
autostart or our just files names those files, except `oni-setup-ups` (writes, only when
the user runs it) and `self-test` (reads). Adding one means adding it to that check on
purpose, and it must never run by itself. A new default goes in `/etc/skel` and reaches
new accounts only.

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
`outputs.lua` replaces it once Displays is saved), animations (DMS 2.1.2 doesn't write
`animations.lua`).

Default browser: the picker keeps links (owner, 2026-11-30). Browsers make themselves
the default (Helium's "Make default", Chromium's `xdg-settings`, Firefox through GIO),
and that showed in DMS Settings → Default apps and took links from the picker. So "Keep
the picker as the default browser" starts on again (it was off from 2026-11-29, when DMS
won). `oni-browser-default.path` puts the picker back and shows that browser first in
it, with a notice saying how to turn this off. A pick in DMS Settings can't be told
apart from a browser's own (Firefox writes the same four types DMS does), so it's
treated the same; the person turns the setting off (or `ujust browser-picker off`) to
let another default stay. Accounts whose picker settings were saved with the old
default keep their saved value (we don't rewrite them).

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
  2026-11-29: "Pinch sensitivity" is niri-only), and no plugin in DMS's registry does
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
- "Apps only" means the command contains `uwsm app`, `app2unit`, `gtk-launch` or `flatpak run`.
- **When Hyprland's Lua API changes** (`/usr/share/hypr/stubs/hl.meta.lua`): check
  `hl.bind`, `hl.dispatch` and `hl.dsp.exec_cmd` still look the same. If the wrapper
  fails, it does nothing (pcall), and shortcuts still work.

### Web apps

- A daemon plugin (`OniWebApps.qml`) plus a settings page. It finds web apps in DMS's own
  list (`DesktopEntries.applications`, entries whose `Exec` has `--app-id=`), and gets the
  browser and profile names from `browser-picker --web-apps-json` (one parser for the
  browsers' files). It joins them by desktop id, or by app id + profile folder.
- **Labeled** writes an override per app: `comment` "Helium · Work", and `name`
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
  `appOverrides` or `hiddenApps` change, when a setting changes, and every 5 minutes (profile
  renames change no file DMS watches). Switching the plugin off (Settings → Plugins sets
  `enabled: false`, then destroys the daemon) undoes what it set; a shell restart doesn't.
- `dms ipc call oniWebApps status` prints what it owns and sees; `refresh` scans again.
- **When DMS updates**, check in the source: those six `SessionData` functions and the
  `appOverrides` / `hiddenApps` keys (`Common/settings/SessionSpec.js`); that the launcher
  still uses the override's `name` and `comment` (`transformApp` in
  `Modals/DLauncherV2/ItemTransformers.js`, `applyAppOverride` and the search index in
  `Services/AppSearchService.qml`); that DMS still doesn't reload `session.json` from disk;
  and that `PluginService.disablePlugin` still saves `enabled: false` before unloading.

## Title bars (hyprbars)

- **The way in** (owner, 2026-11-30): the per-app panel is the `titleBars` plugin's dash
  tab. `Super+Shift+T` (skel `binds.lua`) and the launcher entry **Title bars**
  (`com.onitsoga.OniBlue.TitleBars.desktop`, for older accounts too) both run
  `dms ipc call dash toggle plugin_titleBars`; DMS 2.0 names a plugin's dash tab
  `plugin_<id>`. The guide's Title bars slide teaches exactly that: open it, pick, open
  the app again. If the plugin's id or DMS's naming changes, change all three.

- Built from `hyprland-plugins` for the exact Hyprland version in the image, in a
  throwaway stage: `build_files/build-hyprbars.sh`. A plugin loads only in the Hyprland
  version it was built for; the build checks `hyprbars.built-for`.
- Four Oni Blue patches, each guarded by `grep -q` lines, so a changed upstream file stops
  the build instead of building something wrong:
  1. **Auto bars:** no bar on windows that draw their own: xdg-decoration's request,
     then KDE server-decoration's, then for X11 `_MOTIF_WM_HINTS` (read on Hyprland's
     own XWM connection). A window that asked for neither gets no bar.
  2. **Button feedback:** hover lighten, pressed look, action on release
     (`m_iOniPressed`, `oniButtonAt`).
  3. **Big bold glyphs, centered:** the glyph font is `Phosphor-Bold` (installed by
     `build.sh`, sha256-checked; the title font is the fallback), drawn at 0.95 of the
     button instead of 0.62. Hyprland centers a text's line box, not the glyph, so
     `oniInkOffset` measures the glyph once with the same Pango layout and moves it.
     Links `pangocairo`.
  4. **Squircle buttons:** `roundingPower` 4 instead of 2 on the button box (owner,
     2026-11-29). Window corners match: `decoration.rounding_power = 4` in
     `general.lua` (DMS sets the radius, never the power).
- Button glyphs and colors: `_hb_style` in `general.lua`. Glyphs are Phosphor code
  points written as UTF-8 bytes (x U+E4F6, plus U+E3D4, corners-out U+E1D0); look a new
  one up in Phosphor's `Phosphor-Bold` font, not in Inter. The saved
  `~/.config/hypr/hyprbars-buttons.txt` only picks actions; the style comes from us.
- Default buttons, right to left: close, maximize (owner, 2026-11-29; the float button
  went: it dropped windows under the DMS bar, out of reach). They're
  the `_hb_add` lines in `general.lua` and the defaults in `/usr/bin/hyprbars-toggle`;
  keep the two the same. A user's own `hyprbars-buttons.txt` wins over both.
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
- **When Hyprland updates:** the plugins tag is `v<major>.<minor>.0`. Compile-test the
  patch before a full build:

  ```bash
  podman run --rm -v ./build_files:/ctx:ro,z registry.fedoraproject.org/fedora:45 bash /ctx/build-hyprbars.sh
  ```

  If a guard fails, read the new `barDeco.cpp` and move the patch to the matching code.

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
- **The bar button** (`windowTransparency` plugin) sets DMS's own key, nothing else:
  see-through → 100 (remembering the old value in its plugin data), solid → that value
  (85 the first time). `SettingsData.set` saves it and DMS rewrites `layout.lua`.
- **Our Quickshell surfaces** (browser picker, Wisp, color picker) look like DMS's popups:
  panel alpha = DMS's popup transparency (`popupTransparency`, Theme → Surfaces), blur only
  when DMS's Background blur is on. The plugins use DMS's `WindowBlur`; the picker reads
  `~/.config/dms/settings.json` (read only) and sets `BackgroundEffect.blurRegion`. Both
  are the ext-background-effect request DMS's own popups make. No layer rule blurs them.
- **Resize on any edge** is DMS's too (`hyprlandResizeOnBorder`, `hyprlandBorderGrabArea`,
  seeded once in `/etc/skel`): DMS's `layout.lua` always writes `resize_on_border`, so ours
  in `general.lua` never took effect.
- Build checks: `general.lua` has no opacity or blur, `rules.lua` has no opacity, opaque or
  blur rule (Rofi's dialog layer excepted), the plugin never runs `hyprctl`.
- Still ours, on purpose: Rofi's layer blur (the quit dialog, not a window), Ghostty's
  `background-blur = true` and Dux Files' own blur (each app's own setting, seeded once),
  and the GTK fix below.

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
- **When GTK or Hyprland updates:** set DMS's Window opacity under 100, then open a GTK
  app over a busy wallpaper (Calculator, Bazaar, Files). Sharp detail behind it means no
  blur. Check the variable is set:
  `systemctl --user show-environment | grep GDK_WAYLAND_DISABLE`. To see whether the fix
  is still needed, run one app without it: `GDK_WAYLAND_DISABLE= flatpak run
  org.gnome.Calculator`. If that one is frosted too, Hyprland now handles GTK's request:
  drop the line and its build check.
- Qt apps (DMS) and Chromium apps (Helium) don't use this protocol.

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
  Without it, files open in whatever app claims the type (Helium claims images).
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
  DMS's own launcher runs terminal apps with its session `terminalOverride`, or
  `$TERMINAL`, not this list.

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

## Browser picker

- `/usr/libexec/oni-blue/browser-picker`. Links go to it (it's the default browser).
- `oni-browser-default.path` watches `~/.config/mimeapps.list` (where DMS, `xdg-mime`
  and GIO write). If a browser became the default, `browser-picker --keep-default` puts
  the picker back, saves that browser as `claimed` (shown first while the person hasn't
  ordered the browsers by hand) and sends one notice. Skipped when "Keep the picker as
  the default browser" is off (on by default since 2026-11-30). If
  `~/.config/mimeapps.list` already names the picker, a higher-ranked file
  (`hyprland-mimeapps.list`) decides and it does nothing, so it never loops.
  `ujust browser-picker off` turns the setting off before it hands links to Helium.
- Keys (`Keys.onPressed` in its `shell.qml`): arrows move between profiles, their
  buttons and web apps; Enter or Space opens what's chosen; C (or the Copy button in the
  link bar) copies the link with `wl-copy` and closes. Shift+number arrives as
  `!@#…`: match it only when the key typed one character, since `indexOf("")` is 0
  (arrows and Shift once opened profile 1 in a private window, 2026-11-29).
- Its glass is DMS's (see Window glass): no Glass setting of its own.
- Icons: Material Symbols from DMS's own install, except the New window, Open link
  here and private buttons: Phosphor Duotone (`app-window`, `arrow-square-out`,
  `detective`), from `/usr/share/fonts/phosphor/Phosphor-Duotone.ttf` (pinned with its
  sha256 in build.sh, next to Phosphor-Bold). A duotone icon is two glyphs drawn on top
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
- `browser-picker --app ID` opens a web app. If its program is gone (a Thorium web app from
  before 2026-11-30, see Browsers), it starts it through its browser with the same arguments.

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

- One list, `system_files/usr/share/oni-blue/browsers.json`, for the installer's Browser
  screen and for first boot: id (the browser picker's id), name, maker, engine, brand
  color, icon (an address, see Installer ISO), how (`homebrew`, `flathub` or `github`), app (cask, Flathub id or GitHub
  repo), the card's text and source line, `pick` (starts picked), `warn`, `remove`, and
  for Flathub ones `verified` and `bazaar` (+ `bazaarWhy`). The build checks every entry.
- **Bazaar's rating on the cards** (owner, 2026-11-29: "verify all the browsers"):
  `scripts/check-browsers.py` reads Flathub's public data and rates each Flathub browser
  with Bazaar's own rules (`bz-app-permissions.c`, `bz-safety-calculator.c` in
  bazaar-org/bazaar: highest permission level wins, open source goes down one).
  `--write` saves it. The installer card shows "Bazaar says …, verified or not: why",
  in the warning color for High Risk. Rerun it when you touch browsers, and when Bazaar
  changes its rules. Firefox is in Bazaar but not on its front page: search for it.
- **Adding and removing later.** Bazaar adds and removes the Flathub ones. Helium
  (Homebrew) and Thorium (an AppImage) aren't in Bazaar, so their entries carry
  `remove` (`ujust remove-helium`, `ujust remove-thorium`), and the installer shows it
  on their cards in a highlighted box (owner, 2026-11-29). The build fails if a browser
  that isn't from Flathub has no `remove`, or names a recipe `oni-blue.just` doesn't
  have. Removing keeps the profiles; `ujust install-helium` / `install-thorium` bring
  them back. Nothing reinstalls a removed browser: first login runs once, and Thorium's
  update timer only runs while the AppImage is there. Keep the text true: who packages it on Flathub
  (`flathub::verification` in `https://flathub.org/api/v2/appstream/<id>`) and what it
  sends home.
- Who installs what: `oni-flatpak-install.service` installs the picked Flathub ones for
  the whole computer, with the rest of `flatpaks.list` (remembered in
  `/var/lib/oni-blue/flatpaks-seen`, so a browser the person removes stays removed).
  `oni-browser-setup.service` (user, first login, `browser-setup`) installs Helium
  (`helium-setup`, Homebrew) and Thorium (`thorium-setup`) in the home folder, sets the
  browser picker as the default browser once, and notifies when done. No
  `/etc/oni-blue/browsers` (the installer had no internet, or an older install):
  Helium. Done once per account: `~/.local/state/oni-blue/browsers-installed`.
- Without internet, all of them wait (`nm-online`) and start the moment a connection
  comes up; first login shows one "Waiting for the internet" notification
  (`/usr/libexec/oni-blue/wait-online`). Before 2026-11-29 Helium gave up after 5
  minutes and the Flathub apps retried every 5 minutes, so a laptop set up without
  Wi-Fi had no browser (the owner's laptop).
- **Thorium** isn't on Flathub or Homebrew for Linux. `thorium-setup` takes the
  AppImage for the processor (AVX2, AVX, SSE4, SSE3) from the latest release of the
  repo in the list, checks it against the SHA-256 GitHub lists for it (the API's
  `digest`), and keeps it in `~/Applications/Thorium.AppImage` with a menu entry
  (`thorium-browser.desktop`, the picker's id). `oni-thorium-update.timer` (user,
  daily, only when Thorium is there) updates it; `ujust install-thorium` does it now.
- **Thorium starts through `/usr/libexec/oni-blue/thorium`.** Chromium writes into each
  web app the path in `CHROME_WRAPPER`, or else its own program file. Thorium's AppImage
  `AppRun` (`infra/APPIMAGE/Thorium.yml` in the Thorium repo) runs `usr/bin/thorium`
  straight and sets no `CHROME_WRAPPER`, so web apps got the temporary
  `/tmp/.mount_…/usr/bin/thorium` and broke once Thorium closed (found 2026-11-30).
  Helium's AppImage sets `CHROME_WRAPPER="${APPIMAGE}"`, so Helium is fine. Our launcher
  sets `CHROME_WRAPPER` to itself and runs the AppImage; the menu entry runs the
  launcher. `thorium-setup` (also daily, before it looks for a new version) points old
  entries at the launcher: only an Exec line starting with `/tmp/.mount_*/usr/bin/thorium`,
  or our own entry's AppImage path, and only its first word. If Thorium's `AppRun` ever
  sets `CHROME_WRAPPER` to `$APPIMAGE`, the launcher can go.
  The repo is `gz83/thorium`: since M138 (2026-02) the founder's repo
  (`Alex313031/thorium`) publishes releases without Linux files, and its latest release
  notes point to gz83, a project collaborator, for current builds (checked
  2026-11-29). **Check this when you touch it:** if Alex313031's releases carry Linux
  AppImages again, switch `app` back.
- Adding a browser: an entry in `browsers.json`, and (for its profiles) a line in the
  browser picker's `BROWSERS`. A new `how` needs code in `flatpak-install` or
  `browser-setup`.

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
- **Disk space.** The VM's scratch disk (`output/iso/scratch.img`, sparse) grows to about
  60 GB since the apps came on the stick. `make-iso.sh` stops if less than 70 GB is free
  and removes the scratch disk at exit, also after a failure (2026-11-29: a failed run
  left 36 GB behind and filled the host). Each image build leaves untagged layers
  behind; `podman image prune -f --filter until=3h` frees them and keeps the newest
  build's cache.
- The wizard is `installer/files/usr/share/oni-blue/installer/shell.qml`; the root
  backend is `installer/files/usr/libexec/oni-blue/oni-install` (disks / start / finish).
  The backend talks to the wizard in lines: `STEP id text`, `DETAIL text`,
  `PROGRESS pct done total` (bytes on the new disk against the image size) and
  `ERROR text`. Any failed command stops it with an ERROR naming the command; tool
  output goes to `/run/oni-install/install.log` (bootc's to `bootc.log`).
- Steps: Welcome, Disk, Account, Wallpapers, Internet, Apps (the stick's apps, then
  Browser and Android, those two only with internet), Privacy, Install (owner's order,
  2026-11-29). One screen per topic; page numbers in `shell.qml`: 0 welcome, 1 disk,
  2 confirm, 3 account, 7 wallpapers, 9 internet, 12 apps, 10 browser, 11 android,
  8 privacy, 4 installing, 5 done, 6 error. The step bar is built from a
  list of steps and their pages (`stepsRep.steps`). The copy starts at "Erase and
  install", so everything after Disk happens while it runs; nothing before the
  Internet screen needs the internet (wallpaper previews and time zones are on the
  stick). Account → Wallpapers → Internet → Apps → Browser → Android → Privacy use Next; Install is on
  the Privacy screen.
- **Apps on the stick** (owner, 2026-11-29, ONI-125). `installer/build.sh` installs
  `flatpaks.list` from Flathub into a Flatpak installation of its own,
  `/usr/share/oni-blue/flatpak` (`FLATPAK_SYSTEM_DIR`), on the installer image only. It
  writes the names for the Apps screen to `installer/apps.json` and fails if an app is
  missing. About 5 GB installed, about 1.7 GB more on the ISO: the apps use several
  GNOME runtime versions, each with its Mesa (GL) extensions. `oni-install start`
  copies it (`cp -a`, hard links kept) to the stateroot's `var/lib/flatpak` after bootc
  (step `apps`, "Add your apps"); a failed copy only logs, and first boot downloads
  instead. Right after the copy it labels them for SELinux (`setfiles -r` on the
  stateroot; the stick's copy has no labels, about 6 s). The apps keep Flathub as their
  source, so `oni-flatpak-update.timer` and Bazaar update them. Silverblue's
  `flatpak-add-fedora-repos.service` still adds Fedora Flatpaks at first boot (the copy
  has no `.fedora-initialized`).
- The Apps screen (page 12) lists the stick's apps and offers the ArtCraft launcher
  (owner, 2026-11-29): off to start with, never on the stick, a download at first boot
  (`/etc/oni-blue/artcraft`, then `flatpak-install`). Its card groups what the launcher
  offers (`artcraftSuites`: office, photo/video/sound, design, 3D and industrial design)
  so people know what they pick, has a PRIVACY note (getartcraft.com, GitHub, the font
  preview server) and a line on the Privacy screen. ArtCraft's source is
  `artcraft-oci`, `https://getartcraft.com/artcraft-oci.flatpakrepo`, an OCI registry:
  installs and updates log in through a helper on a session bus, so `flatpak-install`
  and `oni-flatpak-update.service` run flatpak in `dbus-run-session` (package
  `dbus-daemon`; the system bus stays dbus-broker). When ArtCraft's list of apps
  changes, update `artcraftSuites` and `ujust artcraft`'s comment.
- Words on every screen are for someone who has never installed a system: short, plain,
  say what happens and what they can change later. Keep that when you add text.
- The Internet screen (page 9, owner 2026-11-29) is optional: Skip, or Next once
  online. It shows whether a cable is connected (`nmcli -t device`, checked every few
  seconds until the install starts) and lists Wi-Fi networks (`nmcli device wifi
  list`, strongest first, one row per name). Joining sends `{"ssid","password"}` to
  `oni-install wifi` in a file in `$XDG_RUNTIME_DIR` (removed at once), so the password
  is never on sudo's command line or in the journal; the backend runs `nmcli device
  wifi connect` and turns its errors into plain words. `finish` copies every Wi-Fi
  network saved in the live session (`/etc/NetworkManager/system-connections/*`,
  `type=wifi`, mode 600) into the new system, so first boot is online. Hidden and
  work (802.1X) networks aren't offered there; set them up after installing.
- The Browser screen (page 10) is in the flow only when the installer is online (or
  was shown once already). Each card shows the browser's own icon, loaded while the
  screen is open from where the browser publishes it (`icon` in the list: Flathub's
  listing, or Helium's and Thorium's code repositories), never copied into Oni Blue;
  its letter shows until then. The Privacy screen says browsers keep their own privacy
  settings and that Oni Blue doesn't change them (owner, 2026-11-29). It lists `/usr/share/oni-blue/browsers.json` (see Browsers)
  with a card each, plus "I'll install my own later"; any number can be picked, Helium
  starts picked (`"pick": true`). `finish` writes the picked ids to
  `/etc/oni-blue/browsers` (an empty file means none). Not shown: no file, and first
  login installs Helium.
- After the account page comes the Wallpapers screen (page 7). Oni Blue's own set
  (`"always": true` in `index.json`) always comes along and isn't shown (owner,
  2026-11-29). The screen offers only the extras: every one starts picked, with
  switches for all, the dark ones, the light ones and each style, and a tile per
  picture. Leaving out every extra is fine. `finish` copies the own set and the kept
  extras from the live system into the new home folder (see Wallpapers).
- The Privacy screen (page 8) asks about the weather (use my location / type a city / no
  weather). "Use my location" starts picked, so Install works at once (owner's call,
  2026-11-29; the sharing switches stay off). `finish` writes the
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
  - The installed system is `ostree/deploy/<stateroot>/deploy/<checksum>.<n>`. Look for
    exactly that; a loose "any folder under deploy/" also matches `<stateroot>/var/cache`.
  - `/proc`, `/sys` and `/dev` are bound into the new system with `--rbind` and then
    `--make-rslave`. Without rslave, unmounting them also unmounts the live system's
    `/dev/pts` (sudo then fails with "unable to allocate pty").
  - The live session doesn't start DMS or the start-up screen (owner, 2026-11-29: keep
    it light; the installer covers the whole screen anyway). "Try Oni Blue first"
    starts both with `systemctl --user start`, then closes the installer; the "Install
    Oni Blue" app opens it again.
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
- **Helium waits for Homebrew.** `brew` exists before `brew-setup` is done (it still
  sets the owner and turns analytics off), so `helium-setup` waits until the service
  is no longer `activating`.
- **Downloads wait for the internet.** The Flathub apps and the browsers wait with
  `nm-online` instead of giving up (see Browsers).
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
- **Not on the login screen.** GDM's greeter runs as its own user (group `gdm`, a
  dynamic uid such as 60578) with a user manager, so `systemctl --global enable` units
  start there too. Every `oni-*` user unit with an `[Install]` section has
  `ConditionGroup=!gdm` (the build checks it). Found 2026-11-29: the app notice showed on
  the login screen.
- **The list of included apps.** `flatpaks.list` (Flathub) and `packages.txt` (RPM).
  When one changes, update the welcome guide's `HAVE` list in `guide.js`, the table in
  `docs/GUIDE.md` → Already on your computer, and `docs/FEATURES.md` → Apps.
- **Apps from the stick.** The installer copies the Flathub apps into
  `/var/lib/flatpak` (Installer ISO → Apps on the stick). `flatpak-install` counts an
  app that's already installed as done, so with all of them there it exits at once,
  with no internet and no notice. It still installs what's missing: a Flathub browser
  picked in the installer, an app a later OS update adds to `flatpaks.list`, and the
  ArtCraft launcher when it was picked (`/etc/oni-blue/artcraft`).

## Privacy defaults

Owner's rule (2026-11-29): nothing privacy-related (location, data sent to a service,
tracking, sharing) is on or pre-selected by default. Ask in the installer, or leave it
off with an obvious way to turn it on. When unsure, ask the owner. One exception, the
owner's call (2026-11-29): the installer's weather question starts on "Use my location"
(shown on the same screen, one tap to change).

| What | Default | Where it's set | Turn on |
|---|---|---|---|
| Location (GeoClue's agent) | Off, unless "Use my location" in the installer (it starts picked there) | `build.sh` (`Hidden=true`), `oni-install` writes the user's autostart file | `ujust location on` |
| Fedora's install count (countme) | Off, unless switched on in the installer | `build.sh`: `systemctl disable rpm-ostree-countme.timer` | `ujust countme on` |
| Homebrew analytics | Off, unless switched on in the installer; set once | `brew-setup.service.d/10-oni-blue.conf`: `homebrew.analyticsdisabled` in Homebrew's own git config, skipped when `/etc/oni-blue/homebrew-analytics-on` exists | `brew analytics on` |
| NetworkManager's connectivity check (fedoraproject.org every 5 min) | Off, unless switched on in the installer | `/usr/lib/NetworkManager/conf.d/50-oni-blue-connectivity.conf` (`enabled=false`, after Fedora's 20-) | `ujust connectivity-check on` (D-Bus property `ConnectivityCheckEnabled`, kept by NetworkManager) |
| DMS screen time log | Off | `/etc/skel` DMS settings | DMS Settings → Digital wellbeing |
| ArtCraft launcher (downloads from getartcraft.com and GitHub, font previews from ArtCraft's server) | Not added, unless switched on on the installer's Apps screen; then first boot downloads it | `oni-install` (finish) writes `/etc/oni-blue/artcraft`; `flatpak-install` | `ujust artcraft on` (`off` removes it, its apps and the source) |
| Android apps (Aurora Store, Google Play) | Not set up, unless picked on the installer's Android screen ("Not now" starts picked) | `oni-install` writes `/etc/oni-blue/android`; `oni-android-setup.service` downloads it once | `ujust setup-android` |
| Computer name | `oni-blue-<random word>`, never the person's name | installer `newHostName()` | Settings, or the installer's Account screen |

### Privacy in setup: always visible

Owner's rule (2026-11-29): the person always knows where privacy is touched, on every
setup screen.

- A choice that sends something off the computer, uses location, signs in to an account
  or is seen by others on the network shows a `PrivacyNote` next to it (blue PRIVACY
  tag plus one line: who gets what). Today: Account (computer name), Browser, Android
  (Aurora Store, Google Play), and the Privacy screen itself (weather, sharing).
- The Privacy screen's "Also in setup" column lists the choices from the other screens,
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
- DMS is two programs: the shell (`qs -p /run/user/…/dms-shell/…`, the big one) and its
  helper `dms run` (about 90 MB PSS, but only about 10 MB its own; the rest is its
  program file, shared and reclaimable). DMS's process list names both after the first
  menu entry whose Exec runs `dms`, so our entries never do: "Help: Keyboard Shortcuts"
  runs `/usr/libexec/oni-blue/keyboard-help` (the build checks). Before that, DMS
  showed up there as two "Help: Keyboard Shortcuts" (owner's laptop, 2026-11-29).
- DMS's screen frame and background blur (`frameEnabled`, `blurEnabled`) together cost
  about 48 MB in `qs` and 15 MB in Hyprland. New accounts start with both on: the frosted
  bar and panels (owner, 2026-11-29) and the connected frame (owner, 2026-11-30). Window
  opacity and blur are DMS's settings (see Window glass).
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
disk every minute), DMS's frame for new accounts (2026-11-29; frame and background blur together, software
drawing: 1232 MB used before, 1166 MB after; background blur came back the same day for
the look), the second clipboard history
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
  on the ISO, never in an update. A way for installed PCs to add new ones on request
  (for example a `ujust` download) isn't built yet (board card ONI-109).

## Wallpapers app

Owner, 2026-11-30: an app so people add, sort and group their own wallpapers without
touching files. "Super duper user friendly." In the launcher as **Wallpapers**.

- Two parts, like the Android apps app:
  - `/usr/libexec/oni-blue/wallpapers`: Python. With no arguments (or files) it opens
    the window (`qs -n -p /usr/share/oni-blue/wallpapers-app/shell.qml`). With a
    command it does one job and prints JSON: `list`, `thumbs`, `analyze`, `pick`, `add`,
    `add-builtin`, `look`, `pause`, `resume`, `group-*`, `use`, `trash`, `restore`,
    `cleanup`, `flatten`, `fix-folders`, `fix-current`, `show`, `apply-pending`.
    `wallpapers --help` lists them.
  - `shell.qml`: Quickshell. It only shows and asks; every change is one helper call.
    Colors and fonts from DMS's cache, like the Android apps window.
- One window: `qs -n`. Started again while open, the helper calls the window's
  IpcHandler (`qs ipc -p … call wallpapers open '[files]'`) and focuses it with
  `hyprctl` (title `Wallpapers`, class `org.quickshell`). Hyprland rule
  `oni-wallpapers-app` floats and centers it.
- Folders (the same as before): `Pictures/Wallpapers/Dark`, `Light`, `Any`. "Both" in the
  app is Any, with a link in Dark and in Light. The base is the XDG Pictures folder's
  `Wallpapers` if that exists, else `~/Pictures/Wallpapers` (the installer's path).
  `ONI_WALLPAPERS_DIR` overrides it for tests.
- Out of rotation ("Paused"): `Wallpapers/Paused/Dark|Light|Any`. It's next to the mode
  folders, not inside, so DMS never lists it, not even with recursive cycling on.
- Groups: `Wallpapers/.groups.json`, next to the pictures, so they move with the folder.
  `{"version": 1, "groups": [{"name", "paused"}], "pictures": {"file.webp": {"group", "qh"}}}`.
  `qh` is a quick hash (size, first and last 64 KB): a picture renamed in Files keeps
  its group. Written only when the person changes something. An unreadable file is
  kept as `.groups.json.bad` on the next change, never thrown away. The installer's
  `finish` writes the first one from the styles in `index.json` (Anime, Pixel Oni,
  Oni Blue…), only if there's none.
- Links and `wallpaper-any`: the helper makes and removes the `Dark/x -> ../Any/x` links
  itself, under the same lock (`flock` on `~/.local/state/oni-blue/wallpaper-any.seen.lock`)
  and updates the same seen list. So a link the person deleted stays deleted, and
  asking for Both again (A) brings it back on purpose. A real file in Dark with the
  same name as an Any picture is a clash: the app shows it, and Fix renames the Any one
  (" (2)") and links it.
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
  written here, not even when DMS isn't running (GNOME session): then the choice is
  saved as pending the same way, and GNOME's `picture-uri(-dark)` is set. Per-screen
  wallpapers on: it says so and changes nothing.
- The current wallpaper is kept on a real file. After a move, pause or trash, if a
  mode's wallpaper path is gone or was the picture changed, the helper sets the same
  picture's new path in that mode, else another picture of that mode (random when
  DMS's Random is on). Wallpapers outside the folder (Oni Blue's set in `/usr`) are
  left alone. `fix-current` does the same after a delete in Files.
- Adding: copy, never move (except a picture lying loose in `Wallpapers/` itself, which
  DMS never shows: "Sort them" moves it). `analyze` reads each picture once and
  suggests a look with the installer's numbers (`LIGHT`, `ANY_COLOR`, `ANY_BRIGHT`: keep
  them the same as `installer/build.sh`). Duplicates: same size, then sha256. Name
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
  scene, `QT_QPA_PLATFORM=offscreen`. Run the container as root (no `--userns=keep-id`:
  it chowns the whole image and holds podman's lock for many minutes).
- After a DMS update: check `wallpaper` IPC still has `get` and `set`, `theme getMode`,
  `settings openWith wallpaper_cycling`, the `session.json` keys (`perModeWallpaper`,
  `isLightMode`, `wallpaperPath*`, `perMonitorWallpaper`, `wallpaperCycling*`) and
  `WallpaperFormats.js`. If DMS gets a "set for mode" IPC, use it in `set_wallpaper()`
  and drop `oni-wallpaper-next`.

## Android apps

- `/usr/bin/oni-android` does everything (Waydroid). Its app, **Android apps**
  (`/usr/share/oni-blue/android/shell.qml`, Quickshell, opened by
  `/usr/libexec/oni-blue/android-app` or `ujust setup-android`), shows what's set up and
  fixes it: pick Aurora Store, Google Play or both, Repair, Reset Play Store, register
  with Google, Remove, Copy report.
  - The app runs every change as `oni-android job …`: a `systemd-run --user` unit
    (`oni-android-job`), so closing the window doesn't stop it. Output goes to
    `~/.local/state/oni-blue/android.log`, which the app follows (`# step`, `OK:`,
    `ERROR:` lines, Waydroid's download progress).
  - It polls `oni-android status --json` (every 2 s while busy, else 8 s). Status never
    wakes a frozen Android.
  - Root steps go through `pkexec oni-android --root-…` with our polkit action
    `org.oniblue.android` (a plain message instead of a command line). The root
    commands are an allow-list.
  - Test the window without Android: `ONI_ANDROID_CMD` points it at a fake helper, and
    `ONI_ANDROID_SHOT=file.png` saves a picture and quits.
  - Bug reports: `oni-android report` (also the app's Copy report) prints the OS,
    graphics, status, unit journals and the log tail. It drops IP addresses and
    Google device ids.
- The installer's Android screen (page 11, after Browser, only with internet) saves
  `nogoogle` or `google` in `/etc/oni-blue/android`. "Not now" starts picked and leaves
  no file.
- First boot: `oni-android-setup.service` (system) runs `oni-android --root-firstboot`:
  waits for the internet, `waydroid init` (with `-s GAPPS` for Google), then touches
  `/var/lib/oni-blue/android-firstboot` so it never runs again, even after a remove.
- Then `oni-android-apps.path` (user, global) sees that file and starts
  `oni-android-apps.service`: `oni-android finish` starts Android, adds F-Droid and
  Aurora Store (or opens Google's registration step), and marks the account done in
  `~/.local/state/oni-blue/android-ready`.
- The live ISO masks both (`installer/build.sh`). Test: pick each option in the VM
  installer, boot, check `journalctl -u oni-android-setup` and the user unit.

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
- **Brand type in the guide** (owner, 2026-11-30): headings are Outfit and text is Plus
  Jakarta Sans, as `branding/BRAND.md` says. Both are vendored in
  `system_files/usr/share/fonts/oni-blue-brand/` (OFL, license in
  `/usr/share/licenses/oni-blue-brand-fonts/`), and the guide loads them by path
  (`../../fonts/oni-blue-brand/`). The demo desktops (`.desk` and the other DMS
  pictures) draw with DMS's own face, Google Sans Flex, from `build.sh`; on a machine
  without it they fall back to the text face. JetBrains Mono is for code and terminals
  only, never for labels, counts or badges. Keys (`kbd`) use the text face.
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
- DMS can't show rpm-ostree's error text or offer a reboot for an image update; that
  would need a DMS change. Use `rpm-ostree upgrade --check` in a terminal to see the error.
