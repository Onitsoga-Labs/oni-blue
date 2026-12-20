#!/bin/bash
# ONI-162 check: brightness slider and night light. Test VM only (account oni/oni).
# Run as root, logged in to Hyprland as oni:  sudo bash /mnt/oniout/check-nightlight.sh
# Writes /mnt/oniout/check-nightlight.txt and check-nightlight-*.png.
#
# The oni account was made before this change, so /etc/skel's new defaults never reached
# it. The script copies them in (test account only; backups go to
# /mnt/oniout/check-nightlight-backup/), then runs the installer's night light step
# (night_place from oni-install) for each weather answer and asks DMS what it uses.
# If the image doesn't have the change yet, it takes the files from check-nightlight-files/
# (udev rule on a temporary /usr overlay, gone at reboot).
# Ends in the state a new account gets when setup was offline: time mode, 18:00 to 06:00.
# Put the account back as it was:  sudo bash /mnt/oniout/check-nightlight.sh --restore
O=/mnt/oniout; F=$O/check-nightlight-files; B=$O/check-nightlight-backup
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)"); H=/var/home/oni
ST=$H/.config/dms/settings.json; SE=$H/.local/state/dms/session.json
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W XDG_CURRENT_DESKTOP=Hyprland \
  HYPRLAND_INSTANCE_SIGNATURE=$(ls $R/hypr/ 2>/dev/null | head -1) \
  DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H "$@"; }
ipc() { as timeout 10 dms ipc call "$@" 2>&1; }
put() { # put FILE JQ-ARGS...: rewrite a file of oni's in place, keeping owner and mode
  local f="$1"; shift; jq "$@" "$f" > "$f.new" && cat "$f.new" > "$f"; rm -f "$f.new"; }
restart_dms() { as systemctl --user restart dms.service; sleep 8; }
PASS=0; FAILS=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; PASS=$((PASS+1)); else echo "FAIL  $1"; FAILS=$((FAILS+1)); fi; }

if [ "${1:-}" = --restore ]; then
  [ -f $B/settings.json ] && cat $B/settings.json > $ST && cat $B/session.json > $SE && restart_dms && echo "restored oni's DMS settings"
  exit 0
fi
exec > $O/check-nightlight.txt 2>&1
echo "== $(date -Is) ONI-162 brightness and night light"
echo "time zone: $(readlink /etc/localtime)"
rm -f $O/check-nightlight-*.png

echo; echo "== 1. Image: DMS unmodified, DDC/CI rule, i2c-dev"
rpm -q dms quickshell
rpm -V dms dms-cli dux-qt-runtime quickshell; echo "rpm -V exit $? (only T flags are fine)"
ok "rpm -V dms: no S, 5 or M flag" "! rpm -V dms dms-cli dux-qt-runtime quickshell | grep -qE '^(S|.{2}5|.M)'"
if [ ! -f /usr/lib/udev/rules.d/60-oni-blue-ddc.rules ]; then
  echo "image is older than ONI-162: rule from check-nightlight-files on a /usr overlay"
  bootc usr-overlay 2>/dev/null || rpm-ostree usroverlay 2>/dev/null || true
  install -m 0644 $F/60-oni-blue-ddc.rules /usr/lib/udev/rules.d/ && install -m 0644 $F/oni-blue-i2c-dev.conf /usr/lib/modules-load.d/
  modprobe i2c-dev; udevadm control --reload; udevadm trigger -s i2c-dev; udevadm settle
