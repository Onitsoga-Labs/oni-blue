# Our own launcher: design (ONI-128)

Status: design pass, 2026-11-30. Nothing is built yet. Build starts after the owner
answers the decisions at the end.

The owner's brief: DMS's launcher works but isn't beautiful. Ours is beautiful first,
does every job DMS's launcher does, and every part can be turned off. The browser
picker stays its own app. DMS is never modified (`.claude/rules/dms.md`).

**In short:** a DMS plugin (`oniLauncher`) with its own window, its own look and a dock
button. It reuses DMS's own services for apps, files, clipboard and settings search, so
it does everything DMS's does without copying it. It adds a calculator, unit conversion,
run a command, web search and a preview pane. A small script, `oni-launcher`, opens it
from Super, Super+Space, Super+R and Super+.; if our plugin is off or broken, the
script opens DMS's launcher instead.

## Mockups

Rendered offscreen in `localhost/oni-blue-dx:dev` with DMS's Theme colors (the blue
scheme DMS made for an Oni Blue wallpaper), DMS's fonts (Google Sans Flex, Material
Symbols Rounded) and real app icons. Source: `docs/design/launcher/mock/` (`render.sh`
says how). Web-app icons are lettered tiles here; the real ones are the sites' icons.

| | |
|---|---|
| ![Apps grid](launcher/launcher-grid.png) **Open (Super):** pinned apps, then all apps A–Z. Category chips on top. | ![Search](launcher/launcher-search.png) **Search:** results by part, matches highlighted, a preview pane with the app's actions. |
| ![Calculator](launcher/launcher-calc.png) **Calculator:** the answer as the top result. Enter copies it. Unit conversion works offline. | ![Emoji](launcher/launcher-emoji.png) **A trigger mode (Emoji, `:`):** the mode shows as a chip in the search pill. Backspace leaves it. |
| ![Web apps](launcher/launcher-webapps.png) **Web apps:** grouped by browser profile, with profile chips. | ![Current theme](launcher/launcher-grid-current.png) **Same launcher, another DMS theme:** colors come from DMS, nothing is hard-coded. |

![Settings](launcher/launcher-settings.png)
**Settings** (DMS Settings → Plugins → Launcher): one switch hands the keys back to DMS.
Each part has its own switch, trigger and "In All". Web search is off by default and
wears the PRIVACY tag.

## Look

- **One centered panel**, 1000 × 660 at "Comfortable" (Compact 820 × 540, Large
  1180 × 760). Corner radius 30, as see-through as the windows (DMS's Window opacity,
  ONI-174) with DMS's blur, a soft shadow. It opens
  with a short scale-and-fade (150 ms) and closes faster (100 ms).
- **Search pill** on top: the Oni Blue mark (tinted `Theme.primary`), a 21 px query, the
  result count and an Esc key cap on the right. In a trigger mode the mark becomes a
  chip ("Emoji", "Clipboard", "Run").
- **Chips** under the pill, each a Phosphor duotone icon in a soft circle and a name.
  Empty query: All, Web apps, Android, then app categories. With a query: the parts
  that matched, with counts. One row: chips that don't fit go in **More ▾** (ONI-174).
  The wheel, Ctrl+Tab and Ctrl+1–9 step through them. A gear at the right end of the
  pill opens the launcher's settings.
- **Empty query:** Pinned (the dock's pins), then All apps A–Z in a grid (8 columns at
  Comfortable). Most-used apps rise to the top as soon as you type.
- **With a query:** a list on the left, grouped by part, the best match first and
  selected. Matched letters are bold in `Theme.primary`. A **preview pane** on the right
  shows the selected item and all its actions with their keys. This replaces DMS's
  hidden Tab panel and right-click menu (both still work).
- **Footer:** key hints for what is selected now. It can be turned off.
- Colors are DMS's Theme tokens only (`surface_container*`, `primary`,
  `primary_container`, `outline_variant`…), so light mode and every wallpaper scheme
  just work. Fonts follow DMS's font setting.

## Keys

Global (Hyprland, seeded `binds.lua`, changeable in DMS Settings → Keybinds):

| Key | Does | Today |
|---|---|---|
| Super (tap) | Open or close the launcher | DMS `spotlight toggle` |
| Super+Space | Same | same |
| Super+R | Open in Run mode (`>`) | DMS launcher, no run mode |
| Super+. | Open in Emoji mode (`:`) | DMS launcher with `:` |
| Super+V | DMS's clipboard manager (unchanged, see decision 4) | same |
| Dock: Applications button | Open or close the launcher; right-click: overview | DMS launcher |
| Touchpad pinch in (gestures.lua) | Open the launcher | `dms ipc call launcher open` |

