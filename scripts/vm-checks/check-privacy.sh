#!/bin/bash
# Test VM only (account oni/oni). Card ONI-209, Privacy controls (oniPrivacy) in the bar.
# Run by scripts/vm-checks/run.sh privacy, as root while oni is logged in to the desktop.
# The VM has no camera or microphone, so it makes test ones in PipeWire: a microphone, a
# camera (device.api v4l2, as a USB one shows), an app using each, and a screen share.
# Mutes and unmutes the microphones, turns Camera off and on through the plugin (pkexec and
# polkit as in real use) and checks the app moves to the black picture and back without
# stopping, opens the popout with each in use, and stops the screen share from it.
# oni's bar and plugin are left as they were: only our bar entry is added and taken
# away, and DMS isn't restarted (someone may be changing the bar by hand). Writes /mnt/oniout/check-privacy.txt
# and privacy-*.png.
O=/mnt/oniout
exec > $O/check-privacy.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)")
H=/var/home/oni
HIS=$(ls $R/hypr 2>/dev/null | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$HIS XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
pass=0; fail=0
check() { local what=$1; shift; if "$@" >/dev/null 2>&1; then echo "PASS  $what"; pass=$((pass + 1)); else echo "FAIL  $what"; fail=$((fail + 1)); fi; }
ipc() { as timeout 10 dms ipc call oni-privacy "$@" 2>/dev/null; }
st() { ipc status; }
stq() { st | jq -e "$1"; }
# Wait up to $2 s (default 8) for a status condition
until_st() { for _ in $(seq $(( ${2:-8} * 2 ))); do stq "$1" >/dev/null 2>&1 && return 0; sleep 0.5; done; return 1; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim "$O/privacy-$1.png" && echo "  screenshot privacy-$1.png"; }
# DMS 2.2 draws every popout on one shared layer (dms:popout); its list of open ones names ours
surfaces() { as timeout 10 dms ipc call screenshot getSurfaces 2>/dev/null; }
popout() { ipc open >/dev/null; sleep 1.2; echo "  open: $(surfaces)"; }
closepop() { ipc close >/dev/null; sleep 1; }
nid() { as pw-dump 2>/dev/null | jq -r --arg n "$1" '[.[] | select(.type == "PipeWire:Interface:Node" and .info.props["node.name"] == $n) | .id][0] // empty'; }
# The source node an app's video comes from
src() { as pw-dump 2>/dev/null | jq -r --arg a "$1" '. as $all | [.[] | select(.type == "PipeWire:Interface:Node" and .info.props["node.name"] == $a) | .id][0] as $n
  | [$all[] | select(.type == "PipeWire:Interface:Link" and .info["input-node-id"] == $n) | .info["output-node-id"] as $o
     | ($all[] | select(.id == $o) | .info.props["node.name"])] | unique | join(",")'; }
muted() { as wpctl get-volume "$(nid "$1")" 2>/dev/null | grep -q MUTED; }
bg() { local log=$1; shift; as setsid "$@" > "/tmp/privacy-$log.log" 2>&1 < /dev/null & }
# What the app's video comes from, the hook's last words and the app's log
why() { echo "  plugin sees: $(ipc streams)"; echo "  links: $(as pw-dump 2>/dev/null | jq -c '[.[] | select(.type == "PipeWire:Interface:Link") | [.info["output-node-id"], .info["input-node-id"], .info.state]]') metadata: $(as pw-metadata -n default 0 2>/dev/null | grep -o "key:'[^']*' value:'[^']*'" | tr '\n' ' ')"; echo "  $1 reads from: '$(src "$1")'; $2: $(tail -c 300 /tmp/privacy-$2.log 2>/dev/null | tr '\n' ' ')"
    as journalctl --user -u wireplumber --since "$t0" --no-pager 2>/dev/null | grep -i 'camera' | tail -4 | sed 's/^/  wp: /'; }
unmuted() { ! muted "$1"; }
src_is() { [ "$(src "$1")" = "$2" ]; }
popout_open() { surfaces | jq -e '.[] | select(.name == "dms:plugins:oni-privacy")'; }
popout_shut() { ! popout_open; }
inactive() { ! as systemctl --user -q is-active "$1"; }
gone() { for _ in $(seq 10); do [ -z "$(nid "$1")" ] && return 0; sleep 0.5; done; return 1; }

echo "== versions"
rpm -q dms quickshell pipewire wireplumber 2>&1
date

echo
echo "== 1. In the image"
v=$(rpm -V dms dms-cli dux-qt-runtime quickshell 2>&1); printf '%s\n' "$v" | grep -E '^[^ ]*[S5M]'
check "rpm -V dms dms-cli dux-qt-runtime quickshell: nothing but timestamps" sh -c "! printf '%s\n' \"\$1\" | grep -E '^[^ ]*[S5M]'" _ "$v"
for f in plugin.json PrivacyDaemon.qml PrivacyWidget.qml PrivacySettings.qml; do
    check "plugin file $f" test -f /etc/xdg/quickshell/dms-plugins/oniPrivacy/$f
done
check "skel: in the bar, DMS's privacy indicator off" jq -e '.barConfigs[0].rightWidgets | ([.[] | if type == "object" then .id else . end] | index("oniPrivacy") != null) and ([.[] | objects | select(.id == "privacyIndicator") | .enabled] | all(. == false))' /etc/skel/.config/dms/settings.json
check "skel: plugin on" jq -e '.oniPrivacy.enabled == true' /etc/skel/.config/dms/plugin_settings.json
check "Camera off is off (no state file)" test ! -e /var/lib/oni-blue/camera-off
check "boot service enabled" systemctl is-enabled oni-camera-off-boot.service
check "user path unit enabled for oni" as systemctl --user is-enabled oni-camera-off.path
check "root helper refuses anything but off and on through pkexec" sh -c '! PKEXEC_UID=1000 /usr/libexec/oni-blue/camera status'

echo
echo "== 2. oni's bar gets the plugin (an account from before it)"
# Someone may be changing oni's bar by hand meanwhile: no backup to restore and no DMS
# restart. Add only our entry (and take only it away again), load the plugin through DMS.
S=$H/.config/dms/settings.json
ids() { jq -r '[.barConfigs[0] | .leftWidgets, .centerWidgets, .rightWidgets | .[]? | if type == "object" then .id else . end] | join(" ")' $S; }
had_widget=no; ids | grep -qw oniPrivacy && had_widget=yes
had_plugin=no; jq -e '.oniPrivacy.enabled == true' $H/.config/dms/plugin_settings.json >/dev/null 2>&1 && had_plugin=yes
echo "  before: in the bar $had_widget, plugin on $had_plugin"
[ $had_widget = no ] && as sh -c "jq '.barConfigs[0].rightWidgets += [{\"id\": \"oniPrivacy\", \"enabled\": true}]' $S > $S.oni-new && mv $S.oni-new $S"
t0=$(date '+%Y-%m-%d %H:%M:%S')
echo "  $(as dms ipc call plugins reload oniPrivacy 2>&1)"   # the files just pushed, not old ones
for _ in $(seq 20); do st >/dev/null && break; sleep 1; done
sleep 2
check "plugin answers on IPC (dms ipc call oni-privacy status)" stq '.micsMuted != null'
echo "  status: $(st)"
shot 1-bar 0.5

echo
echo "== 3. Microphones"
# A microphone (GStreamer, as a real one: output ports). A null sink posing as a source has
# none, and WirePlumber then links nothing at all until it's gone.
mic() { bg "$1" gst-launch-1.0 -q audiotestsrc is-live=true wave=silence ! pipewiresink mode=provide \
    stream-properties="props,media.class=(string)Audio/Source,node.name=(string)$1,node.description=(string)Test"; }
mic oni-test-mic
sleep 2
check "test microphone made" test -n "$(nid oni-test-mic)"
bg rec pw-record --target oni-test-mic -P '{ node.name=oni-test-recorder application.name="Test recorder" }' /tmp/privacy-rec.wav
until_st '.hasMic and (.micApps | length) > 0'
check "an app recording is listed" stq '(.micApps | length) > 0'
r=$(ipc mics mute); echo "  mics mute: $r"
sleep 1
check "mute: the test microphone is muted" muted oni-test-mic
check "mute: status says muted" until_st '.micsMuted == true'
mic oni-test-mic2
sleep 2
check "mute: a microphone plugged in while muted is muted too" muted oni-test-mic2
closepop   # left open by hand, or by a run that stopped
check "popout closed to start with" popout_shut
popout; shot 2-mic-muted
check "popout opens (DMS lists it open)" popout_open
closepop
check "popout closes (dms ipc call oni-privacy close)" popout_shut
r=$(ipc mics unmute); echo "  mics unmute: $r"
sleep 1
check "unmute: the test microphone hears again" unmuted oni-test-mic
check "unmute: status says unmuted" until_st '.micsMuted == false'
pkill -u oni -f 'pw-record --target oni-test-mic'

echo
echo "== 4. Camera off and on"
# A camera as a USB one appears in PipeWire, and an app using it (like a browser through the portal)
bg cam gst-launch-1.0 -q videotestsrc is-live=true ! video/x-raw,width=1280,height=720,framerate=30/1 ! pipewiresink mode=provide \
    stream-properties="props,media.class=(string)Video/Source,node.name=(string)oni-test-cam,node.description=(string)Test,device.api=(string)v4l2,media.role=(string)Camera"
sleep 2
bg app gst-launch-1.0 -q pipewiresrc client-name=oni-test-app \
    stream-properties="props,media.type=(string)Video,media.category=(string)Capture,media.role=(string)Camera,application.name=(string)Test-call" ! fakesink sync=false
sleep 3
check "start: the app sees the camera" src_is oni-test-app oni-test-cam
check "start: the app is listed under Camera" until_st '[.cameraApps[] | select(.black | not)] | length > 0'
why oni-test-app app; echo "  status: $(st | jq -c '{hasCamera, cameraApps}')"
popout; shot 3-camera-in-use; closepop
r=$(ipc camera off); echo "  camera off: $r"
check "off: switched (pkexec through polkit, no password)" until_st '.cameraOff == true and .switching == false' 15
check "off: state file written" test -e /var/lib/oni-blue/camera-off
check "off: black picture running" as systemctl --user is-active oni-camera-off.service
sleep 2
check "off: the app sees the black picture" src_is oni-test-app oni-camera-off
check "off: the app kept running" pgrep -u oni -f 'client-name=oni-test-app'
check "off: listed as seeing black" until_st '[.cameraApps[] | select(.black)] | length > 0'
why oni-test-app app
check "off: no switch error" stq '.switchError == ""'
popout; shot 4-camera-off; closepop
r=$(ipc camera on); echo "  camera on: $r"
check "on: switched" until_st '.cameraOff == false and .switching == false' 15
check "on: state file gone" test ! -e /var/lib/oni-blue/camera-off
sleep 2
check "on: black picture stopped" inactive oni-camera-off.service
check "on: the app sees its camera again" src_is oni-test-app oni-test-cam
check "on: the app kept running" pgrep -u oni -f 'client-name=oni-test-app'
why oni-test-app app
pkill -u oni -f 'client-name=oni-test-app'; pkill -u oni -f 'oni-test-cam'

echo
echo "== 5. Screen sharing"
bg screen gst-launch-1.0 -q videotestsrc is-live=true ! video/x-raw,width=1920,height=1080,framerate=30/1 ! pipewiresink mode=provide \
    stream-properties="props,media.class=(string)Video/Source,node.name=(string)xdph-streaming-oni-test"
sleep 2
bg viewer gst-launch-1.0 -q pipewiresrc client-name=oni-test-viewer target-object=xdph-streaming-oni-test \
    stream-properties="props,media.type=(string)Video,media.category=(string)Capture,application.name=(string)Test-meeting" ! fakesink sync=false
sleep 3
check "the share is listed" until_st '(.shares | length) > 0 and .sharing'
why oni-test-viewer viewer; echo "  status: $(st | jq -c '{shares, sharing, cameraApps}')"
check "the share isn't taken for a camera" stq '[.cameraApps[]] | length == 0'
popout; shot 5-sharing; closepop
id=$(st | jq -r '.shares[0].source // empty')
r=$(ipc stopShare "$id"); echo "  stopShare $id: $r"
check "Stop ends the share (its source is gone)" gone xdph-streaming-oni-test
check "no share listed after Stop" until_st '(.shares | length) == 0'
pkill -u oni -f 'oni-test-viewer'; pkill -u oni -f 'xdph-streaming-oni-test'

echo
echo "== 5b. Close app, Flatpak (its child-pid is bwrap as the sandbox's pid 1, which a TERM from outside never reaches)"
fp=$(as flatpak list --app --columns=application 2>/dev/null | head -1)
if [ -n "$fp" ]; then
    running() { as flatpak ps --columns=application 2>/dev/null | grep -x "$fp" >/dev/null; }
    bg flatpak-sleep flatpak run --command=sleep "$fp" 600
    for _ in $(seq 30); do running && break; sleep 0.5; done
    check "a Flatpak app runs ($fp, sleep 600 in its sandbox)" running
    as /usr/libexec/oni-blue/privacy-apps close-app "$fp"
    for _ in $(seq 20); do running || break; sleep 0.5; done
    stopped() { ! running; }
    check "Close app ends it (privacy-apps close-app $fp)" stopped
    running && { echo "  still running: $(as flatpak ps 2>/dev/null)"; as flatpak kill "$fp" 2>/dev/null; }
else
    echo "  SKIP no Flatpak app here"
fi

echo
echo "== 6. DMS log"
log=$(as journalctl --user -u dms --since "$t0" --no-pager 2>/dev/null | grep -i 'oniPrivacy\|Privacy\(Daemon\|Widget\|Settings\)' | grep -iE 'error|warn|TypeError|ReferenceError|not defined|unavailable' \
    | grep -v 'oniPrivacy_state.json failed: File does not exist\|not placed in the graphics scene' | head -20)
echo "$log"
check "no plugin errors or warnings in DMS's log" test -z "$log"

echo
echo "== Put back"
[ -e /var/lib/oni-blue/camera-off ] && ipc camera on >/dev/null && sleep 4
as systemctl --user stop oni-camera-off.service; pkill -u oni -f 'oni-test-|xdph-streaming-oni-test'
[ $had_plugin = no ] && echo "  $(as dms ipc call plugins disable oniPrivacy 2>&1)"
[ $had_widget = no ] && as sh -c "jq '(.barConfigs[0] | .leftWidgets, .centerWidgets, .rightWidgets) |= map(select((if type == \"object\" then .id else . end) != \"oniPrivacy\"))' $S > $S.oni-new && mv $S.oni-new $S"
echo "  after: bar has $(ids)"
rm -f /tmp/privacy-rec.wav /tmp/privacy-*.log
echo "passed $pass, failed $fail"