fi
ok "DDC/CI udev rule present" "test -f /usr/lib/udev/rules.d/60-oni-blue-ddc.rules"
udevadm verify --resolve-names=never /usr/lib/udev/rules.d/60-oni-blue-ddc.rules
ok "i2c-dev loaded" "grep -q '^i2c_dev ' /proc/modules"
echo "I2C buses (a VM often has none; a desktop has one per monitor port):"
for d in /dev/i2c-*; do
  [ -e "$d" ] || { echo "  none"; break; }
  n=${d#/dev/}; p=$(readlink -f /sys/class/i2c-dev/$n/device)
  cls=$(cat "$p/../class" "$p/../../class" 2>/dev/null | head -1)
  echo "  $d $(cat /sys/class/i2c-dev/$n/name 2>/dev/null) class=${cls:-?} tags=$(udevadm info -q property -n $d | sed -n 's/^CURRENT_TAGS=//p') acl=$(getfacl -p $d 2>/dev/null | grep -c '^user:oni:rw')"
done
ok "skel: brightness slider and the sound row in quick settings" "jq -e '[.controlCenterWidgets[].id] | index(\"brightnessSlider\") != null and index(\"plugin_oniAudio\") != null' /etc/skel/.config/dms/settings.json"
ok "skel: night light on, DMS's temperature" "jq -e '.nightModeEnabled and .nightModeAutoEnabled and (has(\"nightModeTemperature\") | not)' /etc/skel/.local/state/dms/session.json"

echo; echo "== 2. oni before (made before ONI-162)"
jq -c '[.controlCenterWidgets[].id]' $ST
jq -c '{nightModeEnabled, nightModeAutoEnabled, nightModeAutoMode, nightModeTemperature, latitude, longitude, nightModeLocationName}' $SE
ipc night status; ipc brightness list; ipc brightness status

echo; echo "== 3. New-account defaults on oni (as /etc/skel has them now)"
mkdir -p $B; [ -f $B/settings.json ] || { cp $ST $B/settings.json; cp $SE $B/session.json; }
SK=/etc/skel/.config/dms/settings.json; SS=/etc/skel/.local/state/dms/session.json
jq -e '[.controlCenterWidgets[].id] | index("brightnessSlider")' $SK >/dev/null 2>&1 || { SK=$F/skel-settings.json; SS=$F/skel-session.json; echo "(skel files from check-nightlight-files)"; }
put $ST --slurpfile s $SK '.controlCenterWidgets = $s[0].controlCenterWidgets'
put $SE --slurpfile s $SS 'del(.nightModeTemperature, .nightModeAutoMode, .latitude, .longitude, .nightModeLocationName, .nightModeUseIPLocation)
  | .nightModeEnabled = $s[0].nightModeEnabled | .nightModeAutoEnabled = $s[0].nightModeAutoEnabled'
restart_dms
ipc brightness list; ipc brightness status
# A VM's virtio-gpu has no gamma table: Hyprland refuses gamma there, so DMS has no software
# dimming to offer (real screens have one). Only a real computer can fail this.
if ipc brightness list | grep -q 'Available devices'; then ok "DMS sees a brightness device" true
elif systemd-detect-virt -q; then echo "INFO  no brightness device: this VM's screen takes no gamma (real screens do)"
else ok "DMS sees a brightness device (software dimming at least; none means a greyed slider)" false; fi
ipc control-center toggle >/dev/null; sleep 2; as timeout 30 grim $O/check-nightlight-1-control-center.png; ipc control-center toggle >/dev/null
ipc night status; ipc night getSchedule
ok "night light on, time mode" "ipc night getSchedule | grep -q 'Mode: time'"
# skel leaves the temperature to DMS (unset in session.json), so ask DMS what it uses
ok "night temperature 4500 K (DMS's default)" "ipc night status | grep -q 'Target night temperature: 4500K'"

echo; echo "== 4. The installer's night light step, each weather answer"
eval "$(sed -n '/^night_place() ($/,/^)$/p' $F/oni-install)"
seedcase() { # weather city -> what oni-install would write, applied to oni, then DMS's view
  local weather="$1" city="$2" place
  put $SE 'del(.nightModeAutoMode, .latitude, .longitude, .nightModeLocationName, .nightModeUseIPLocation)'
  place="$(night_place "$weather" "$city")"
  echo "-- weather=$weather city=$city -> ${place:+location mode}${place:-time mode}"
  if [ -n "$place" ]; then
    put $SE --argjson p "$place" '.nightModeAutoMode = "location" | .nightModeUseIPLocation = false
      | .latitude = $p.lat | .longitude = $p.lon | .nightModeLocationName = $p.name'
  fi
  restart_dms
  jq -c '{nightModeAutoMode, latitude, longitude, nightModeLocationName}' $SE
  ipc night getSchedule
}
seedcase city "Portland"
ok "city online: location mode, Portland's position" "jq -e '.nightModeAutoMode == \"location\" and (.latitude | floor) == 45' $SE && ipc night getSchedule | grep -q 'Mode: location'"
ipc settings openWith display_gamma >/dev/null; sleep 3; as timeout 30 grim $O/check-nightlight-2-gamma-city.png; ipc settings close >/dev/null
seedcase city "Xyzzyqwertyplace"
ok "city not found: time mode" "ipc night getSchedule | grep -q 'Mode: time'"
seedcase location ""
echo "(location: BeaconDB answer depends on the VM's network; time mode if it has none)"
seedcase off ""
ok "weather off: time mode" "ipc night getSchedule | grep -q 'Mode: time'"
ipc settings openWith display_gamma >/dev/null; sleep 3; as timeout 30 grim $O/check-nightlight-3-gamma-time.png; ipc settings close >/dev/null

echo; echo "RESULT: $PASS passed, $FAILS failed"
echo "oni now has new-account defaults, time mode. Put it back: sudo bash $O/check-nightlight.sh --restore"
ls $O/check-nightlight-*.png
