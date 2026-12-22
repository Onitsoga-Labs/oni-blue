#!/usr/bin/env bash
# Test VM only. Run every VM check (or the ones named) in the running test VM, with no
# typing, and print one summary. Needs a VM with the serial login (scripts/test-vm.sh or
# make-disk.sh, or a test install through VM_AUTOINSTALL); oni logs in to the desktop by
# itself there. Results and screenshots land in output/vmshare/.
# Boot that VM with VM_RES=2560x1600: the title bars check needs a wide screen.
#   scripts/vm-checks/run.sh                     all checks
#   scripts/vm-checks/run.sh gtk3 wallpapers     only these
# Checks: gtk3 wallpapers titlebars titlebar-close launcher nightlight presets i18n winbuttons fingerprint touchpad tray trayfocus bigpicture greetersync trayorder pickerfocus audio-widget privacy closeback relock sleep (check-<name>.sh here; sleep puts the VM to sleep and wakes it, so it runs last).
# Only by name, because they download apps, need files in output/vmshare, change oni's keyring
# or firewall, or fill the VM's memory: 3d aitools blender dictation electron-keyring firewall
# keyring-apps maker oom-notice passwords round slicers pancake steam workapps.
set -euo pipefail
cd "$(dirname "$0")/../.."
HERE=scripts/vm-checks
ALL=(gtk3 wallpapers titlebars titlebar-close launcher nightlight presets i18n winbuttons fingerprint touchpad tray trayfocus bigpicture greetersync trayorder pickerfocus audio-widget privacy closeback relock sleep)
case "${1:-}" in
    ""|--all) NAMES=("${ALL[@]}") ;;
    -h|--help) sed -n 2,12p "$0"; exit 0 ;;
    *)     NAMES=("$@") ;;
esac
[ -S "${VM_SOCKETS:-output}/serial.sock" ] || { echo "No test VM running (${VM_SOCKETS:-output}/serial.sock missing)." >&2; exit 1; }
scripts/vm-ready.sh || { echo "The VM isn't ready for checks (step above)." >&2; exit 1; }
V=output/vmshare
mkdir -p "$V"
for n in "${NAMES[@]}"; do
    [ -f "$HERE/check-$n.sh" ] || { echo "No check named $n" >&2; exit 1; }
    cp "$HERE/check-$n.sh" "$V/check-$n.sh"
    [ -d "$HERE/check-$n" ] && rm -rf "$V/check-$n" && cp -r "$HERE/check-$n" "$V/"
    rm -f "$V/check-$n.txt"
done
# The night light check runs the installer's night_place, which isn't in the OS image
mkdir -p "$V/check-nightlight-files" && cp installer/files/usr/libexec/oni-blue/oni-install "$V/check-nightlight-files/"
cp "$HERE/in-vm.sh" "$V/vm-checks.sh"
cp "$HERE/rudeclose.py" "$HERE/press.py" "$HERE/click.py" "$HERE/touchpad.py" "$HERE/sni.py" "$HERE/mouse.py" "$V/"
printf '%s\n' "${NAMES[@]}" > "$V/vm-checks-list"
rm -f "$V/vm-checks-summary.txt"
start=$(date +%s)
scripts/vm-exec.sh "echo oni | sudo -S -p '' -v; sudo mkdir -p /mnt/oniout; mountpoint -q /mnt/oniout || sudo mount -t 9p oniout /mnt/oniout; sudo systemd-run --quiet --collect --unit oni-vm-checks-\$\$ bash /mnt/oniout/vm-checks.sh && echo STARTED" 10 | grep -q STARTED \
    || { echo "Couldn't start the checks in the VM (serial login oni / oni?)." >&2; exit 1; }
echo "Checks started in the VM: ${NAMES[*]}"
# Live: a line per finished check, and every minute which one is running and for how long
shown=0; beat=$start; cstart=$start
until grep -qs '^DONE' "$V/vm-checks-summary.txt"; do
    sleep 5
    now=$(date +%s)
    n=$(grep -c . "$V/vm-checks-summary.txt.part" 2>/dev/null || true); n=${n:-0}
    if [ "$n" -gt "$shown" ]; then sed -n "$((shown + 1)),${n}p" "$V/vm-checks-summary.txt.part"; shown=$n; beat=$now; cstart=$now; fi
    if [ $(( now - beat )) -ge 60 ]; then
        echo "  ... ${NAMES[$shown]:-?} still running ($(( now - cstart ))s)"; beat=$now
    fi
    [ $(( now - start )) -gt 5400 ] && { echo "Gave up after 90 minutes." >&2; exit 1; }
done
echo "== VM checks, $(( ($(date +%s) - start) / 60 )) min"
sed '/^DONE$/d' "$V/vm-checks-summary.txt"
! grep -q $'\tfail [1-9]\|timeout\|+rc\|MISSING' "$V/vm-checks-summary.txt"
