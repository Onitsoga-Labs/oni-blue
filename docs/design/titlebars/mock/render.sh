#!/usr/bin/env bash
# Render the Title bars tab (docs/design/titlebars/titlebars-*.png) offscreen in the
# image, with DMS's own Theme and widgets and the real hyprbars-toggle from this repo.
# Usage: render.sh [scene…]   Scenes: default hide-undo shared off buttons empty light
# Run on the host (podman). One container for all scenes; the image is only read.
# Offscreen Qt has no PanelWindow (DMS's menus are layer-shell windows), so the tab is
# drawn on X11: a headless mutter in the container provides Xwayland, and Quickshell's
# X11 backend gives PanelWindow. The PNG comes from grabToImage, not from a screenshot.
# Each scene gets a fresh home made from the image's /etc/skel, its own windows
# (scenes/<scene>.json, served by a stand-in hyprctl) and its own saved choices.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../../.." && pwd)"
image="${IMAGE:-localhost/oni-blue-dx:dev}"
scenes=("$@")
[ ${#scenes[@]} -gt 0 ] || scenes=(default hide-undo shared off buttons empty light)

podman run --rm \
    -v "$here:/mock:ro,z" -v "$here/..:/out:z" \
    -v "$repo/system_files/etc/xdg/quickshell/dms-plugins/titleBars:/plugin:ro,z" \
    -v "$repo/system_files/usr/bin/hyprbars-toggle:/work/bin/hyprbars-toggle:ro,z" \
    -v "$repo/system_files/usr/share/oni-blue/hypr/hyprbars-defaults.txt:/work/defaults.txt:ro,z" \
    -v "$repo/system_files/etc/skel/.config/hypr/hyprbars-user.txt:/work/skel-hyprbars-user.txt:ro,z" \
    -e LANG=C.UTF-8 -e LC_ALL=C.UTF-8 -e SCENES="${scenes[*]}" \
    --userns=keep-id "$image" dbus-run-session -- bash /mock/inner.sh 2>&1 | grep -v -E "dbus-daemon|^fuse:"
