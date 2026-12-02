#!/usr/bin/env bash
# Render the launcher mockups (docs/design/launcher/*.png) offscreen in the image.
# Usage: render.sh WORKDIR [scene…]
#   WORKDIR holds icons/ (app icons and mark.svg, the white Oni Blue mark from
#   /usr/share/oni-blue/logo/oni-blue-mark-white.svg), wall.png and colors-blue.json /
#   colors-current.json (DMS Theme colors: keys from ~/.cache/dms/dms-colors.json →
#   colors.dark). A missing app icon is drawn as a lettered tile.
# Run on the host (podman). Nothing is built; the image is only read.
# Offscreen Qt has no GPU here (software scene graph), so the mockups use no shader
# effects: the wallpaper blur is a tiny image scaled up, the shadow is stacked rectangles.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$(cd "$1" && pwd)"; shift
out="$here/.."
image="${IMAGE:-localhost/oni-blue-dx:dev}"
scenes=("$@")
[ ${#scenes[@]} -gt 0 ] || scenes=(grid search calc emoji webapps settings grid-current)

color() { grep -o "\"$2\": *\"#[0-9a-fA-F]*\"" "$work/$1" | grep -o '#[0-9a-fA-F]*'; }

for s in "${scenes[@]}"; do
    cfile=colors-blue.json
    [[ $s == *-current ]] && cfile=colors-current.json
    sed "s/#FFFFFF/$(color "$cfile" primary)/g" "$work/icons/mark.svg" > "$work/icons/mark-primary.svg"
    sed "s/#FFFFFF/$(color "$cfile" on_primary_container)/g" "$work/icons/mark.svg" > "$work/icons/mark-onpc.svg"
    podman run --rm \
        -v "$work:/work:ro,z" -v "$here/shell.qml:/qml/shell.qml:ro,z" -v "$out:/out:z" \
        -e QT_QPA_PLATFORM=offscreen -e LANG=C.UTF-8 -e LC_ALL=C.UTF-8 \
        -e MOCK_SCENE="$s" -e MOCK_COLORS="/work/$cfile" -e MOCK_OUT="/out/launcher-$s.png" \
        "$image" sh -c 'magick /work/wall.png -resize 1600x1180^ -gravity center -extent 1600x1180 -blur 0x28 -modulate 88 /tmp/wall-blur.png && mkdir -p /tmp/fonts && cp "/usr/share/quickshell/dms/DCommon/assets/fonts/material-design-icons/variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf" /tmp/fonts/MaterialSymbolsRounded.ttf && timeout 60 qs -p /qml/shell.qml' 2>&1 \
        | grep -E "ERROR|error|ReferenceError|TypeError" || true
    echo "rendered launcher-$s.png"
done
