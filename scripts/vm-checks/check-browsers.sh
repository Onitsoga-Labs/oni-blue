#!/bin/bash
# Test VM only (account oni/oni, logged in on the desktop). Run as root:
#   sudo mount -t 9p oniout /mnt/oniout; sudo bash /mnt/oniout/check-browsers.sh
# Checks Chrome from Google's signed RPM (ONI-144, ONI-146): install, start as oni with
# SELinux enforcing, no setuid, no AVC denials, a web app made before an update still
# opens after it, remove keeps ~/.config/google-chrome, the timer is the only new unit.
# Since the review (Sentinel, Mallory): the sandbox keeps only two capabilities and
# writes only /opt, /usr/local/bin and /usr/local/share; only the listed names land in
# /usr/local; the stale-update notification; the old tree is pruned with those caps.
# Writes check-browsers.txt next to itself. Needs internet (about 150 MB from Google).
#
# An image built before these files: they're taken from check-browsers/ next to this
# script, through a temporary /usr overlay (gone at the next restart).
O="$(dirname "$(readlink -f "$0")")"
exec > "$O/check-browsers.txt" 2>&1
set -u
R=/run/user/1000; H=/var/home/oni
W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)" 2>/dev/null)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H "$@"; }
VB=/usr/libexec/oni-blue/vendor-browser
pass=0 fail=0
ok()  { echo "PASS: $*"; pass=$((pass+1)); }
bad() { echo "FAIL: $*"; fail=$((fail+1)); }
check() { local what="$1"; shift; if "$@"; then ok "$what"; else bad "$what"; fi; }
start="$(date +%x) $(date +%T)"   # ausearch wants date and time as two words, the date in this locale's %x
t0=$(date +%s)
echo "== $(date) $(rpm-ostree status --booted 2>/dev/null | sed -n 's/^ *Version: //p' | head -1) $(uname -m)"

if [ ! -x $VB ]; then
    echo "== this image has no vendor-browser: using the copy in $O/check-browsers (temporary /usr overlay)"
    rpm-ostree usroverlay >/dev/null 2>&1 || bootc usr-overlay
    cp -a "$O/check-browsers/usr/." /usr/
    systemd-tmpfiles --create /usr/lib/tmpfiles.d/oni-vendor-browsers.conf
    systemctl daemon-reload
    systemctl enable --now oni-vendor-browsers.timer
    systemctl --global enable oni-vendor-browsers-notice.timer
    as systemctl --user daemon-reload
fi
units_before=$(systemctl list-units --all --plain --no-legend 'oni-*' | awk '{print $1}' | sort)

echo "== SELinux and tools"
check "SELinux enforcing" [ "$(getenforce)" = Enforcing ]
check "timer enabled" systemctl -q is-enabled oni-vendor-browsers.timer
systemctl list-timers --all --no-pager oni-vendor-browsers.timer
check "/usr/local/bin and /usr/local/share made by tmpfiles" test -d /var/usrlocal/bin -a -d /var/usrlocal/share
caps=$(systemctl show -p CapabilityBoundingSet --value oni-vendor-browsers.service)
echo "service capabilities: $caps"
check "service keeps only cap_dac_read_search and cap_sys_ptrace" [ "$(tr ' ' '\n' <<<"$caps" | sort | paste -sd' ')" = "cap_dac_read_search cap_sys_ptrace" ]
systemctl show -p ReadWritePaths,SystemCallFilter oni-vendor-browsers-setup.service | cut -c1-160
check "notice timer enabled for every account" test -L /etc/systemd/user/timers.target.wants/oni-vendor-browsers-notice.timer

