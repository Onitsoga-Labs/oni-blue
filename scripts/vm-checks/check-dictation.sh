#!/bin/bash
# Test VM only (account oni/oni). Dictation (Voxtype) on our Hyprland and DMS, end to end
# with real speech: whisper.cpp's jfk.wav plays into a virtual microphone while Alt+Space
# goes in through a real (uinput) keyboard. Checks typing into a terminal, a GTK 4 app and
# GNOME Web, a slow Alt release, no notification after each dictation, live typing when
# it's turned on, an account from before tiny.en, the tray, the on-screen waveform, the
# keyboard layout and clipboard after typing, idle CPU and memory, and that the microphone
# is closed while idle.
# Run by scripts/vm-checks/run.sh dictation. Needs in output/vmshare: voxtype.rpm (the
# release RPM pinned in build_files/build-packages.sh), jfk.wav and ggml-base.en.bin
# (the English model accounts got before 2026-12-08). Until the image has
# Voxtype, it installs the RPM into a temporary /usr overlay (gone after a restart), with
# the same --excludepath list as build-packages.sh, and copies a dictation helper placed
# in check-dictation/ over the image's (to test a change without a build).
# Writes /mnt/oniout/check-dictation.txt and dictation-*.png.
O=/mnt/oniout
D=$O/check-dictation
exec > $O/check-dictation.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)")
H=/var/home/oni
SIG=$(ls $R/hypr 2>/dev/null | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
note() { echo "      $*"; }
shot() { as timeout 30 grim "$O/dictation-$1.png" && note "screenshot dictation-$1.png"; }
key() { python3 $O/press.py "$@"; }
focus() { as hyprctl eval "hl.dispatch(hl.dsp.focus({ window = \"$1\" }))" >/dev/null 2>&1; sleep 0.6; }
vstate() { as voxtype status --format json 2>/dev/null | jq -r .class 2>/dev/null; }
wait_idle() { local i; for i in $(seq 1 60); do [ "$(vstate)" = idle ] && return 0; sleep 0.5; done; return 1; }
# Live typing (whisper.streaming) reports "streaming" instead of "recording". The virtual mic gives exact
# digital silence until the speech plays: Voxtype stops such a capture after 5 s
# (audio.dead_input), so the speech must start well before that.
wait_rec() { local i; for i in $(seq 1 20); do case "$(vstate)" in recording|streaming) return 0 ;; esac; sleep 0.25; done; return 1; }
mic_users() { as pactl list source-outputs 2>/dev/null | grep -i -E 'application.name|application.process.binary' | tr -d '\t' | sort -u | tr '\n' ' '; }
cpu_ticks() { local t=0 p; for p in $(pgrep -u oni -f 'voxtype|qs .*voxtype'); do t=$((t + $(awk '{print $14+$15}' /proc/$p/stat 2>/dev/null || echo 0))); done; echo $t; }
EXPECT='ask not what your country can do for you'
norm() { tr '[:upper:]' '[:lower:]' | tr -c 'a-z\n' ' ' | tr -s ' '; }

echo "== versions"; rpm -q hyprland dms quickshell wtype 2>&1; date

echo; echo "== 1. Install (same as the image: release RPM, no CUDA/ROCm/ONNX/AVX-512/Vulkan builds)"
if ! command -v voxtype >/dev/null; then
    ostree admin unlock >/dev/null 2>&1 || rpm-ostree usroverlay >/dev/null 2>&1
    # --excludepath takes whole paths (a folder, or one file), not name prefixes
    X=()
    for p in cuda-12 cuda-13 migraphx voxtype-avx512 voxtype-baseline voxtype-vulkan \
        voxtype-gguf-worker-avx512 voxtype-gguf-worker-vulkan voxtype-gguf-worker-onnx-avx2 \
        voxtype-gguf-worker-onnx-avx512 voxtype-onnx-avx2 voxtype-onnx-avx512 voxtype-onnx-cuda-12 \
        voxtype-onnx-cuda-13 voxtype-onnx-migraphx voxtype-onnx-rocm; do X+=(--excludepath=/usr/lib/voxtype/$p); done
    # The RPM has no signature of its own; the image checks our pinned sha256 instead
    for d in $(rpm -qpl $O/voxtype.rpm | sed -n 's|^\(/usr/share/voxtype/[^/]*-plugin\)\(/.*\)\{0,1\}$|\1|p' | sort -u); do X+=(--excludepath="$d"); done
    rpm -i --nosignature "${X[@]}" $O/voxtype.rpm 2>&1 | tail -3
