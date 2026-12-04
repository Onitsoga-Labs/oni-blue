#!/usr/bin/env bash
# Build hyprgrass (touchscreen gestures) against the exact Hyprland in the image. Runs
# after build-hyprbars.sh in the same throwaway stage, so Hyprland's headers are there.
# A plugin only loads in the Hyprland version it was built for. Only the .so leaves.
set -euo pipefail
source /ctx/hyprland-pins.sh

HYPR_VER="$(rpm -q --qf '%{VERSION}' hyprland)"
[ "$HYPR_VER" = "$HYPRGRASS_FOR" ] || {
  echo "FAIL: Hyprland is $HYPR_VER but the hyprgrass pin is for $HYPRGRASS_FOR. Take the commit for $HYPR_VER from hyprgrass's hyprpm.toml (build_files/hyprland-pins.sh)." >&2; exit 1; }

for i in 1 2 3; do dnf5 -y install meson ninja-build glm-devel lua-devel && break; [ "$i" = 3 ] && exit 1; sleep 60; done

# The pinned commit and its wf-touch submodule. Tries again on a passing GitHub error.
for i in 1 2 3 4; do
  rm -rf /tmp/hg
  git init -q /tmp/hg && git -C /tmp/hg fetch -q --depth 1 https://github.com/horriblename/hyprgrass "$HYPRGRASS_COMMIT" \
    && git -C /tmp/hg checkout -q FETCH_HEAD \
    && git -C /tmp/hg submodule update -q --init --depth 1 && break
  [ "$i" = 4 ] && exit 1
  sleep 5
done
[ "$(git -C /tmp/hg rev-parse HEAD)" = "$HYPRGRASS_COMMIT" ] || {
  echo "FAIL: hyprgrass is not at the pinned commit $HYPRGRASS_COMMIT" >&2; exit 1; }

# Oni Blue patch: emulate_touchpad passed a pinch's movement but not its size (scale) or
# turn, so Hyprland never saw a pinch (scale stayed 1) and pinch gestures did nothing.
EMU=/tmp/hg/src/EmulateTouchpadGesture.hpp
OLD='                .delta   = e.pinch->delta,
            };
            g_pInputManager->onPinchUpdate(pinch);'
grep -qF "$OLD" "$EMU" || { echo "FAIL: hyprgrass changed EmulateTouchpadGesture; port the pinch patch" >&2; exit 1; }
python3 - "$EMU" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
s = s.replace("                .delta   = e.pinch->delta,\n            };\n            g_pInputManager->onPinchUpdate(pinch);",
              "                .delta   = e.pinch->delta,\n                .scale   = e.pinch->scale,\n                .rotation = e.pinch->rotation,\n            };\n            g_pInputManager->onPinchUpdate(pinch);", 1)
open(p, "w").write(s)
PY
grep -q '.scale   = e.pinch->scale,' "$EMU"
echo "hyprgrass: pinch patch applied"

meson setup /tmp/hg/build /tmp/hg -Dbuildtype=release -Dtests=disabled
ninja -C /tmp/hg/build

mkdir -p /out/hyprgrass-licenses
install -m 0755 /tmp/hg/build/src/libhyprgrass.so /out/libhyprgrass.so
cp /tmp/hg/LICENSE /out/hyprgrass-licenses/LICENSE
cp /tmp/hg/LICENSE.aosp /out/hyprgrass-licenses/LICENSE.aosp
cp /tmp/hg/subprojects/wf-touch/LICENSE /out/hyprgrass-licenses/LICENSE.wf-touch
