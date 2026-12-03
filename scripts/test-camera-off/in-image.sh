#!/bin/bash
# Runs inside the image (scripts/test-camera-off/run.sh). Root, no systemd: daemons by hand.
set -u
export XDG_RUNTIME_DIR=/tmp/rt HOME=/tmp/home; mkdir -p $XDG_RUNTIME_DIR $HOME; chmod 700 $XDG_RUNTIME_DIR
pass=0; fail=0
ck() { if [ "$2" = "$3" ]; then echo "PASS  $1"; pass=$((pass + 1)); else echo "FAIL  $1: got '$2', want '$3'"; fail=$((fail + 1)); fi; }
B=/usr/libexec/oni-blue/camera-black
for f in $B /usr/share/wireplumber/scripts/oni/camera-off.lua /usr/share/wireplumber/wireplumber.conf.d/60-oni-camera-off.conf; do
  [ -e "$f" ] || { echo "FAIL  missing $f"; echo "passed 0, failed 1"; exit 1; }
done
pipewire >/tmp/pw.log 2>&1 & sleep 1
WIREPLUMBER_DEBUG="2,s-oni-camera-off:4" wireplumber >/tmp/wp.log 2>&1 & sleep 2
cam() { gst-launch-1.0 -q videotestsrc is-live=true ! video/x-raw,width=$2,height=$3,framerate=30/1 ! pipewiresink mode=provide \
  stream-properties="props,media.class=(string)Video/Source,node.name=(string)$1,device.api=(string)v4l2,media.role=(string)Camera,priority.session=(int)$4" >/dev/null 2>&1 & }
screen() { gst-launch-1.0 -q videotestsrc is-live=true ! video/x-raw,width=1920,height=1080,framerate=30/1 ! pipewiresink mode=provide \
  stream-properties="props,media.class=(string)Video/Source,node.name=(string)xdph-streaming-test" >/dev/null 2>&1 & }
app() { gst-launch-1.0 -q pipewiresrc client-name=$1 $2 \
  stream-properties="props,media.type=(string)Video,media.category=(string)Capture,media.role=(string)Camera" ! fakesink sync=false >/tmp/$1.log 2>&1 & }
serial() { pw-dump | jq -r --arg n "$1" '.[] | select(.info.props["node.name"]? == $n) | .info.props["object.serial"]'; }
# "<source> <width>x<height>" for an app
of() { pw-dump | jq -r --arg a "$1" '. as $all | .[] | select(.type == "PipeWire:Interface:Node" and .info.props["node.name"] == $a) | .id as $n
  | ([$all[] | select(.type == "PipeWire:Interface:Link" and .info["input-node-id"] == $n) | .info["output-node-id"] as $o
      | ($all[] | select(.id == $o) | .info.props["node.name"])] | unique | join(",")) + " "
  + ((.info.params.Format[0]?.size // {}) | "\(.width)x\(.height)")'; }
alive() { pgrep -f "client-name=$1 " >/dev/null && echo yes || echo no; }

cam cam1 1280 720 1000; cam cam2 640 480 900; screen; sleep 2
app plain ""; app named "target-object=$(serial cam2)"; app viewer "target-object=$(serial xdph-streaming-test)"; sleep 3
ck "start: plain on cam1" "$(of plain)" "cam1 1280x720"
ck "start: named on cam2" "$(of named)" "cam2 640x480"
ck "start: viewer on the screen" "$(of viewer)" "xdph-streaming-test 1920x1080"

# Camera off, as oni-camera-off.service does it
$B & black=$!
$B --ready; ck "black picture ready" "$?" "0"
sleep 2
ck "off: plain sees black" "$(of plain | cut -d' ' -f1)" "oni-camera-off"
ck "off: named sees black" "$(of named | cut -d' ' -f1)" "oni-camera-off"
ck "off: screen share untouched" "$(of viewer | cut -d' ' -f1)" "xdph-streaming-test"
app late ""; sleep 3
ck "off: a new app sees black" "$(of late | cut -d' ' -f1)" "oni-camera-off"
# A USB camera is detached while off, then comes back (still off)
pkill -f "node.name=(string)cam1" ; sleep 2; cam cam1 1280 720 1000; sleep 3
ck "off: camera back, apps still black" "$(of plain | cut -d' ' -f1),$(of late | cut -d' ' -f1)" "oni-camera-off,oni-camera-off"

# Camera on, as the service's stop does it
$B --stop; kill $black; sleep 2
ck "on: plain back on cam1, its size" "$(of plain)" "cam1 1280x720"
ck "on: named back on cam2, its size" "$(of named)" "cam2 640x480"
ck "on: late on a camera" "$(of late | cut -d' ' -f1)" "cam1"
ck "on: screen share untouched" "$(of viewer | cut -d' ' -f1)" "xdph-streaming-test"
ck "no app stopped" "$(alive plain)$(alive named)$(alive viewer)$(alive late)" "yesyesyesyes"
ck "no app error" "$(cat /tmp/plain.log /tmp/named.log /tmp/viewer.log /tmp/late.log | grep -c ERROR)" "0"
ck "WirePlumber hook ran" "$(grep -c 'camera off: .* gets the black picture' /tmp/wp.log | awk '{print ($1 > 0) ? "yes" : "no"}')" "yes"
ck "no WirePlumber script error" "$(grep -ci 'camera-off.lua.*error\|oni/camera-off.lua.*fail' /tmp/wp.log)" "0"
echo "passed $pass, failed $fail"
[ $fail = 0 ]
