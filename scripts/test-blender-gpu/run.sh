#!/usr/bin/env bash
# Offline test of /usr/libexec/oni-blue/blender-gpu: which card it sets up for, the newest
# blender.org release with a Linux build, a download that doesn't match blender.org's
# checksum is refused, updates never go back a version, and remove leaves your settings.
# blender.org's release folder is made here (file://); toolbox, podman and df are fakes,
# and Blender is a script that names one fake card. Must end with "failed 0".
#   scripts/test-blender-gpu/run.sh [path/to/blender-gpu]   (an older copy, to see it fail)
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
BG="${1:-$repo/system_files/usr/libexec/oni-blue/blender-gpu}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_DATA_HOME="$tmp/home/.local/share" XDG_RUNTIME_DIR="$tmp/run"
export PATH="$tmp/bin:/usr/bin:/bin" LOG="$tmp/calls.log" BOXROOT="$tmp/boxroot" BOXFLAG="$tmp/box"
export ONI_BLENDER_RELEASES="file://$tmp/release" ONI_BLENDER_SYSFS="$tmp/sys" ONI_BLENDER_OS_RELEASE="$tmp/os-release"
ROOT="$XDG_DATA_HOME/oni-blue/blender"
mkdir -p "$HOME" "$tmp/bin" "$tmp/release" "$tmp/sys/class/drm" "$BOXROOT"
pass=0 fail=0
check() { local what="$1"; shift; if "$@"; then echo "  PASS $what"; pass=$((pass+1)); else echo "  FAIL $what"; fail=$((fail+1)); fi; }
is() { [ "$1" = "$2" ]; }
has() { grep -F -- "$1" "$2" >/dev/null; }

# Fakes. toolbox run -c BOX [sudo] CMD: dnf is logged, install and tee write under
# $BOXROOT, anything else runs here (Blender itself).
cat > "$tmp/bin/toolbox" <<'EOF'
#!/bin/bash
echo "toolbox $*" >> "$LOG"
case "$1" in
  create) touch "$BOXFLAG"
          sleep 20 >/dev/null 2>&1 &   # the container, still running: it keeps every open file
          exit 0 ;;
  run) shift 3; [ "$1" = sudo ] && shift
       case "$1" in
         dnf) exit "${FAKE_DNF_RC:-0}" ;;
         install) mkdir -p "$BOXROOT$(dirname "${@: -1}")"; cp "${@: -2:1}" "$BOXROOT${@: -1}" ;;
         tee) mkdir -p "$BOXROOT$(dirname "$2")"; cat > "$BOXROOT$2" ;;
         *) exec "$@" ;;
       esac ;;
esac
EOF
cat > "$tmp/bin/podman" <<'EOF'
#!/bin/bash
echo "podman $*" >> "$LOG"
case "$1 $2" in
  "container exists") [ -e "$BOXFLAG" ] ;;
  "rm -f") rm -f "$BOXFLAG" ;;
esac
EOF
cat > "$tmp/bin/df" <<'EOF'
#!/bin/sh
echo "Filesystem 1G-blocks Used Available Use% Mounted"
echo "fake 100 1 ${FAKE_FREE_GB:-50} 1% /"
EOF
chmod +x "$tmp/bin/"*

# A Blender release VERSION in the release folder; SERIES gets the .sha256 list.
# BAD=1 lists a wrong checksum for it.
release() {
    local ver=$1 series=${1%.*} d="$tmp/release/Blender${1%.*}" b="$tmp/build/blender-$1-linux-x64"
    mkdir -p "$d" "$b"
    printf '#!/bin/sh\necho "Blender %s"\n[ "$1" = -b ] && [ -n "${FAKE_GPU-Fake Radeon 780M}" ] && echo "ONI-GPU ${FAKE_GPU-Fake Radeon 780M}"\nexit 0\n' "$ver" > "$b/blender"
    chmod +x "$b/blender"; echo '<svg/>' > "$b/blender.svg"
    tar -cJf "$d/blender-$ver-linux-x64.tar.xz" -C "$tmp/build" "blender-$ver-linux-x64"
    local sum; sum=$(sha256sum "$d/blender-$ver-linux-x64.tar.xz" | cut -d' ' -f1)
    [ "${BAD:-0}" = 1 ] && sum=$(printf '%064d' 0)
    printf '%s  blender-%s-macos-arm64.dmg\n%s  blender-%s-linux-x64.tar.xz\n' "$(printf '%064d' 1)" "$ver" "$sum" "$ver" > "$d/blender-$ver.sha256"
}
card() { mkdir -p "$tmp/sys/class/drm/$1/device"; echo "$2" > "$tmp/sys/class/drm/$1/device/vendor"; }
run() { bash "$BG" "$@" > "$tmp/out" 2>&1; echo $? > "$tmp/rc"; [ -z "${SHOW:-}" ] || cat "$tmp/out"; }
rc() { cat "$tmp/rc"; }