echo "== install chrome (ujust install-chrome runs this through pkexec)"
$VB remove chrome >/dev/null 2>&1
time $VB install chrome; rc=$?
check "install exit 0" [ $rc = 0 ]
check "/opt/google/chrome is there" test -x /opt/google/chrome/chrome
check "menu entry in /usr/local/share/applications" test -f /usr/local/share/applications/google-chrome.desktop
check "menu entry starts /usr/local/bin" grep -q '^Exec=/usr/local/bin/google-chrome-stable' /usr/local/share/applications/google-chrome.desktop
check "icon" test -f /usr/local/share/icons/hicolor/128x128/apps/google-chrome.png
bins=$(ls /usr/local/bin | grep -i chrome | paste -sd' ')
check "only the listed commands in /usr/local/bin ($bins)" [ "$bins" = "google-chrome google-chrome-stable" ]
check "only Chrome's menu entries ($(ls /usr/local/share/applications | grep -ci chrome))" [ "$(ls /usr/local/share/applications | grep -i chrome | paste -sd' ')" = "com.google.Chrome.desktop google-chrome.desktop" ]
check "the download is deleted after the install" [ -z "$(ls /var/cache/oni-blue/vendor-browsers/rpms 2>/dev/null)" ]
desktop-file-validate /usr/local/share/applications/google-chrome.desktop && ok "desktop-file-validate" || bad "desktop-file-validate (see above)"
s=$(find /var/opt -xdev -perm /6000 2>/dev/null)
check "no setuid or setgid files under /opt" [ -z "$s" ]
ls -lZ /opt/google/chrome/chrome /opt/google/chrome/chrome-sandbox /opt/google/chrome/libvulkan.so.1 2>&1
n=$(restorecon -Rnv /var/opt/google /var/usrlocal 2>&1 | wc -l)
check "SELinux labels match the policy (restorecon -n: $n changes)" [ "$n" = 0 ]
"$VB" status chrome

echo "== start as oni"
# Headless: the real program, its user-namespace sandbox (no setuid helper), a page
out=$(as timeout 60 /usr/local/bin/google-chrome-stable --headless=new --no-first-run --dump-dom 'data:text/html,<p id=x>oni-ok</p>' 2>/tmp/chrome-err.txt)
grep -q 'oni-ok' <<<"$out" && ok "Chrome runs as oni (headless page rendered)" || { bad "Chrome as oni"; tail -20 /tmp/chrome-err.txt; }
grep -i 'sandbox' /tmp/chrome-err.txt | head -5
if [ -n "$W" ]; then
    as /usr/libexec/oni-blue/launch /usr/local/bin/google-chrome-stable --no-first-run --new-window about:blank
    sleep 12
    pgrep -u oni -f '/opt/google/chrome/chrome' >/dev/null && ok "Chrome window open on the desktop" || bad "Chrome window on the desktop"
    as timeout 30 grim "$O/check-browsers-chrome.png" 2>/dev/null || true
    pkill -u oni -f '/opt/google/chrome/chrome'; sleep 3
fi
check "profile made in ~/.config/google-chrome" test -d $H/.config/google-chrome