fi
# The typing hooks, as build-packages.sh sets them (already set: nothing to change)
sed -i -e 's|^# pre_output_command = .*|pre_output_command = "/usr/libexec/oni-blue/dictation typing"|' \
    -e 's|^# post_output_command = .*|post_output_command = "/usr/libexec/oni-blue/dictation typed"|' /etc/voxtype/config.toml
[ -f $D/dictation ] && install -m755 $D/dictation /usr/libexec/oni-blue/dictation
# A general.lua placed in check-dictation/ replaces the image's (the oni-dictation submap)
[ -f $D/general.lua ] && install -m644 $D/general.lua /usr/share/oni-blue/hypr/general.lua && as hyprctl reload >/dev/null
ok "Voxtype's typing hooks point at the helper" "grep -qx 'pre_output_command = \"/usr/libexec/oni-blue/dictation typing\"' /etc/voxtype/config.toml"
ok "voxtype runs" "as voxtype --version"
note "$(as voxtype --version 2>&1 | head -1)"
# ostree sets every file's time to 0 in the image, so T alone is fine. The image hides
# two of its menu entries (NoDisplay=true, build-packages.sh): those differ on purpose.
ok "rpm -V voxtype: no missing or changed files (but its config and the 2 hidden entries)" "! rpm -V voxtype | grep -v -E '^\S+ +c ' | grep -v -E '^\.+T\.* ' | grep -v -E ' /usr/share/applications/voxtype-(configure|meetings)\.desktop$' | grep -q ."
note "installed size of /usr/lib/voxtype: $(du -sh /usr/lib/voxtype | cut -f1)"
as systemctl --user daemon-reload

echo; echo "== 2. Turn on (dictation on: model download, service, Alt+Space)"
as cp $H/.config/hypr/dms/binds.lua /tmp/binds.lua.before 2>/dev/null
t0=$(date +%s); as /usr/libexec/oni-blue/dictation on; rc=$?
note "dictation on: exit $rc, $(( $(date +%s) - t0 )) s"
ok "dictation on succeeds" "[ $rc = 0 ]"
ok "voxtype.service is running" "as systemctl --user -q is-active voxtype.service"
ok "... and starts at login" "as systemctl --user -q is-enabled voxtype.service"
ok "the Alt+Space key was added to this account" "grep -q 'ALT + SPACE' $H/.config/hypr/dms/binds.lua"
ok "Hyprland loads it with no config error" "! as hyprctl configerrors 2>&1 | grep -q -i 'binds.lua'"
ok "the English model is on disk (tiny.en)" "ls $H/.local/share/voxtype/models/ | grep -qx ggml-tiny.en.bin"
ok "... and only that one" "[ \$(ls $H/.local/share/voxtype/models/ | grep -c '^ggml-') = 1 ]"
ok "an English account keeps /etc's settings (no copy of its own)" "[ ! -e $H/.config/voxtype/config.toml ]"
# Off until Voxtype types the last words at stop (build-packages.sh); a VM run with it on
# turned on in Dictation settings adds the live-typing checks below
LIVEON=$(as voxtype config get whisper.streaming 2>/dev/null)
note "live typing (whisper.streaming): $LIVEON"
ok "live typing is off by default" "[ \"$LIVEON\" = false ]"
note "models: $(ls -la $H/.local/share/voxtype/models/ 2>&1 | tail -n +2 | awk '{print $5, $9}' | tr '\n' ' ')"
sleep 5
as journalctl --user -u voxtype.service -b --no-pager -o cat | tail -25 | sed 's/^/      log: /'
note "OSD: $(as voxtype setup osd --status 2>&1 | tr '\n' ' ' | cut -c1-200)"

echo; echo "== 3. Tray"
tray=$(as dms ipc call tray list 2>/dev/null | tr '\n' ' '); note "DMS tray: $tray"
ok "Voxtype's icon is in DMS's tray" "echo \"\$tray\" | grep -qi voxtype"
shot 1-tray

