#!/bin/bash
# Test VM only (account oni/oni). If DMS stops while the screen is locked (a crash), the
# next DMS shows its lock screen again (oni-dms-relock.service, Hyprland's
# allow_session_lock_restore) instead of Hyprland's "lockscreen app died" page, and the
# password typed on a real keyboard (press.py) unlocks it. A DMS restart while unlocked
# locks nothing. Run by scripts/vm-checks/run.sh relock. Writes /mnt/oniout/check-relock.txt,
# relock-*.png.
O=/mnt/oniout
exec > $O/check-relock.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
hypr_locked() { [ "$(as timeout 5 hyprctl -j locked | jq -r .locked)" = true ]; }
dms_locked() { [ "$(as timeout 5 dms ipc call lock isLocked 2>/dev/null)" = true ]; }
dms_up() { as timeout 5 dms ipc call lock isLocked >/dev/null 2>&1; }
# within N CMD...: CMD works within N seconds
within() { local n=$1; shift; for _ in $(seq $((n * 2))); do "$@" && return 0; sleep 0.5; done; return 1; }
shot() { sleep 1; as timeout 30 grim "$O/relock-$1.png"; }

ok "Hyprland lets a new lock screen take over (misc:allow_session_lock_restore)" \
   "as hyprctl getoption misc:allow_session_lock_restore | grep -qx 'bool: true'"
ok "the relock service runs after each DMS start" \
   "test -L /etc/systemd/user/dms.service.wants/oni-dms-relock.service && as systemctl --user show oni-dms-relock.service -p PartOf | grep -q dms.service"

as timeout 10 dms ipc call lock lock >/dev/null
ok "locked" "within 10 dms_locked && hypr_locked"
t=$(date +%s)
as systemctl --user kill -s SIGKILL dms.service   # as in a crash
sleep 3
ok "the lock screen comes back by itself after DMS dies" "within 60 dms_locked"
ok "the screen stayed locked" "hypr_locked"
shot back
echo "      how: $(as journalctl --user -u oni-dms-relock.service --since @$t -o cat -g 'locking again' -q | tail -1 | grep . || echo "DMS locked again by itself")"

python3 $O/press.py o n i enter
ok "the password typed on a keyboard unlocks it" "within 15 eval '! hypr_locked && ! dms_locked'"
shot unlocked

as systemctl --user restart dms.service
sleep 3
ok "DMS is back after a restart while unlocked" "within 60 dms_up"
sleep 5   # the relock service has had its turn
ok "a restart while unlocked locks nothing" "! hypr_locked && ! dms_locked"

# Leave the desktop usable for the next check
hypr_locked && { as timeout 10 dms ipc call lock unlock >/dev/null; sleep 2; }
echo "passed $P, failed $F"
