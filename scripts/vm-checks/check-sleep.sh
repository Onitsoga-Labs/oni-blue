#!/bin/bash
# Test VM only (account oni/oni). Sleep and battery (docs/MAINTAINING.md -> Sleep and
# battery): logind's lid and power-key settings, no hibernation, UPower's critical action,
# `ujust sleep-defaults`, and DMS's idle chain on short test times: screens off, then the
# lock, then sleep, waking to the lock screen. Apps that ask to keep the screen on (D-Bus
# ScreenSaver, and the portal that Flatpak apps use) hold it all off. The mouse-wake rule
# runs on the VM's USB tablet with the desktop test lifted. The VM has no lid or battery:
# the plugged-in (ac*) times apply. oni's own settings come back at the end.
# The power button itself is pressed from the host (QEMU's system_powerdown).
# Run by scripts/vm-checks/run.sh sleep. Writes /mnt/oniout/check-sleep.txt and sleep-*.png.
O=/mnt/oniout
exec > $O/check-sleep.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
shot() { sleep "${2:-1}"; as timeout 30 grim $O/sleep-$1.png; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
lp() { busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager "$1" | sed 's/^s "\(.*\)"$/\1/'; }
lc() { busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager "$1" | sed 's/^s "\(.*\)"$/\1/'; }
dget() { as dms ipc call settings get "$1" | tr -d '"'; }
dset() { as dms ipc call settings set "$1" "$2" >/dev/null; }
dpms() { as hyprctl monitors -j | jq -r '[.[].dpmsStatus] | all'; }   # true: screens on
locked() { as dms ipc call lock isLocked 2>/dev/null | grep -qx true; }
sess="$(loginctl show-user oni -p Display --value)"
hint() { loginctl show-session "$sess" -p LockedHint --value; }

echo "== logind and systemd-sleep"
ok "power button sleeps" "[ \"\$(lp HandlePowerKey)\" = suspend ]"
ok "hibernate key sleeps" "[ \"\$(lp HandleHibernateKey)\" = suspend ]"
ok "lid closed on battery sleeps" "[ \"\$(lp HandleLidSwitch)\" = suspend ]"
ok "lid closed plugged in sleeps" "[ \"\$(lp HandleLidSwitchExternalPower)\" = suspend ]"
ok "lid closed when docked keeps running" "[ \"\$(lp HandleLidSwitchDocked)\" = ignore ]"
ok "logind's own idle action is off (DMS does idle)" "[ \"\$(lp IdleAction)\" = ignore ]"
ok "the computer can sleep" "[ \"\$(lc CanSuspend)\" = yes ]"
for v in CanHibernate CanHybridSleep CanSuspendThenHibernate; do
    ok "no hibernation: $v is na" "[ \"\$(lc $v)\" = na ]"
done
ok "UPower powers off at a critical battery" "busctl call org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower GetCriticalAction | grep -qx 's \"PowerOff\"'"
echo "      sleep state: $(cat /sys/power/mem_sleep)   /sys/power/state: $(cat /sys/power/state)"

echo "== ujust sleep-defaults"
keys="acMonitorTimeout acLockTimeout acPostLockMonitorTimeout acSuspendTimeout batteryMonitorTimeout batteryLockTimeout batteryPostLockMonitorTimeout batterySuspendTimeout lockBeforeSuspend batteryNotifyLow batteryAutoPowerSaver acProfileName"
declare -A before
for k in $keys fadeToLockEnabled fadeToDpmsEnabled; do before[$k]="$(dget $k)"; done
echo "      oni had: $(for k in $keys; do printf '%s=%s ' $k "${before[$k]}"; done)"
as ujust sleep-defaults apply > /tmp/sleep-defaults.out 2>&1
ok "ujust sleep-defaults apply runs" "grep -q '^Done' /tmp/sleep-defaults.out"
bad=""
for k in $keys; do
    want="$(jq -r --arg k "$k" '.[$k]' /etc/skel/.config/dms/settings.json)"
    [ "$(dget $k)" = "$want" ] || bad="$bad $k=$(dget $k)(want $want)"
done
ok "every key now matches a new account's ($bad)" "[ -z \"$bad\" ]"
ok "the string key went in without quotes" "grep -q '\"acProfileName\": \"1\"' /var/home/oni/.config/dms/settings.json"
ok "status says nothing differs" "! as ujust sleep-defaults status | grep -q 'Oni Blue:'"
ok "DMS holds the lock-before-sleep inhibitor" "systemd-inhibit --list --no-pager | grep -q 'Lock before suspend'"

echo "== Apps that keep the screen on"
# Short times: screens off after 15 s, lock after 30 s, sleep 15 s after the lock
dset fadeToDpmsEnabled true; dset fadeToLockEnabled true
dset acSuspendTimeout 0; dset acLockTimeout 0; dset acMonitorTimeout 15
python3 $O/press.py shift; sleep 2
ok "screens are on to start" "[ \"\$(dpms)\" = true ]"
cat > /tmp/sleep-hold.py <<'EOF'
import sys, time
from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
if sys.argv[1] == "screensaver":   # what native apps and SDL games do
    bus.call_sync("org.freedesktop.ScreenSaver", "/org/freedesktop/ScreenSaver", "org.freedesktop.ScreenSaver",
                  "Inhibit", GLib.Variant("(ss)", ("check-sleep", "video")), None, 0, -1, None)
else:                              # what Flatpak apps do: the portal (flag 8 = idle)
    bus.call_sync("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.Inhibit",
                  "Inhibit", GLib.Variant("(sua{sv})", ("", 8, {"reason": GLib.Variant("s", "video")})), None, 0, -1, None)
time.sleep(float(sys.argv[2]))
EOF
for how in screensaver portal; do
    as python3 /tmp/sleep-hold.py $how 40 & hold=$!
    sleep 2; dset acMonitorTimeout 30; dset acMonitorTimeout 15   # restart DMS's timer now
    sleep 28
    ok "an app asking through $how keeps the screens on" "[ \"\$(dpms)\" = true ]"
    kill $hold 2>/dev/null; wait $hold 2>/dev/null
    python3 $O/press.py shift; sleep 2
done
ok "with nothing asking, the screens turn off" "sleep 26; [ \"\$(dpms)\" = false ]"
python3 $O/press.py shift; sleep 3
ok "a key turns them back on" "[ \"\$(dpms)\" = true ]"

echo "== Idle: screens off, lock, sleep, wake to the lock screen"
since="$(date '+%Y-%m-%d %H:%M:%S')"
rtcwake -m no -s 120 >/dev/null 2>&1   # the VM wakes itself 2 minutes from now
dset acPostLockMonitorTimeout 15; dset acSuspendTimeout 15; dset acLockTimeout 30; dset acMonitorTimeout 15
t0=$(date +%s)
sleep 24
ok "after 15 s (and the 5 s fade) the screens are off" "[ \"\$(dpms)\" = false ]"
ok "... and not locked yet" "! locked"
sleep 16
ok "after 30 s (and the fade) the screen is locked" "locked"
ok "logind knows (LockedHint)" "[ \"\$(hint)\" = yes ]"
# Sleep comes 15 s after the lock; the RTC wakes the VM. Wait for the resume to be logged.
for _ in $(seq 150); do journalctl -k --since "$since" -q | grep -q 'PM: suspend exit' && break; sleep 1; done
echo "      sleep: $(journalctl -k --since "$since" -q -o short-monotonic | grep -E 'PM: suspend (entry|exit)' | tr '\n' ' ')"
ok "the computer went to sleep by itself" "journalctl -k --since '$since' -q | grep -q 'PM: suspend entry'"
ok "... and woke up" "journalctl -k --since '$since' -q | grep -q 'PM: suspend exit'"
slept=$(journalctl -k --since "$since" -q -o short-unix | grep -m1 'PM: suspend entry' | cut -d. -f1)
echo "      went to sleep $(( ${slept:-0} - t0 )) s after the times were set"
ok "it slept after the lock, not before (DMS counts sleep from the lock)" "[ \$(( ${slept:-0} - t0 )) -ge 45 ]"
sleep 3
ok "it woke to the lock screen" "locked"
shot 1-woke-locked 1
python3 $O/press.py o n i enter; sleep 3
ok "the password opens it" "! locked"

echo "== Mouse wake (desktops only)"
ok "the rule is valid" "udevadm verify --resolve-names=never /usr/lib/udev/rules.d/90-oni-blue-wake.rules"
echo "      this VM's chassis type: $(cat /sys/class/dmi/id/chassis_type)"
ifc=""; for i in /sys/bus/usb/devices/*:*; do
    [ "$(cat $i/bInterfaceClass 2>/dev/null)" = 03 ] && [ "$(cat $i/bInterfaceProtocol 2>/dev/null)" = 02 ] && { ifc=$i; break; }
done
if [ -z "$ifc" ]; then echo "SKIP  no USB mouse interface in this VM"; else
    dev="$(readlink -f $ifc/..)"
    echo disabled > $dev/power/wakeup
    udevadm trigger --action=add --settle "$ifc"
    case "$(cat /sys/class/dmi/id/chassis_type)" in
        3|4|5|6|7|13|15|16|24|35|36) ok "a desktop chassis: the mouse may wake it" "[ \"\$(cat $dev/power/wakeup)\" = enabled ]" ;;
        *) ok "not a desktop chassis: the mouse doesn't wake it" "[ \"\$(cat $dev/power/wakeup)\" = disabled ]" ;;
    esac
    # The same rule without the chassis test, from /run (gone at restart): wake turns on
    mkdir -p /run/udev/rules.d
    sed 's/, ATTR{\[dmi\/id\]chassis_type}=="[^"]*"//' /usr/lib/udev/rules.d/90-oni-blue-wake.rules > /run/udev/rules.d/90-oni-blue-wake.rules
    udevadm control --reload; udevadm trigger --action=add --settle "$ifc"
    ok "on a desktop, a plugged-in mouse gets wake turned on" "[ \"\$(cat $dev/power/wakeup)\" = enabled ]"
    rm -f /run/udev/rules.d/90-oni-blue-wake.rules; udevadm control --reload
    echo disabled > $dev/power/wakeup
fi

# oni's own settings back
for k in $keys fadeToLockEnabled fadeToDpmsEnabled; do dset $k "${before[$k]}"; done
echo "      oni's settings restored"
echo "== $P passed, $F failed"