echo "== a web app made before an update opens after it"
wrapper=$(readlink -f /usr/local/bin/google-chrome-stable)   # what Chrome writes as CHROME_WRAPPER
echo "CHROME_WRAPPER would be: $wrapper"
mkdir -p $H/.local/share/applications
cat > $H/.local/share/applications/chrome-onitest-Default.desktop <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Oni test web app
Exec=$wrapper --profile-directory=Default --app=data:text/html,oni-webapp
NoDisplay=true
EOF
chown -R oni: $H/.local/share/applications
# Keep a Chrome running through the update (it must keep its old files)
as /usr/local/bin/google-chrome-stable --headless=new --no-first-run --remote-debugging-port=0 about:blank >/dev/null 2>&1 &
sleep 8
ino1=$(stat -c %i /var/opt/google/chrome)
# Pretend the installed copy is older, so update downloads and swaps a new tree
jq '.version = "1.0.0.0"' /var/lib/oni-blue/vendor-browsers/installed/chrome.json > /tmp/c.json && cp /tmp/c.json /var/lib/oni-blue/vendor-browsers/installed/chrome.json
systemctl start oni-vendor-browsers.service      # the timer's own unit and sandbox
systemctl show -p Result,ExecMainStatus oni-vendor-browsers.service
journalctl -b -u oni-vendor-browsers.service --no-pager | tail -12
check "update through the hardened service succeeded" [ "$(systemctl show -p Result --value oni-vendor-browsers.service)" = success ]
check "same path, new tree" [ "$(stat -c %i /var/opt/google/chrome)" != "$ino1" ]
check "running Chrome kept its old files" [ "$(ls /var/opt/.oni-vendor-browsers/old | wc -l)" -ge 1 ]
pgrep -u oni -f 'remote-debugging-port' >/dev/null && ok "Chrome kept running through the update" || bad "Chrome stopped during the update"
ex=$(sed -n 's/^Exec=//p' $H/.local/share/applications/chrome-onitest-Default.desktop | sed 's/ --app=.*//')
out=$(as timeout 60 $ex --headless=new --no-first-run --dump-dom 'data:text/html,<p>webapp-ok</p>' 2>/dev/null)
grep -q webapp-ok <<<"$out" && ok "the web app's saved path starts Chrome after the update" || bad "web app path after the update"
n=$(restorecon -Rnv /var/opt/google 2>&1 | wc -l)
check "labels right after the swap ($n changes)" [ "$n" = 0 ]
pkill -u oni -f '/opt/google/chrome' ; sleep 3
$VB update chrome
check "old tree deleted once Chrome closed (the sandbox can read every process)" [ "$(ls /var/opt/.oni-vendor-browsers/old 2>/dev/null | wc -l)" = 0 ]

echo "== a browser that stops updating is shown (status and a notification)"
S=/var/lib/oni-blue/vendor-browsers/status.json
cp $S /tmp/status.json
jq '.chrome.lastOkTs = (now - 9*86400 | floor)' /tmp/status.json > $S
$VB status chrome
check "status warns after a week without a good check" bash -c "$VB status chrome | grep -q WARNING"
rm -f $H/.local/state/oni-blue/vendor-browsers-notice
as /usr/libexec/oni-blue/vendor-browser-user notice
check "the notice ran once today for oni" [ "$(cat $H/.local/state/oni-blue/vendor-browsers-notice 2>/dev/null)" = "$(date +%F)" ]
[ -n "$W" ] && as timeout 30 grim "$O/check-browsers-notice.png" 2>/dev/null
cp /tmp/status.json $S

echo "== no new running units or processes"
sleep 2
check "no vendor-browser process left" bash -c '! pgrep -f "oni-blue/vendor-browse[r]"'
systemctl list-units --all --plain --no-legend 'oni-vendor*'
check "update service is not running" [ "$(systemctl show -p ActiveState --value oni-vendor-browsers.service)" = inactive ]
new=$(comm -13 <(echo "$units_before") <(systemctl list-units --all --plain --no-legend 'oni-*' | awk '{print $1}' | sort) | grep -v '^oni-vendor-browser-[0-9]*.service$')
echo "new units since the start: ${new:-none}"
check "only the timer runs (no new active unit)" [ -z "$(systemctl list-units --state=active --plain --no-legend 'oni-vendor*' | awk '{print $1}' | grep -vx oni-vendor-browsers.timer)" ]

echo "== AVC denials since the start"
avc=$(ausearch -m AVC,USER_AVC -ts $start 2>/dev/null | grep -v '^----' || true)
[ -z "$avc" ] && avc=$(journalctl -b --since "@$t0" --no-pager 2>/dev/null | grep -i 'avc: *denied' || true)
echo "${avc:-none}"
check "no AVC denials" [ -z "$avc" ]

echo "== remove keeps the profile"
$VB remove chrome
check "/opt/google/chrome gone" test ! -e /opt/google/chrome
check "menu entries gone" test ! -e /usr/local/share/applications/google-chrome.desktop
check "commands gone" test ! -e /usr/local/bin/google-chrome
check "~/.config/google-chrome kept" test -d $H/.config/google-chrome
rm -f $H/.local/share/applications/chrome-onitest-Default.desktop
$VB status chrome

echo "== $pass passed, $fail failed"
