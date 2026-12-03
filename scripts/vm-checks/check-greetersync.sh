#!/bin/bash
# Test VM only (account oni/oni). DMS Settings -> Greeter's per-account Sync works without an
# administrator: the account is in the greeter group (oni-install) and the greeter group can
# write /var/cache/dms-greeter/users (tmpfiles oni-blue-greeter.conf). Before 2026-12-03 DMS
# said "Not linked" and "Profile sync failed". Run by scripts/vm-checks/run.sh greetersync.
O=/mnt/oniout
exec > $O/check-greetersync.txt 2>&1
R=/run/user/1000
as() { sudo -u oni XDG_RUNTIME_DIR=$R DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
systemd-tmpfiles --create /usr/lib/tmpfiles.d/oni-blue-greeter.conf   # what boot does (vm-push has no reboot)
echo "oni: $(id oni)"; ls -ld /var/cache/dms-greeter /var/cache/dms-greeter/users
ok "the account is in the greeter group (oni-install)" "id -nG oni | grep -qw greeter"
ok "the greeter group can write the users folder" "[ \"\$(stat -c '%a %G' /var/cache/dms-greeter/users)\" = '2770 greeter' ]"
# A fresh login has the group; sg gives it here without logging out
as timeout 60 sg greeter -c "dms-greeter sync --profile" 2>&1 | tail -4
ok "Sync (profile) works as the account" "as timeout 60 sg greeter -c 'dms-greeter sync --profile'"
ok "the account's look is linked for the login screen" "[ -d /var/cache/dms-greeter/users/oni ]"
as timeout 30 dms-greeter status 2>&1 | grep -i -E "link|user|oni" | head -5
echo "passed $P, failed $F"
