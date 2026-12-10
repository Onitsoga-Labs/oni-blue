#!/usr/bin/env bash
# System Packages window: each state loads with no QML error. No VM: a stand-in
# oni-packages (bin/) and offscreen Quickshell. Pictures in $OUT (default: a temp folder)
# to look at. Must end with "failed 0". Run it in the dev image, like
# scripts/test-aitools-app/run.sh (docs/MAINTAINING.md → dnf on ONI BLUE has the podman line).
#   scripts/test-packages-app/run.sh [OUT]
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
app="$repo/system_files/usr/share/oni-blue/packages-app/shell.qml"
out="${1:-$(mktemp -d)}"; mkdir -p "$out"
unset WAYLAND_DISPLAY
export QT_QPA_PLATFORM=offscreen ONI_PKG_CMD="$here/bin/oni-packages" LANG="${LANG:-en_US.UTF-8}"
pass=0 fail=0
shot() {
    local name=$1; shift
    local png="$out/$name.png"; rm -f "$png"
    local log; log="$(env "$@" ONI_PKG_SHOT="$png" timeout 40 qs -n -p "$app" 2>&1)"
    if [ -s "$png" ] && ! grep -qiE "error|unavailable|not a type|undefined" <<<"$log"; then
        echo "  PASS $name"; pass=$((pass+1))
    else
        echo "  FAIL $name"; grep -iE "error|unavailable|undefined" <<<"$log" | head -8; fail=$((fail+1))
    fi
}
shot 1-added       FAKE_STATE=some
shot 2-problems    FAKE_STATE=problems
shot 3-empty       FAKE_STATE=empty
shot 4-activity    FAKE_STATE=some ONI_PKG_VIEW=activity
shot 5-how         FAKE_STATE=some ONI_PKG_VIEW=how
shot 6-german      FAKE_STATE=problems LANG=de_DE.UTF-8 LC_ALL=de_DE.UTF-8
shot 7-arabic      FAKE_STATE=some LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 ONI_PKG_VIEW=activity
echo "Pictures: $out"
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
