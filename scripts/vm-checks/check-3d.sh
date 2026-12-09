#!/bin/bash
# Test VM only (account oni/oni). 3D mice (owner, 2026-12-09):
# - spacenavd is installed and doesn't run on a PC without a 3D mouse;
# - another maker's mouse doesn't start it;
# - a SpaceMouse (a fake one, uinput, 3Dconnexion's vendor 256f) starts it through
#   70-oni-blue-spacemouse.rules, and it opens /run/spnav.sock, where Flathub's Blender
#   and FreeCAD look;
# - oni (not root) connects to the socket and gets the mouse's moves, as a 3D app would.
# Run by scripts/vm-checks/run.sh 3d. Writes /mnt/oniout/check-3d.txt.
O=/mnt/oniout
exec > $O/check-3d.txt 2>&1
D=$O/check-3d
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
note() { echo "      $*"; }
node() {   # the event node of the input device named $1
    local n; for n in /sys/class/input/event*; do
        [ "$(cat "$n/device/name" 2>/dev/null)" = "$1" ] && { echo "/dev/input/${n##*/}"; return; }
    done
}

echo "== versions"; rpm -q spacenavd; date
systemctl stop spacenavd.service 2>/dev/null; systemctl reset-failed spacenavd.service 2>/dev/null
ok "spacenavd is installed" "rpm -q spacenavd"
ok "it isn't enabled: it starts only for a 3D mouse" "! systemctl is-enabled -q spacenavd.service"

echo; echo "== Another maker's mouse"
python3 $D/spacemouse.py 046d c077 "Logitech USB Optical Mouse" 4 & m=$!
sleep 2.5
note "udev: $(udevadm info "$(node "Logitech USB Optical Mouse")" 2>/dev/null | grep -E 'SYSTEMD_WANTS|ID_VENDOR_ID' | tr '\n' ' ')"
ok "a plain mouse doesn't start spacenavd" "! systemctl is-active -q spacenavd.service"
wait $m

echo; echo "== A SpaceMouse"
python3 $D/spacemouse.py 256f c635 "3Dconnexion SpaceMouse Compact" 25 & m=$!
for _ in $(seq 1 20); do [ -S /run/spnav.sock ] && break; sleep 0.5; done
dev=$(node "3Dconnexion SpaceMouse Compact")
note "device $dev: $(udevadm info "$dev" 2>/dev/null | grep -E 'SYSTEMD_WANTS|TAGS' | tr '\n' ' ')"
ok "udev asks for spacenavd" "udevadm info \"$dev\" | grep -q 'SYSTEMD_WANTS=.*spacenavd.service'"
ok "plugging it in starts spacenavd" "systemctl is-active -q spacenavd.service"
note "$(ls -l /run/spnav.sock 2>&1)"
ok "spacenavd opens /run/spnav.sock" "[ -S /run/spnav.sock ]"
journalctl -b -u spacenavd.service --no-pager -o cat | tail -12 | sed 's/^/      log: /'
ok "spacenavd took the SpaceMouse" "journalctl -b -u spacenavd.service -o cat | grep -q -i 'SpaceMouse Compact'"
out=$(sudo -u oni python3 $D/client.py 2>&1); rc=$?
note "oni's client: $out"
ok "oni gets the SpaceMouse's moves through the socket" "[ $rc = 0 ]"
wait $m

echo; echo "== Unplugged"
sleep 2
ok "spacenavd keeps running for the next plug-in" "systemctl is-active -q spacenavd.service"
systemctl stop spacenavd.service

echo; echo "RESULT: $P passed, $F failed"