echo; echo "== 4. Idle: microphone, CPU, memory"
note "apps using a microphone while idle: $(mic_users)"
ok "the microphone is closed while dictation is idle" "! mic_users | grep -qi voxtype"
c0=$(cpu_ticks); sleep 30; c1=$(cpu_ticks)
note "idle CPU over 30 s: $(( c1 - c0 )) ticks ($(awk "BEGIN{printf \"%.2f\", ($c1-$c0)/30}")% of one core)"
ok "idle CPU under 1% of one core" "[ $(( c1 - c0 )) -lt 30 ]"
for p in $(pgrep -u oni -f 'voxtype|qs .*voxtype'); do note "process $p: $(ps -o rss=,args= -p $p | awk '{printf "%d MB ", $1/1024; $1=""; print substr($0,1,90)}')"; done

echo; echo "== 5. Virtual microphone (null sink; its monitor is the default source)"
as pactl load-module module-null-sink sink_name=vtmic sink_properties=device.description=vtmic >/dev/null
as pactl set-default-source vtmic.monitor
as pactl set-source-mute vtmic.monitor 0; as pactl set-source-volume vtmic.monitor 100%
# pactl get-default-source prints "@DEFAULT_SOURCE@" on PipeWire 1.6; ask PipeWire itself
ok "default source is the virtual mic" "as pw-metadata 0 default.audio.source | grep -q vtmic"
echo oni-clip-marker | as wl-copy
KM0=$(as hyprctl devices -j | jq -r '[.keyboards[] | select(.main) | .active_keymap] | first')
# Every notification from here on: DMS's notifications IPC has no list, and our seed keeps no history
watch_notes() { as dbus-monitor --session "type='method_call',interface='org.freedesktop.Notifications',member='Notify'" > "$1" 2>&1 & NM=$!; sleep 1; }
notes() { grep -o 'string "[^"]*"' "$1" | head -c "$2" | tr '\n' ' '; }
watch_notes /tmp/dict-notify.log

# One dictation: focus a window, Alt+Space, play the speech, Alt+Space (or hold.py), wait
dictate() {  # $1 window selector, $2 name, $3 stop: key|hold
    focus "$1"
    key alt+space
    wait_rec || note "did not reach recording (state $(vstate))"
    # Mid-speech: Voxtype's state, and whether shortcuts are off (they must not be: the
    # Alt+Space that stops it has to get through while words are typed)
    ( sleep 4; shot "2-recording-$2"; sleep 3; echo "$(cat $R/voxtype/state 2>/dev/null) / submap $(as hyprctl submap)" > /tmp/dict-mid.txt ) & local sp=$! hp=
    as pw-play --target vtmic $O/jfk.wav
    sleep 0.4
    LIVE=$([ -n "${CAP:-}" ] && cat "$CAP" 2>/dev/null)
    local s=$(date +%s%N)
    if [ "$3" = hold ]; then python3 $D/hold.py 6 8 & hp=$!; else key alt+space; fi
    wait_idle || note "still $(vstate) after 30 s"
    wait $sp $hp
    note "stop to idle: $(( ($(date +%s%N) - s) / 1000000 )) ms"
    sleep 1
}

echo; echo "== 6. Typing into a terminal (Ghostty)"
rm -f /tmp/dict-term.txt; touch /tmp/dict-term.txt; chmod 666 /tmp/dict-term.txt
as setsid ghostty --class=org.oniblue.dictterm -e python3 $D/capture.py /tmp/dict-term.txt >/dev/null 2>&1 &
sleep 5
CAP=/tmp/dict-term.txt
dictate class:org.oniblue.dictterm term key
CAP=
got=$(cat /tmp/dict-term.txt); note "typed: $got"
note "typed before the stop key: $LIVE"
note "mid-speech: $(cat /tmp/dict-mid.txt 2>/dev/null)"
ok "the words arrive in Ghostty" "echo \"\$got\" | norm | grep -q \"$EXPECT\""
if [ "$LIVEON" = true ]; then
    ok "words appear while you talk (typed before the stop key)" "echo \"\$LIVE\" | norm | grep -q 'ask not what your country'"
    ok "shortcuts stay on while it types mid-speech (Alt+Space can stop it)" "grep -qx 'streaming / submap default' /tmp/dict-mid.txt"
