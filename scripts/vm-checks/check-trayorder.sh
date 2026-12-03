#!/bin/bash
# Test VM only (account oni/oni). Apps that start at login wait for DMS's tray
# (/usr/lib/systemd/user/app-.service.d/50-oni-after-tray.conf, 2026-12-03). The first run
# adds a probe to oni's autostart; after the next login it says whether the tray watcher was
# up when the probe started. Run by scripts/vm-checks/run.sh trayorder (again after a reboot).
O=/mnt/oniout
exec > $O/check-trayorder.txt 2>&1
R=/run/user/1000
as() { sudo -u oni XDG_RUNTIME_DIR=$R DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
as systemctl --user daemon-reload   # picks up a drop-in vm-push just copied
ok "autostart apps are ordered after DMS" "as systemctl --user show 'app-vboxclient@autostart.service' -p After | grep -qw dms.service"
A=/var/home/oni/.config/autostart/oni-trayorder-probe.desktop
if [ -f $A ]; then
    echo "probe at this login: $(cat $R/oni-trayorder 2>/dev/null || echo 'did not run')"
    ok "at login, the tray was up before the autostart app started" "grep -qx yes $R/oni-trayorder"
fi
{
    as mkdir -p /var/home/oni/.config/autostart
    as tee $A >/dev/null <<'DESK'
[Desktop Entry]
Type=Application
Name=Oni tray order probe (test VM)
Exec=sh -c 'busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1 && echo yes > /run/user/1000/oni-trayorder || echo no > /run/user/1000/oni-trayorder'
NoDisplay=true
DESK
    echo "probe in place: after a reboot, run this check again"
}
echo "passed $P, failed $F"
