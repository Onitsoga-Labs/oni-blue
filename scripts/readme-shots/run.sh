#!/usr/bin/env bash
# Retake the README pictures in docs/images/showcase from the test VM (never a real machine).
#   scripts/readme-shots/run.sh                  every scene
#   scripts/readme-shots/run.sh launcher lock    only these (names in scenes.sh)
# Uses the running test VM, or boots one headless at SHOTS_RES (default 2560x1600, so
# nothing on this screen changes its size) and stops it again afterwards. Needs a disk
# from scripts/make-disk.sh with the oni/oni test login. Host needs ImageMagick (magick).
set -euo pipefail
cd "$(dirname "$0")/../.."
RES="${SHOTS_RES:-2560x1600}"
S=output/vmshare/shots; DEST=docs/images/showcase
# The test VM answers on its monitor socket (a process search also matched other programs)
vm_up() { local s="${VM_SOCKETS:-output}/monitor.sock"; [ -S "$s" ] && echo "info status" | socat -T2 - "unix-connect:$s" >/dev/null 2>&1; }
command -v magick >/dev/null || { echo "Needs ImageMagick (magick)." >&2; exit 1; }

BOOTED=
# A VM this script started stops again however it ends, also when a step fails
stop_booted() {
    [ -n "$BOOTED" ] || return 0
    scripts/vm-exec.sh "echo oni | sudo -S -p '' systemctl poweroff" 10 >/dev/null 2>&1 || true
    for _ in $(seq 1 60); do vm_up || break; sleep 2; done
    if vm_up; then scripts/vm-stop.sh; else echo "VM stopped."; fi
}
trap stop_booted EXIT
if ! vm_up; then
    echo "Booting the test VM headless at $RES"
    VM_HEADLESS=1 VM_RES="$RES" scripts/run-vm.sh > output/vm-run.log 2>&1 &
    BOOTED=1; sleep 10
fi
scripts/vm-ready.sh

# What the VM needs: the scenes, the stand-in installer backend, the colorful wallpapers,
# and the installer wizard from this checkout (the test disk has no installer).
rm -rf "$S"; mkdir -p "$S/walls" "$S/out"
cp -r scripts/readme-shots/scenes.sh scripts/readme-shots/blender-scene.py scripts/readme-shots/fakebin installer/files/usr/share/oni-blue/installer "$S"/
cp installer/files/usr/share/oni-blue/wallpapers/inspired/*.webp "$S/walls/"   # all: the Wallpapers app shows them

# The installer's wallpaper list and thumbnails are made when its image is built
# (installer/build.sh); without that image the wizard's Wallpapers page is empty.
if podman image exists localhost/oni-blue-installer:dev 2>/dev/null; then
    c=$(podman create localhost/oni-blue-installer:dev true)
    podman cp "$c:/usr/share/oni-blue/wallpapers/index.json" "$S/wallpapers.json" && mkdir -p "$S/wallpapers" \
        && mv "$S/wallpapers.json" "$S/wallpapers/index.json" && podman cp "$c:/usr/share/oni-blue/wallpapers/thumbs" "$S/wallpapers/"
    podman rm -f "$c" >/dev/null
else
    echo "No installer image (scripts/make-iso.sh builds it): the installer's Wallpapers page will be empty."
fi

U="oni-shots-$$"
# The shared folder isn't mounted after a fresh boot: without it the scenes never start
scripts/vm-exec.sh "echo oni | sudo -S -p '' -v && sudo mkdir -p /mnt/oniout && { mountpoint -q /mnt/oniout || sudo mount -t 9p -o trans=virtio,version=9p2000.L,msize=1048576 oniout /mnt/oniout; } && sudo systemd-run --quiet --collect --unit $U bash /mnt/oniout/shots/scenes.sh /mnt/oniout/shots $* && echo STARTED" 20 | grep -q STARTED \
    || { echo "Could not start the scenes in the VM." >&2; exit 1; }
echo "Scenes running in the VM (log: $S/scenes.log)"
end=$(( SECONDS + 3600 ))   # Steam's first start downloads its own update
until grep -q "scenes: done" "$S/scenes.log" 2>/dev/null; do
    [ "$SECONDS" -ge "$end" ] && { echo "Scenes didn't finish in an hour; see $S/scenes.log" >&2; exit 1; }
    sleep 10
done
cat "$S/scenes.log"

mkdir -p "$DEST"
for f in "$S"/out/*.png; do
    magick "$f" -quality 86 "$DEST/$(basename "${f%.png}").webp"   # full size; GitHub scales it down
done
echo "Saved $(ls "$S"/out/*.png | wc -l) pictures to $DEST"
