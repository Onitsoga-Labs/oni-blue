#!/usr/bin/env bash
# One-command check of the running test VM (start it with scripts/test-vm.sh, log in
# to the Hyprland session as oni, wait a minute, then run this).
#   1. Runs the image's own self-test (/usr/libexec/oni-blue/self-test): PASS/FAIL list.
#   2. Saves screenshots to output/vm-shots/: desktop, launcher, emoji picker, quick
#      settings (system logo). Add --lock to also shoot the lock screen (it locks the
#      VM; unlock with the password oni).
# Test VM only: it uses the throwaway oni/oni login.
set -euo pipefail
cd "$(dirname "$0")/.."
LOCK=0; [ "${1:-}" = "--lock" ] && LOCK=1
[ -S "${VM_SOCKETS:-output}/serial.sock" ] || { echo "No VM running. Start it with scripts/test-vm.sh --boot" >&2; exit 1; }

echo "== Self-test (takes about 30 s)"
OUT="$(scripts/vm-exec.sh 'echo oni | sudo -S -p "" /usr/libexec/oni-blue/self-test oni 2>&1' 30)"
echo "$OUT"
mkdir -p output/vm-shots
echo "$OUT" > output/vm-shots/self-test.txt

echo "== Screenshots"
# The VM sees output/vmshare as a shared folder (see run-vm.sh); screenshots land there.
mkdir -p output/vmshare
rm -f output/vmshare/*.png
SHOT='
R=/run/user/1000; W=$(basename $(ls $R/wayland-? | head -1));
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W "$@"; };
shot() { sleep 1.5; as grim /mnt/oniout/$1.png; };
echo oni | sudo -S -p "" mkdir -p /mnt/oniout;
echo oni | sudo -S -p "" mount -t 9p -o trans=virtio,version=9p2000.L oniout /mnt/oniout 2>/dev/null;
shot 1-desktop;
as dms ipc call spotlight toggle >/dev/null; shot 2-launcher; as dms ipc call spotlight close >/dev/null;
as dms ipc call spotlight toggleQuery ":" >/dev/null; shot 3-emoji; as dms ipc call spotlight close >/dev/null;
as dms ipc call control-center toggle >/dev/null; shot 4-quick-settings; as dms ipc call control-center toggle >/dev/null;'
[ "$LOCK" = 1 ] && SHOT="$SHOT as dms ipc call lock lock >/dev/null; sleep 2; shot 5-lock-screen;"
SHOT="$SHOT ls /mnt/oniout"
scripts/vm-exec.sh "$(tr -d '\n' <<<"$SHOT")" 25 >/dev/null
if ls output/vmshare/*.png >/dev/null 2>&1; then
  mv output/vmshare/*.png output/vm-shots/
  ls -1 output/vm-shots/*.png
else
  echo "No screenshots came back. Is oni logged in to Hyprland? Was the VM started by run-vm.sh (shared folder)?" >&2
fi
grep -q '^RESULT: .* 0 failed' output/vm-shots/self-test.txt
