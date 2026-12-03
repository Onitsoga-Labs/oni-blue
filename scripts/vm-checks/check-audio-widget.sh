#!/bin/bash
# ONI-210 check: the audio tile in quick settings (oniAudio). Test VM only (account oni/oni).
# Run by scripts/vm-checks/run.sh audio-widget, or as root while oni is on the desktop:
#   sudo bash /mnt/oniout/check-audio-widget.sh
# Writes /mnt/oniout/check-audio-widget.txt and audio-widget-*.png.
#
# Push the plugin first if the image doesn't have it yet:
#   scripts/vm-push.sh system_files/etc/xdg/quickshell/dms-plugins/oniAudio
# It makes two null sinks and two null sources, gives oni the new-account quick settings
# layout, then clicks the real tile through a real pointer (click.py): the header (mute),
# the slider (volume) and the cog menu (default output and input). pactl reads back what
# happened. At the end it puts back oni's controlCenterWidgets (only that key, so other
# changes to settings.json survive), the plugin's on/off, the default devices and their
# volume, and unloads the test devices.
#
# Where to click: the tile's place inside quick settings and the menu rows are offsets in
# pixels, measured on the test VM (scale 1, DMS's default density). If DMS changes its
# quick settings metrics, take audio-widget-1-open.png and audio-widget-4-menu.png and
# measure again.
O=/mnt/oniout
exec > $O/check-audio-widget.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)"); H=/var/home/oni
SIG=$(ls $R/hypr/ 2>/dev/null | head -1)
ST=$H/.config/dms/settings.json
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG \
  XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H \
  PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