echo "== Which card it sets up for"
card card0 0x8086; mkdir -p "$tmp/sys/class/drm/card0-DP-1"   # a screen, not a card
card card1 0x1002
echo 'IMAGE_ID=oni-blue-dx' > "$ONI_BLENDER_OS_RELEASE"
release 5.2.4; release 5.3.0; release 5.3.1
mkdir -p "$tmp/release/Blender5.4"; touch "$tmp/release/Blender5.4/blender-5.4.0-windows-x64.zip"   # no Linux build yet
run install
check "AMD and Intel: installs, exit 0" is "$(rc)" 0
check "…AMD's runtime from Fedora" has "dnf -y install --setopt=install_weak_deps=False" "$LOG"
check "…rocm-hip, not Intel's" bash -c 'grep -q "rocm-hip" "$LOG" && ! grep -q "intel-compute-runtime" "$LOG"'
check "…the newest release with a Linux build (5.3.1, not 5.4)" is "$(readlink "$ROOT/current")" 5.3.1
check "…its blender runs" test -x "$ROOT/current/blender"
check "…the entry in the container names it" has "Name=Blender (GPU rendering)" "$BOXROOT/usr/share/applications/blender.desktop"
check "…and starts current, with the 3D mouse socket and OpenGL" has "Exec=env SPNAV_SOCKET=/run/host/run/spnav.sock \"$ROOT/current/blender\" --gpu-backend opengl %f" "$BOXROOT/usr/share/applications/blender.desktop"
check "…its icon too" test -s "$BOXROOT/usr/share/icons/hicolor/scalable/apps/blender.svg"
check "…says which card renders" has "renders with: Fake Radeon 780M." "$tmp/out"
check "…no download left behind" bash -c '! ls -d "$0"/.download.* 2>/dev/null' "$ROOT"

echo "== One run at a time"
check "the container left running holds no lock: the next run goes ahead" bash -c '"$BASH" "$0" update >/dev/null 2>&1' "$BG"
(flock -n "$XDG_RUNTIME_DIR/oni-blender-gpu.lock" sleep 3) & held=$!; sleep 0.5
run update
check "a second run while one is busy: exit 1, says so" bash -c '[ "$(cat "$0")" = 1 ] && grep -q "already being set up" "$1"' "$tmp/rc" "$tmp/out"
run status
check "status still answers meanwhile" bash -c '[ "$(cat "$0")" = 0 ] && grep -q "Blender 5.3.1" "$1"' "$tmp/rc" "$tmp/out"
wait "$held"

echo "== Run again: nothing downloads twice"
before=$(stat -c %Y "$ROOT/5.3.1/blender"); sleep 1; run install
check "exit 0" is "$(rc)" 0
check "says it's already here" has "Blender 5.3.1 is already here." "$tmp/out"
check "the files weren't replaced" is "$(stat -c %Y "$ROOT/5.3.1/blender")" "$before"

echo "== Intel only"
rm -rf "$tmp/sys/class/drm/card1"; : > "$LOG"
FAKE_GPU="" run install
check "Intel: Intel's compute runtime and Level Zero" bash -c 'grep -q "intel-compute-runtime oneapi-level-zero" "$LOG" && ! grep -q rocm-hip "$LOG"'
check "no card Blender can use: says it renders on the processor" has "renders on the processor" "$tmp/out"

