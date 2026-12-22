---
name: oni-update-hyprbars
description: Update Oni Blue's title bars (hyprbars) after a Hyprland update, or change their patches, buttons or style. Use when the build fails in build-hyprbars.sh, when Hyprland's version changes, or when asked to change title bar buttons, colors or click behavior.
---

# Update the title bars (hyprbars)

**First, check this still applies.** Hyprland and hyprland-plugins change often. Compare
every step with the current `build_files/build-hyprbars.sh`, upstream `hyprbars/barDeco.cpp`
and `docs/MAINTAINING.md` → Title bars. If they disagree, trust the code, then fix this
skill and the doc.

## How it's built

- Everything is pinned in `build_files/hyprland-pins.sh` (owner, 2026-12-02): `HYPR_RPMS`
  (exact `hyprland`, `aquamarine`, `hyprutils`, `hyprlang`, `hyprgraphics`, `hyprcursor`,
  `hyprwire` from COPR nett00n/hyprland; `build-packages.sh` installs them in the image) and
  `HYPR_PLUGINS_TAG` / `HYPR_PLUGINS_COMMIT`.
- `build_files/build-hyprbars.sh` installs the pinned RPMs plus their `-devel`, fetches
  `hyprland-plugins` at the pinned commit (checks `git rev-parse HEAD` and that the tag is
  `v<major>.<minor>.0` of the pinned Hyprland), applies four Python/sed patches, and
  builds `libhyprbars.so`.
- The COPR prunes old builds. A pin it dropped stops the build with
  `FAIL: COPR nett00n/hyprland no longer offers …`: move the pins (Steps).
- Reminder: `.github/workflows/hyprland-pins.yml` checks every Monday and opens (or
  retitles) one issue "Update Hyprland/title bars to …" with the newest versions.
- Each patch starts with `grep -q` guards on the exact upstream lines it changes. A guard
  failing means upstream moved the code: don't loosen the guard, port the patch.
  1. Auto bars: `oniDrawsOwnTitleBar()` sets `m_hidden` per window from xdg-decoration,
     then KDE server-decoration, then X11 `_MOTIF_WM_HINTS` (`oniX11NoFrame`). It never reads
     through a key of `m_decorations` (freed when an app quits: Hyprland crashed, 2026-12-22);
     `scripts/vm-checks/run.sh titlebar-close` checks that.
  2. Button feedback: `m_iOniPressed` + `oniButtonAt()` in `barDeco.hpp/.cpp`. Press
     remembers the button, release acts if still on it. Touch acts at once.
  3. Glyphs: Phosphor-Thin first in the font list, 0.95 of the button, centered on the
     glyph's ink box (`oniInkOffset`, links `pangocairo`).
  4. Bare glyphs: no button shape; three glyph textures per button (`fg_color` at rest,
     `bg_color` on hover, 72% of it while held: `oniTexHover`, `oniTexPress`).
- Style is Lua in `system_files/usr/share/oni-blue/hypr/general.lua` (`_hb_style`, the
  `hl.config` eval line). Colors are read from DMS's `~/.cache/dms/dms-colors.json`
  (bar `surface_container`, glyphs at rest `on_surface`, on hover `error`/`primary`/
  `tertiary`/`secondary` for close/maximize/float/fullscreen), with a WCAG contrast
  check. Glyphs are Phosphor code points: check a new one exists in `Phosphor-Thin`.
- DMS colors are only read. Test the Lua without a VM: copy `dms-colors.json` and
  `colors.lua` into a fake home and run the section in `fedora:45` with `lua`, with a
  stub `hl` that prints `add_button` and the style line.

## Steps

1. New versions (issue, or a pin gone): in `build_files/hyprland-pins.sh` set every
   `HYPR_RPMS` line to the newest version-release (`dnf5 repoquery --latest-limit=1 …`
   in `fedora:45` with the COPR), and the plugins tag `v<major>.<minor>.0` with its
   commit (`git ls-remote --tags https://github.com/hyprwm/hyprland-plugins`, the `^{}`
   line). Move them together.
2. Read the new upstream `barDeco.cpp` / `barDeco.hpp` next to the patch.
3. Port the patch, keeping the guards exact.
4. Compile-test alone (fast, no image build):
   `podman run --rm -v ./build_files:/ctx:ro,z registry.fedoraproject.org/fedora:45 bash /ctx/build-hyprbars.sh`
   (run via `flatpak-spawn --host` from Claude Desktop). Look for `Built target hyprbars`.
5. `scripts/test-titlebars/run.sh` says `failed 0`. Full build, then VM: windows with and without bars, hover, press and hold, drag off to
   cancel, release to act, unfocused glyphs dim, no shapes, hover colors, glyphs centered, colors
   change with the wallpaper and light or dark, DMS → Title bars tab.
   Change the wallpaper or dark/light mode: the dots change color with the borders.
6. Update `docs/FEATURES.md` (Title bars) if the look or behavior changed. Close the
   reminder issue.
