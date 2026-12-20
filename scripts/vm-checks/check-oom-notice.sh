#!/bin/bash
# Test VM only: the low-memory notice (docs/MAINTAINING.md -> Low memory). Fills RAM from a
# scope named like a DMS launch of the Wallpapers app, lets the kernel close it, and checks
# that the notice named the app. Run as root in the VM while oni is logged in (English).
# Writes check-oom-notice.txt.
O=/mnt/oniout; R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)"); SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni XDG_CURRENT_DESKTOP=Hyprland "$@"; }
exec > $O/check-oom-notice.txt 2>&1
ok() { if [ "$2" = "$3" ]; then echo "PASS $1 ($2)"; else echo "FAIL $1: got '$2', want '$3'"; fi; }
ok "notice service" "$(as systemctl --user is-active oni-oom-notice.service)" "active"
ok "its slice" "$(as systemctl --user show -p Slice --value oni-oom-notice.service)" "session.slice"
as dbus-monitor --session "type='method_call',interface='org.freedesktop.Notifications',member='Notify'" > /tmp/oom-notify.log 2>&1 &
M=$!; sleep 2
# Data zram can't shrink, until the kernel closes it (seconds, with the thrash guard)
as systemd-run --user --scope --quiet --unit=app-dms-com.onitsoga.OniBlue.Wallpapers-oomtest1.scope \
    python3 -c 'import os; a = [os.urandom(64 << 20) for _ in iter(int, 1)]'
echo "INFO hog exit: $? (137 = killed)"
sleep 8; kill $M
grep -q 'string "Wallpapers was closed to free up memory"' /tmp/oom-notify.log && echo "PASS notice names Wallpapers" \
    || { echo "FAIL no notice naming Wallpapers"; grep 'string "' /tmp/oom-notify.log | tail -20; }
grep -q 'string "System Monitor"' /tmp/oom-notify.log && echo "PASS System Monitor button" || echo "FAIL no button"
echo "INFO kernel: $(journalctl -k -b --since -3min | grep -E 'Killed process|invoked oom-killer' | tail -2 | tr '\n' ' ')"
echo "INFO user manager: $(journalctl _UID=1000 -b --since -3min MESSAGE_ID=fe6faa94e7774663a0da52717891d8ef -o cat | tail -3 | tr '\n' ' ')"
echo "INFO desktop alive: dms $(as systemctl --user is-active dms.service), Hyprland $(pgrep -x Hyprland >/dev/null && echo up || echo DOWN)"