echo "== NVIDIA, other PCs"
rm -rf "$tmp/sys/class/drm/card0"; card card0 0x10de; : > "$LOG"
echo 'IMAGE_ID="oni-blue-dx-nvidia"' > "$ONI_BLENDER_OS_RELEASE"
run install
check "NVIDIA image: exit 3" is "$(rc)" 3
check "…points to Blender from Bazaar" has "already renders with your NVIDIA card" "$tmp/out"
check "…and sets nothing up" bash -c '! grep -q "toolbox" "$LOG"'
echo 'IMAGE_ID=oni-blue-dx' > "$ONI_BLENDER_OS_RELEASE"; run install
check "NVIDIA card on the standard image: ujust graphics first" bash -c '[ "$(cat "$0")" = 3 ] && grep -q "ujust graphics" "$1"' "$tmp/rc" "$tmp/out"
rm -rf "$tmp/sys/class/drm/card0"; run install
check "no graphics card: exit 3" is "$(rc)" 3
ONI_BLENDER_ARCH=aarch64 ONI_BLENDER_GPU_VENDOR=amd run install
check "ARM: exit 3 (blender.org builds Linux for x86 only)" is "$(rc)" 3
ONI_BLENDER_GPU_VENDOR=amd FAKE_FREE_GB=6 run install
check "AMD with too little space: refused before anything downloads" bash -c '[ "$(cat "$0")" = 1 ] && grep -q "about 7 GB free" "$1"' "$tmp/rc" "$tmp/out"

echo "== Update"
export ONI_BLENDER_GPU_VENDOR=amd; : > "$LOG"
# Blender open from the launcher (it starts current/blender) while the update lands
(exec -a "$ROOT/current/blender" sleep 30) & open=$!
release 5.3.2; run update
check "a newer release: exit 0" is "$(rc)" 0
check "…current is 5.3.2" is "$(readlink "$ROOT/current")" 5.3.2
check "…5.3.1 stays while Blender is open" test -d "$ROOT/5.3.1"
run remove
check "remove refuses while Blender is open" bash -c '[ "$(cat "$0")" = 1 ] && grep -q "still open" "$1" && [ -d "$2" ]' "$tmp/rc" "$tmp/out" "$ROOT"
kill "$open"; wait "$open" 2>/dev/null
run update
check "…and goes once it's closed" test ! -e "$ROOT/5.3.1"
check "…Fedora's updates for the container" has "dnf -y -q upgrade --refresh" "$LOG"
rm -rf "$tmp/release/Blender5.3/blender-5.3.2-linux-x64.tar.xz"; run update
check "the newest listed is older than what's here: no downgrade" is "$(readlink "$ROOT/current")" 5.3.2
BAD=1 release 5.3.3; run update
check "a download that doesn't match blender.org's checksum: refused" bash -c '[ "$(cat "$0")" = 1 ] && grep -q "match blender.org" "$1"' "$tmp/rc" "$tmp/out"
check "…5.3.2 stays current" is "$(readlink "$ROOT/current")" 5.3.2
check "…nothing of 5.3.3 left" bash -c '! ls -d "$0"/5.3.3 "$0"/.download.* 2>/dev/null' "$ROOT"
mv "$ROOT" "$ROOT.off"; run update
check "not installed: update does nothing" bash -c '[ "$(cat "$0")" = 0 ] && [ ! -e "$1" ]' "$tmp/rc" "$ROOT"
mv "$ROOT.off" "$ROOT"

echo "== Remove"
mkdir -p "$HOME/.config/blender/5.3"; touch "$HOME/.config/blender/5.3/userpref.blend"
run remove
check "exit 0" is "$(rc)" 0
check "the container is removed" bash -c 'grep -q "podman rm -f oni-blender" "$LOG" && [ ! -e "$BOXFLAG" ]'
check "Blender's files are gone" test ! -e "$ROOT"
check "Blender's own settings stay" test -e "$HOME/.config/blender/5.3/userpref.blend"
run status
check "status after remove: not installed" has "Not installed" "$tmp/out"
run bogus
check "wrong use: exit 2" is "$(rc)" 2

echo
echo "passed $pass, failed $fail"
[ "$fail" = 0 ]