else
    ok "nothing is typed before the stop key" "[ -z \"\$(echo \"\$LIVE\" | tr -d '[:space:]')\" ]"
    ok "shortcuts stay on while it listens" "grep -qx 'recording / submap default' /tmp/dict-mid.txt"
fi
ok "nothing typed twice" "[ \$(echo \"\$got\" | norm | grep -o 'fellow americans' | wc -l) = 1 ]"
ok "no Enter was pressed after the text" "! grep -q \$'\\r' /tmp/dict-term.txt"
shot 3-terminal

echo; echo "== 7. Typing into a GTK 4 app"
rm -f /tmp/dict-gtk.txt; touch /tmp/dict-gtk.txt; chmod 666 /tmp/dict-gtk.txt
as setsid python3 $D/field.py /tmp/dict-gtk.txt >/dev/null 2>&1 &
sleep 4
dictate class:org.oniblue.dictfield gtk key
got=$(cat /tmp/dict-gtk.txt); note "typed: $got"
ok "the words arrive in a GTK 4 text box" "echo \"\$got\" | norm | grep -q \"$EXPECT\""
# A capital and a full stop (tiny.en and live typing leave out more commas)
ok "punctuation and capitals came through" "echo \"\$got\" | grep -q '^[A-Z].*\\.'"
shot 4-gtk

echo; echo "== 8. Slow release: Alt held 6 s after the stopping Space (all the text types while Alt is down)"
: > /tmp/dict-gtk.txt
focus class:org.oniblue.dictfield; key ctrl+a backspace
dictate class:org.oniblue.dictfield hold hold
got=$(cat /tmp/dict-gtk.txt); note "typed: $got"
ok "the words still arrive whole with Alt held" "echo \"\$got\" | norm | grep -q \"$EXPECT\""
note "windows after: $(as hyprctl clients -j | jq -r '[.[].class] | join(" ")')"
note "active window after: $(as hyprctl activewindow -j | jq -r .class)"
ok "focus stayed in the text box (no Alt shortcut fired)" "[ \"\$(as hyprctl activewindow -j | jq -r .class)\" = org.oniblue.dictfield ]"
ok "shortcuts are back on after typing (submap reset)" "[ \"\$(as hyprctl submap)\" = default ]"
shot 5-hold

echo; echo "== 9. Typing into GNOME Web (a web page's text box)"
as setsid flatpak run org.gnome.Epiphany 'data:text/html,<title>oni-dict-web</title><textarea autofocus style="width:90vw;height:40vh;font-size:28px"></textarea>' >/dev/null 2>&1 &
sleep 10
dictate class:org.gnome.Epiphany web key
shot 6-web
note "GNOME Web: check the screenshot for the sentence"

echo; echo "== 10. After typing"
KM1=$(as hyprctl devices -j | jq -r '[.keyboards[] | select(.main) | .active_keymap] | first')
note "keymap before: $KM0, after: $KM1"
ok "the keyboard layout didn't change" "[ \"$KM0\" = \"$KM1\" ]"
ok "the clipboard wasn't touched" "[ \"\$(as wl-paste -n 2>/dev/null)\" = oni-clip-marker ]"
mon=$(kill -0 $NM 2>/dev/null && echo up); kill $NM 2>/dev/null; sleep 0.5
note "notifications: $(notes /tmp/dict-notify.log 400)"
ok "no notification with the words after each dictation" "[ $mon = up ] && ! norm </tmp/dict-notify.log | grep -q 'ask not what'"
note "apps using a microphone after: $(mic_users)"
ok "the microphone is closed again" "! mic_users | grep -qi voxtype"
note "voxtype processes: $(pgrep -u oni -c -f voxtype)"
ok "one OSD, not one per dictation" "[ \$(pgrep -u oni -c -f 'voxtype-osd|qs .*voxtype') -le 2 ]"
c0=$(cpu_ticks); sleep 20; c1=$(cpu_ticks)
note "idle CPU after dictating, 20 s: $(( c1 - c0 )) ticks"
ok "idle again after dictating (under 1%)" "[ $(( c1 - c0 )) -lt 20 ]"