ipc() { as timeout 10 dms ipc call "$@" 2>&1; }
shot() { sleep "${2:-1.2}"; as timeout 20 grim $O/audio-widget-$1.png && echo "  screenshot audio-widget-$1.png"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
# Logical size: click.py maps a point onto the whole screen, so logical points work at any scale
read -r SW SH < <(as hyprctl monitors -j | jq -r '.[0] | "\(.width / .scale | floor) \(.height / .scale | floor)"')
click() { python3 $O/click.py "$1" "$2" "$SW" "$SH"; sleep 1.2; }
layer() { as hyprctl layers -j | jq -r --arg n "$1" '[.[] | .levels[] | .[] | select(.namespace == $n)][0] // empty | "\(.x) \(.y) \(.w) \(.h)"'; }
vol() { as pactl get-sink-volume "$1" | grep -o '[0-9]*%' | head -1 | tr -d %; }
muted() { as pactl get-sink-mute "$1" | grep -q yes; }
near() { local v; v=$(vol "$1"); [ -n "$v" ] && [ "$v" -ge $(($2 - 8)) ] && [ "$v" -le $(($2 + 8)) ]; }
dsink() { as pactl get-default-sink; }
dsource() { as pactl get-default-source; }

echo "== $(date -Is) ONI-210 audio tile"
rpm -q dms quickshell
ok "DMS unchanged (no S, 5 or M in rpm -V)" "! rpm -V dms quickshell | grep -qE '^(S|.{2}5|.M)'"
ok "plugin in the image (or pushed)" "test -f /etc/xdg/quickshell/dms-plugins/oniAudio/AudioWidget.qml"
ok "skel: plugin on" "jq -e '.oniAudio.enabled == true' /etc/skel/.config/dms/plugin_settings.json"
ok "skel: audio tile 4x2, brightness after it, DMS's audio widgets gone" \
  "jq -e '.controlCenterWidgets as \$w | [\$w[].id] | index(\"brightnessSlider\") == index(\"plugin_oniAudio\") + 1
     and index(\"volumeSlider\") == null and index(\"audioOutput\") == null and index(\"audioInput\") == null
     and (\$w[] | select(.id == \"plugin_oniAudio\") | .w == 4 and .h == 2)' /etc/skel/.config/dms/settings.json"

# What to put back (read before the test devices appear: PipeWire may make them the default)
SINK0=$(dsink); SOURCE0=$(dsource); PLUG0=$(ipc plugins status oniAudio)
CCW0=$(jq -c '.controlCenterWidgets' $ST)
echo "before: sink=$SINK0 source=$SOURCE0 plugin=$PLUG0"

echo; echo "== Test devices"
# Outputs: null sinks. Inputs: a silent GStreamer source each. A null sink made as
# Audio/Source has no ports and stops WirePlumber linking anything; as Audio/Source/Virtual
# Quickshell doesn't see it as audio (ONI-209 found both).
MODS=(); SRCS=()
load() { MODS+=("$(as pactl load-module module-null-sink "$@")"); }
load sink_name=oni_test_out_a sink_properties=device.description=OniTestOutA
load sink_name=oni_test_out_b sink_properties=device.description=OniTestOutB
mic() { as setsid gst-launch-1.0 -q audiotestsrc is-live=true wave=silence ! pipewiresink mode=provide \
  "stream-properties=props,media.class=(string)Audio/Source,node.name=(string)$1,node.description=(string)$2" >/dev/null 2>&1 &
  SRCS+=($!); }
mic oni_test_in_a OniTestInA; mic oni_test_in_b OniTestInB
sleep 2
echo "modules: ${MODS[*]}, sources: ${SRCS[*]}"
as pactl list short sinks; as pactl list short sources | grep -v '\.monitor'
ok "two test outputs" "as pactl list short sinks | grep -q oni_test_out_b"
ok "two test inputs" "as pactl list short sources | grep -v monitor | grep -q oni_test_in_b"

cleanup() {
  ipc control-center hide >/dev/null
  jq --argjson w "$CCW0" '.controlCenterWidgets = $w' $ST > $ST.new && cat $ST.new > $ST; rm -f $ST.new
  [ "$PLUG0" = loaded ] || ipc plugins disable oniAudio >/dev/null
  [ -n "$SINK0" ] && as pactl set-default-sink "$SINK0"
  case "$SOURCE0" in ""|@*) ;; *) as pactl set-default-source "$SOURCE0" ;; esac   # @DEFAULT_SOURCE@: there was none
  for m in "${MODS[@]}"; do [ -n "$m" ] && as pactl unload-module "$m"; done
  for p in "${SRCS[@]}"; do pkill -P "$p" 2>/dev/null; kill "$p" 2>/dev/null; done
  pkill -u oni -f 'node.name=\(string\)oni_test_in_' 2>/dev/null
  echo "put back: controlCenterWidgets, plugin $PLUG0, sink $SINK0, source $SOURCE0, test devices unloaded"
}
trap cleanup EXIT

echo; echo "== New-account quick settings on oni"
ipc plugins enable oniAudio
jq --slurpfile s /etc/skel/.config/dms/settings.json '.controlCenterWidgets = $s[0].controlCenterWidgets' $ST > $ST.new && cat $ST.new > $ST; rm -f $ST.new
sleep 2
jq -c '[.controlCenterWidgets[].id]' $ST
ok "plugin loaded" "ipc plugins status oniAudio | grep -qx loaded"

as pactl set-default-sink oni_test_out_a; as pactl set-default-source oni_test_in_a
as pactl set-sink-volume oni_test_out_a 50%; as pactl set-sink-mute oni_test_out_a 0
T0=$(date '+%Y-%m-%d %H:%M:%S')
ipc control-center hide >/dev/null; sleep 0.5
ipc control-center open >/dev/null
sleep 1.5
echo "quick settings layer: $(layer dms:control-center), screen ${SW}x$SH (logical)"
shot 1-open
ok "quick settings open" "[ \"\$(ipc control-center status)\" = visible ]"

# Quick settings opens at the top right (its layer covers the whole screen). The tile sits
# under the user row, in the left half of the panel. Measured on the test VM, 2026-12-03:
# x from the screen's right edge, y from its top (see the top of this file).
HX=$((SW - 460)); HY=155                 # the output's name in the header
SL=$((SW - 574)); SR=$((SW - 375)); SY=226   # the slider's track, ends included
GX=$((SW - 343)); GY=226                 # the cog
MENU_ROW_DX=70; MENU_TOP_DY=31; MENU_ROW_H=42   # menu rows: left of the cog, below it

echo; echo "== Mute: click the header"
click $HX $HY; shot 2-muted 0.3
ok "header click mutes" "muted oni_test_out_a"
click $HX $HY
ok "second click unmutes" "! muted oni_test_out_a"

echo; echo "== Volume: click the slider"
click $((SL + (SR - SL) * 80 / 100)) $SY
echo "  volume now $(vol oni_test_out_a)%"
ok "slider at 80% sets about 80%" "near oni_test_out_a 80"
click $((SL + (SR - SL) * 25 / 100)) $SY; shot 3-volume 0.3
echo "  volume now $(vol oni_test_out_a)%"
ok "slider at 25% sets about 25%" "near oni_test_out_a 25"
as pactl set-sink-mute oni_test_out_a 1; sleep 0.5
click $((SL + (SR - SL) * 60 / 100)) $SY
ok "moving the slider unmutes" "! muted oni_test_out_a"

echo; echo "== Devices: the cog menu"
# The menu lists outputs, then inputs, each under a header row, in PipeWire's order.
outs=$(as pactl -f json list sinks | jq -r '.[].name')
ins=$(as pactl -f json list sources | jq -r '.[] | select(.name | endswith(".monitor") | not) | .name')
echo "outputs: $(echo $outs)"; echo "inputs: $(echo $ins)"
row_of() { # row_of NAME: the menu row (0 = "Output" header) that lists NAME
  local i=1 n; for n in $outs; do [ "$n" = "$1" ] && { echo $i; return; }; i=$((i + 1)); done
  i=$((i + 1)); for n in $ins; do [ "$n" = "$1" ] && { echo $i; return; }; i=$((i + 1)); done; }
pick() { # pick NAME: open the menu with the cog and click NAME's row
  click $GX $GY
  local m; m=$(layer dms:control-center-menu)
  [ -n "$m" ] || { echo "  no menu after the cog click"; return 1; }
  [ "${2:-}" ] && shot "$2" 0.2
  local r; r=$(row_of "$1")
  click $((GX - MENU_ROW_DX)) $((GY + MENU_TOP_DY + MENU_ROW_H * r + MENU_ROW_H / 2))
}
pick oni_test_out_b 4-menu
ok "menu sets the default output" "[ \"\$(dsink)\" = oni_test_out_b ]"
ok "quick settings stays open after a pick" "[ -n \"\$(layer dms:control-center)\" ]"
pick oni_test_in_b
ok "menu sets the default input" "[ \"\$(dsink)\" = oni_test_out_b ] && [ \"\$(dsource)\" = oni_test_in_b ]"
pick oni_test_out_a
ok "and back to the first output" "[ \"\$(dsink)\" = oni_test_out_a ]"
shot 5-after 0.5

echo; echo "== DMS log"
as journalctl --user -u dms --since "$T0" --no-pager | grep -iE 'oniAudio|AudioWidget' | tail -20
ok "no QML errors from the plugin" "! as journalctl --user -u dms --since '$T0' --no-pager | grep -iE 'oniAudio|AudioWidget' | grep -qiE 'error|warn|TypeError|ReferenceError'"

echo; echo "RESULT: $P passed, $F failed"
