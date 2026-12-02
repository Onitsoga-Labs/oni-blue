#!/usr/bin/env bash
# Render the Presets tab (docs/design/presets/presets-*.png) offscreen in the image, with
# DMS's own Theme and widgets and the real presets helper from this repo (with a stand-in
# dms for its IPC). Same way as docs/design/titlebars/mock: a headless mutter gives
# Xwayland, and the PNG comes from grabToImage.
# Usage: render.sh [scene…]   Scenes: default mac draft mixed de ar
# Run on the host (podman). The image is only read.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../../.." && pwd)"
image="${IMAGE:-localhost/oni-blue-dx:dev}"
scenes=("$@")
[ ${#scenes[@]} -gt 0 ] || scenes=(default mac draft mixed de ar)

podman run --rm --network=none \
    -v "$here:/mock:ro,z" -v "$here/..:/out:z" \
    -v "$repo/system_files/etc/xdg/quickshell/dms-plugins/oniPresets:/etc/xdg/quickshell/dms-plugins/oniPresets:ro,z" \
    -v "$repo/system_files/usr/libexec/oni-blue/presets:/usr/libexec/oni-blue/presets:ro,z" \
    -v "$repo/system_files/usr/share/oni-blue/presets:/usr/share/oni-blue/presets:ro,z" \
    -v "$repo/scripts/test-presets/bin:/work/bin:ro,z" \
    -e LANG=C.UTF-8 -e LC_ALL=C.UTF-8 -e SCENES="${scenes[*]}" \
    "$image" dbus-run-session -- bash /mock/inner.sh 2>&1 | grep -v -E "dbus-daemon|^fuse:"