echo; echo "== 11. DMS restarts: the tray icon comes back"
as systemctl --user restart dms.service; sleep 10
ok "Voxtype's icon is back in DMS's tray" "as dms ipc call tray list 2>/dev/null | grep -qi voxtype"

echo; echo "== 11b. Voxtype stops mid-text: shortcuts come back after 60 s anyway"
as /usr/libexec/oni-blue/dictation typing
ok "shortcuts are off while it types (oni-dictation submap)" "[ \"\$(as hyprctl submap)\" = oni-dictation ]"
ok "...with a timer of its own" "as systemctl --user list-timers --all --no-legend | grep -q oni-dictation-typing-"
as systemctl --user restart voxtype.service   # a crash and restart: its cgroup goes down
sleep 65
ok "shortcuts are back on after 60 s" "[ \"\$(as hyprctl submap)\" = default ]"

echo; echo "== 11c. An account from before tiny.en (only base.en on disk) gets tiny.en once"
M=$H/.local/share/voxtype/models
if [ -f $O/ggml-base.en.bin ]; then
    as systemctl --user stop voxtype.service
    as mkdir -p /tmp/models-now && as mv $M/ggml-tiny.en.bin /tmp/models-now/
    as cp $O/ggml-base.en.bin $M/
    t0=$(date +%s); as systemctl --user start voxtype.service
    note "start with the old model only: $(( $(date +%s) - t0 )) s"
    ok "Voxtype starts" "as systemctl --user -q is-active voxtype.service"
    ok "tiny.en was downloaded before it started" "[ -s $M/ggml-tiny.en.bin ]"
    ok "... and the account still has no settings of its own" "[ ! -e $H/.config/voxtype/config.toml ]"
    # Offline: nm-online says no, so the account keeps typing with the model it has
    as systemctl --user stop voxtype.service
    as mv $M/ggml-tiny.en.bin /tmp/models-dl.bin
    as mkdir -p /tmp/offline && printf '#!/bin/sh\nexit 1\n' > /tmp/offline/nm-online && chmod 755 /tmp/offline/nm-online
    as env PATH=/tmp/offline:/usr/local/bin:/usr/bin:/bin /usr/libexec/oni-blue/dictation prepare
    ok "offline, it keeps the model on disk (base.en, in its own settings)" "[ \"\$(as voxtype config get whisper.model)\" = base.en ]"
    as systemctl --user start voxtype.service; sleep 3
    ok "... and Voxtype runs with it" "as systemctl --user -q is-active voxtype.service"
    as journalctl --user -u voxtype.service -b --no-pager -o cat | tail -5 | sed 's/^/      log: /'
    # Back to a fresh account's state
    as systemctl --user stop voxtype.service
    rm -f $H/.config/voxtype/config.toml $M/ggml-base.en.bin /tmp/models-dl.bin; rm -rf /tmp/offline
    as mv /tmp/models-now/ggml-tiny.en.bin $M/
    as systemctl --user start voxtype.service
    ok "back to tiny.en and /etc's settings" "[ \"\$(as voxtype config get whisper.model)\" = tiny.en ] && as systemctl --user -q is-active voxtype.service"
else
    note "skipped: no ggml-base.en.bin in output/vmshare"
fi

echo; echo "== 12. Turn off; Alt+Space offers to turn on"
as /usr/libexec/oni-blue/dictation off
ok "dictation off stops the service" "! as systemctl --user -q is-active voxtype.service"
ok "... and it no longer starts at login" "! as systemctl --user -q is-enabled voxtype.service"
watch_notes /tmp/dict-offer.log
key alt+space; sleep 2; shot 7-offer
kill $NM 2>/dev/null; sleep 0.5
note "notifications: $(notes /tmp/dict-offer.log 300)"
pkill -u oni -f 'dictation toggle'

echo; echo "== Put the account back"
for c in org.oniblue.dictterm org.oniblue.dictfield org.gnome.Epiphany; do as hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = \"class:$c\" }))" >/dev/null 2>&1; done
pkill -u oni -f "[c]apture.py|[f]ield.py"
as pactl unload-module module-null-sink 2>/dev/null
[ -f /tmp/binds.lua.before ] && as cp /tmp/binds.lua.before $H/.config/hypr/dms/binds.lua && as hyprctl reload >/dev/null 2>&1
echo "passed $P, failed $F"