Inside the launcher (DMS's keys kept, so muscle memory carries over):

| Key | Does |
|---|---|
| Type | Search everything that's "In All". A trigger first (`=`, `>`, `/`, `?`, `:`, `cb`, `pw`, `qrg`, `!`) shows one part |
| ↑ ↓, Ctrl+J/K, Ctrl+N/P | Move; Ctrl+N/P jumps between sections |
| ← →, Ctrl+H/L | Move in a grid |
| PgUp / PgDn | Page |
| Enter | Open, or focus it if it runs (DMS's `launcherEnterAction`) |
| Ctrl+Enter | New window. In Run mode: run in the terminal |
| Shift+Enter | Paste (clipboard, emoji, calculator result) |
| Tab / Shift+Tab | Next / previous action in the preview pane |
| Ctrl+1–9 | Jump to a chip (part or category) |
| Ctrl+Tab / Ctrl+Shift+Tab | Next / previous part |
| Ctrl+P, Ctrl+E, Ctrl+H | Pin to dock, Edit app, Hide app |
| Menu, F10, right-click | Context menu |
| Backspace on an empty query | Leave the trigger mode |
| Esc | Close the preview menu, leave the mode, then close |

## How it takes over the keys without changing DMS

All three routes the rules allow are used. Nothing in `/usr/share/quickshell/dms` changes.

1. **Keyboard: our script in the seeded binds.** `system_files/etc/skel/.config/hypr/dms/binds.lua`
   (seeded once, DMS's file afterwards) calls `/usr/bin/oni-launcher` instead of
   `dms ipc call spotlight toggle`. The script:
   ```sh
   # oni-launcher toggle [query]   (sketch; open/close work the same way)
   dms ipc call oniLauncher toggleQuery "$query" 2>/dev/null ||
       dms ipc call spotlight toggleQuery "$query"   # DMS's launcher if ours is off
   ```
   The binds don't name a launcher. Switching our plugin off in DMS Settings → Plugins
   gives DMS's launcher back on every key at once, with no bind to edit. The same goes
   for `gestures.lua` (our file in `/usr/share/oni-blue/hypr`).
   - We don't add a second bind for the same key from `/usr/share/oni-blue/hypr`: it
     loads first and DMS's bind for that key would run as well.
   - Existing accounts keep their `binds.lua`. `ujust launcher oni|dms` rewrites those
     lines only when the person runs it (decision 3).
2. **Dock: our plugin's dock widget.** DMS's dock button calls
   `PopoutService.toggleDankLauncherV2()` directly. No setting points it elsewhere
   (checked in `Modules/Dock/DockLauncherButton.qml`). DMS docks host plugin widgets
   (`PLUGINS/SURFACE_WIDGETS.md`), so:
   - the seeded `dockConfigs[0].widgets` gets `{"widgetId": "dockLauncher", "enabled": false}`
     and our widget in its place, before `appsDock`;
   - our widget draws the same Oni Blue mark DMS's button draws today, with a hover lift.
     Left click toggles our launcher, right click opens the overview (as DMS's does).
   - Turning our plugin off removes our button. DMS Settings → Dock turns DMS's back on.
     The plugin's "Hand the keys back to DMS" button does that for you (decision 2).
3. **IPC:** the plugin's daemon registers `oniLauncher` (`toggle`, `open`, `close`,
   `toggleQuery`, `openQuery`), like `oni-color-picker` does.

## DMS plugin, not standalone Quickshell

**Pick: a DMS plugin** in `/etc/xdg/quickshell/dms-plugins/oniLauncher/`, type
`composite`: `daemon` (window, IPC, state) + `widget` (dock button).

| | DMS plugin | Standalone `qs -c oni-launcher` |
|---|---|---|
| Apps, frecency, hidden apps, per-app edits | DMS's own data (`AppSearchService`, `SessionData`). One truth for both launchers | Re-implement, and a second set of hides and edits |
| DMS launcher plugins (oniEmoji, any installed one) | Run in place: `PluginService` gives each plugin's `getItems` and `executeItem`, as DMS's launcher does | Impossible without a bridge: they import `qs.Services` and live in DMS's process |
| Clipboard, settings search, files, power, VPN, QR | DMS's services (`ClipboardService`, `SettingsSearchService`, `DSearchService`, `SessionService`, `DMSNetworkService`, `PopoutService`) | Partly through `dms` CLI calls; settings search and the QR window not at all |
| Theme, light mode, glass | `Theme.*`, live | Parse `~/.cache/dms/dms-colors.json`, follow changes by hand |
| Dock button | Same plugin | Still needs a plugin |
| Memory | No new process. The window loads on open and can unload on close | One more Quickshell process (~60–100 MB) |
| Speed on Super | In-process, instant | IPC to another process; first open slower |
| Settings | DMS Settings → Plugins, like every Oni Blue plugin (memory: settings through DMS) | Its own settings window |
| Risk | Uses DMS internals, which can change in a DMS update | Isolated from DMS changes |

The risk is real but contained (see Risks): every DMS call goes through one file,
`DmsBridge.qml`, and the `oni-launcher` script falls back to DMS's launcher.

## Feature table

DMS 2.1.2 (`Modals/DLauncherV2/`, `Services/AppSearchService.qml`, `Common/LauncherKeybinds.js`,
`Modules/Settings/LauncherTab.qml`). Keep = same job, our look. Improve = it does more.
New = DMS doesn't have it. Drop = stays DMS's.

| Feature | DMS today (setting / trigger / key) | Ours |
|---|---|---|
| App search (name, generic name, comment, keywords, id) | `AppSearchService.searchApplications` | **Improve**: same index, best match first, highlighted, preview pane |
| Most used, then last used | frecency from `launcherHistoryEnabled` data | **Keep**: DMS's data |
| Sort A–Z | `sortAppsAlphabetically` | **Keep**: DMS's key |
| Categories | section header drop-down | **Improve**: chips, Ctrl+1–9 |
| Grid or list | `spotlightSectionViewModes`, `appLauncherGridColumns` (4) | **Keep**: our own Apps view and Columns (the panel is wider) |
| Pinned apps | "Pinned" = dock pins | **Keep**: first row when empty |
| Hidden apps | `hiddenApps`, right-click → Hide App | **Keep**: same list, Ctrl+H |
| Per-app edits: name, icon, description, env vars, extra args | `appOverrides`, Edit App | **Keep**: same data, our sheet, Ctrl+E |
| App actions (New Window…) | `searchAppActions` | **Improve**: listed in the preview pane, searchable |
| Launch on dGPU | action panel | **Keep** |
| Pin / unpin to dock | context menu | **Keep**, Ctrl+P |
| Uninstall a Flatpak | context menu | **Keep**, asks first |
| Enter launches or focuses | `launcherEnterAction`; Ctrl+Enter new instance | **Keep**: DMS's key |
| Launch prefix | `launchPrefix` | **Keep**: DMS's key |
| Source badges (Flatpak…) | `dankLauncherV2ShowSourceBadges` | **Keep** |
| Query history, remember query and mode | `launcherHistoryEnabled`, `rememberLastQuery`, `rememberLastMode` | **Keep**: DMS's keys |
| Modes All / Apps / Files / Plugins | Ctrl+1–4, Ctrl+Tab (`launcherKeybinds`) | **Improve**: one chip per part |
| Web apps | DMS shows them; oniWebApps labels them | **Improve**: Web apps chip, grouped by profile |
| Files and folders | `DSearchService` (dsearch), type/ext/folder/sort filters, `…IncludeFilesInAll`, `…IncludeFoldersInAll` | **Keep** + trigger `/`; a query starting with `/` or `~` searches paths |
| Settings search | `?` (`dms_settings_search`) | **Keep**: DMS's trigger setting |
| Clipboard history | `cb`; Shift+Enter pastes | **Improve**: image and text preview in the pane |
| Power | `pw`; runs at once | **Improve**: asks once for log out, restart, shut down (decision 7) |
| VPN | no trigger, shows in All | **Keep** |
| QR code | `qrg` → DMS's QR window | **Keep**: opens DMS's QR window |
| DMS tools as apps (Settings, Notepad, System Monitor, Color Picker) | `builtInPlugins` | **Keep** |
| DMS launcher plugins | trigger per plugin, `launcherPluginVisibility`, `launcherPluginOrder`, Browse section | **Keep**: same triggers, visibility and order |
| Emoji | oniEmoji `:` | **Keep**: the plugin, unchanged |
| Context menu, action panel | Menu/F10, Tab | **Improve**: preview pane; menu stays |
| Vim-style keys | Ctrl+J/K/H/L/N/P | **Keep** |
| Look options | `launcherStyle` (full / spotlight / island), size, border, footer, overlay layer, darken background, unload on close | **Drop** the three styles and border: one look, with Size, Key hints, Preview pane, Unload on close |
| dmenu mode (`dms dmenu`) | socket protocol | **Drop**: scripts keep calling DMS's |
| Niri overview launcher | `niriOverview*` | **Drop**: Niri only |
| Calculator | none | **New**: `=` or plain math in All. Enter copies |
| Unit conversion | none | **New**: length, mass, temperature, data, area, volume, speed, time. Offline |
| Run a command | none (Super+R opens the launcher) | **New**: `>`; Enter runs it, Ctrl+Enter runs it in the terminal; history kept locally |
| Web search | none | **New**: `!`, plus a last row "Search the web for…". Off by default |

## Settings

DMS Settings → Plugins → Launcher. Where DMS already has a key, the page edits DMS's
key (memory: settings through DMS), so both launchers agree.

- **Top switch: "Open with Super, Super+Space and the dock".** Off = our IPC target
  answers "off" and the script opens DMS's launcher. Next to it, "Hand the keys back
  to DMS" turns DMS's dock button back on (a click, so it may write DMS's setting).
- **Parts.** Per part: on/off, trigger, "In All".
  - Ours (plugin data): Web apps, Run a command `>`, Calculator `=`, Unit conversion,
    Files `/`, Web search `!` + engine.
  - DMS's (DMS keys): Apps, Settings search `?`, Clipboard `cb`, Power `pw`, QR `qrg`,
    VPN (`builtInPluginSettings.<id>.enabled/trigger`), and every launcher plugin's
    trigger and visibility (`launcherPluginVisibility`, the plugin's own trigger).
- **Look.** Size (Compact / Comfortable / Large), Apps view (Grid / List), Columns,
  Preview pane, Key hints, Category chips, Animations (Off / Gentle / Lively).
- **Behavior.** Enter on a running app (DMS's `launcherEnterAction`), Remember what I
  open (DMS's `launcherHistoryEnabled`), Calculator history, Web search engine, Unload
  on close. Keys link to DMS Settings → Keybinds.
- Defaults are seeded once into `/etc/skel/.config/dms/plugin_settings.json` (the
  plugin on, Web search off). New defaults go in docs/FEATURES.md → "Your settings are yours".

## Privacy

- **Web search** sends the typed text to a search engine. Off by default, PRIVACY tag on
  its row, listed in `ujust privacy`. When on, it sends only on Enter. No suggestions
  as you type.
- **Calculator, unit conversion, files, clipboard, history** stay on this computer. No
  currency rates (they would need the network; decision 6).
- **Web-app icons** come from the browser picker's local cache. Nothing is downloaded.

## Migration

- **oniWebApps stays as it is.** It keeps writing labels ("Gmail · Work") through DMS's
  `SessionData`, so the dock, DMS's launcher and ours all show the same names. Our
  launcher reads `browser-picker --web-apps-json` too, only to group by profile and draw
  the profile chips. One parser, one owner of names (decision 5).
- **oniEmoji is unchanged.** It runs inside our launcher through `PluginService`.
  `Super+.` changes from `spotlight toggleQuery ':'` to `oni-launcher toggle ':'`.
- **DMS's launcher stays installed** and keeps its settings. It is what you get when
  our plugin is off, and what `dms dmenu` uses.
- **Seeded files** that change: `binds.lua` (5 lines), `settings.json` (dock widgets),
  `plugin_settings.json` (`oniLauncher` on), `gestures.lua` (pinch in). Existing
  accounts: `ujust launcher oni` (decision 3).
- **Docs in the same change:** MAINTAINING.md (Our plugins row + a Launcher section
  with the DMS checks), FEATURES.md, README (What you get, Credits if anything is
  vendored), the guide's keys page, `build.sh` checks (plugin files exist, the seeded
  binds call `oni-launcher`, `dockLauncher` disabled in skel).

## Build plan (after the decisions)

1. `oniLauncher` skeleton: daemon with IPC, `DmsBridge.qml`, the window, the dock
   widget. Apps grid and search with DMS's data.
2. Preview pane and actions (launch, focus, new window, dGPU, pin, hide, edit, uninstall).
3. Parts: files, settings, clipboard, power, VPN, QR, DMS launcher plugins.
4. New parts: calculator and units, run a command, web search.
5. Settings page, seeded defaults, `oni-launcher` script, binds, dock, `ujust launcher`.
6. Docs and build checks. A VM pass (Pilot) when the build slot is free.

## Risks

- **DMS internals change.** The plugin API is "experimental" and `qs.Services` is not a
  contract. Mitigations: all DMS calls in `DmsBridge.qml`; the script falls back to
  DMS's launcher when ours doesn't answer; the `oni-update-dms` skill gets a launcher
  checklist (the services and functions we call, the dock widget contract, the
  `builtInPluginSettings` ids).
- **`dms ipc call` with a missing target.** The fallback needs a non-zero exit. To check
  in the VM; if it exits 0, the script asks `dms ipc call oniLauncher status` first.
- **Keyboard focus.** The window needs exclusive keyboard focus on a layer surface, and
  Super-tap opens on key release. Same as DMS's today; to check with Hyprland 0.57.
- **Blur.** Our layer needs DMS's blur. The namespace starts with `dms` so DMS's layer
  rules apply; else one rule in our `rules.lua`.
- **Two launchers in memory.** DMS's loads only when opened, so it costs nothing while
  ours is on. Ours loads on first open; "Unload on close" frees it.
- **Speed.** Files, clipboard and plugins answer later than apps. Results arrive in two
  phases like DMS's, apps first, so typing never waits.
- **Existing installs** keep DMS's launcher on the keys until `ujust launcher oni`.
- **Translations.** Done in the fix round (2026-12-01): every string in all 22 of
  DMS's languages, right-to-left mirrored (see below).

## Decisions for the owner

Each has options; ★ marks my pick.

1. **Plugin or standalone?**
   ★ A. DMS plugin (reuses DMS's data and plugins, no new process).
   B. Standalone Quickshell app (isolated, but re-implements a lot and can't run DMS launcher plugins).
2. **Dock's Applications button**
   ★ A. Our dock widget in place of DMS's (DMS's slot turned off in the seeded dock).
   B. A pinned "Applications" app entry that runs `oni-launcher` (shows like an app, no tint).
   C. Leave DMS's button (it keeps opening DMS's launcher).
3. **Accounts that already exist**
   ★ A. New accounts get it; existing ones run `ujust launcher oni` (or flip the plugin on).
   B. New accounts only, no ujust command.
4. **Super+V**
   ★ A. Stays DMS's clipboard manager. The launcher's `cb` part is for quick search and paste.
   B. Opens our launcher in Clipboard mode.
5. **oniWebApps**
   ★ A. Keep it as the owner of web-app names; the launcher only adds profile grouping.
   B. Fold it into the launcher (names then show only in our launcher, not the dock or DMS's).
6. **Calculator engine**
   ★ A. Our own offline parser and unit table. No currency.
   B. Add `qalculate` (libqalculate, more math and units). Currency rates would need the network and a PRIVACY tag.
7. **Power actions**
   ★ A. Ask once (Enter again) for log out, restart and shut down. Lock and suspend run at once.
   B. Run at once, like DMS.
8. **Web search engine, when someone turns it on**
   ★ A. DuckDuckGo. B. Startpage. C. Google. D. Ask on first use.

## Fix round (ONI-174, ONI-175, 2026-12-01)

From the owner's VM test on 2026-11-30.

- **Chips fit, with More.** The row shows the chips that fit whole. The rest go in a last
  **More ▾** chip with a short list. When the active chip is in that list, More shows
  its name. The mouse wheel over the row steps to the next or previous chip. Ctrl+Tab and
  Ctrl+1–9 keep working, in the shown order.
- **Pick your chips.** DMS Settings → Plugins → Launcher lists every chip with a switch
  and up and down arrows. "All" always stays first. Saved by key, so a language change
  keeps the order.
- **Icons.** Phosphor duotone icons in soft circles, like the installer, on the chips,
  the More list, the gear and the settings list (owner's comment). Material icons stand in
  without the font.
- **Settings button.** The gear at the right end of the search pill, or typing
  "launcher settings", opens the launcher's settings page. It replaces the footer text.
- **Glass.** The panel follows DMS's Window opacity (87 % for new accounts), like the
  windows, and DMS's blur when Background blur is on. DMS's settings are only read.
- **Android.** An Android chip appears once an Android app is there. Its section: the
  **Android apps** app, Android's Settings, Waydroid and the app stores on top, then the
  Android apps A–Z. In All and in search, Android apps wear a small Android badge.
- **Every language.** All launcher words are in `oniLauncher/translations/` (22
  languages); words DMS has come from DMS. Arabic, Persian and Hebrew mirror.
