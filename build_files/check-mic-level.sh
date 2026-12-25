#!/usr/bin/env bash
# Checks in the image who can change the microphone's level (build.sh runs it): not Chromium
# browsers and Electron apps, still a mixer, and everyone once the person overrides our file.
# A fake mic, no sound device. By hand:
#   podman run --rm -v ./build_files:/ctx:ro,z localhost/oni-blue-dx:dev bash /ctx/check-mic-level.sh
set -uo pipefail
# What docs/MAINTAINING.md tells someone to write to undo it
UNDO='pulse.rules = [ { matches = [ { application.name = "Claude" } ], actions = { quirks = [ ] } } ]'
if [ -z "${1:-}" ]; then
    fail=0
    dbus-run-session -- bash "$0" ours || fail=1
    dbus-run-session -- bash "$0" override || fail=1
    exit $fail
fi
T=$(mktemp -d); trap 'kill $(jobs -p) 2>/dev/null; wait 2>/dev/null; rm -rf "$T"' EXIT
export HOME=$T/home XDG_RUNTIME_DIR=$T/run PULSE_SERVER=unix:$T/run/pulse/native
unset XDG_CONFIG_HOME XDG_STATE_HOME
mkdir -p "$HOME/.config/pipewire/pipewire-pulse.conf.d" "$T/bin"; mkdir -m 700 "$XDG_RUNTIME_DIR"
[ "$1" = override ] && echo "$UNDO" > "$HOME/.config/pipewire/pipewire-pulse.conf.d/90-mine.conf"
until_ok() { for _ in $(seq 100); do "$@" >/dev/null 2>&1 && return 0; sleep 0.1; done; echo "FAIL never worked: $*" >&2; exit 1; }
pipewire > "$T/pw.log" 2>&1 &
until_ok test -S "$XDG_RUNTIME_DIR/pipewire-0"
wireplumber > "$T/wp.log" 2>&1 & pipewire-pulse > "$T/pulse.log" 2>&1 &
until_ok pactl info
pactl load-module module-null-sink media.class=Audio/Source/Virtual sink_name=mic channel_map=mono >/dev/null
# WirePlumber gives a new mic its first level a moment later: wait until ours stays
until_ok sh -c 'pactl set-source-volume mic 50%; sleep 1; pactl get-source-volume mic | grep -q " 50%"'
fail=0
level() { pactl get-source-volume mic | grep -oE '[0-9]+%' | head -1; }
# program's name, name it gives itself, level it should end at (from 50%, asking for 20%)
ck() {
    cp /usr/bin/pactl "$T/bin/$1"
    until_ok sh -c 'pactl set-source-volume mic 50%; sleep 0.05; pactl get-source-volume mic | grep -q " 50%"'
    "$T/bin/$1" --client-name="$2" set-source-volume mic 20% >/dev/null 2>&1; sleep 0.2
    if [ "$(level)" = "$3" ]; then echo "ok   $OURS$1 ($2)"; else echo "FAIL $OURS$1 ($2): level $(level), want $3" >&2; fail=1; fi
}
if [ "$1" = override ]; then
    OURS="overridden: "; ck claude-desktop Claude 20%; ck helium "Helium input" 50%
    exit $fail
fi
OURS=
ck claude-desktop Claude 50%
ck helium "Helium input" 50%
ck chrome "Google Chrome input" 50%
ck slack Slack 50%
ck t3-code "T3 Code" 50%
ck teams-for-linux teams-for-linux 50%
"$T/bin/teams-for-linux" list short sources | grep -q s16le && echo "ok   teams-for-linux keeps PipeWire's own fix" || { echo "FAIL teams-for-linux lost force-s16-info" >&2; fail=1; }
ck pavucontrol "PulseAudio Volume Control" 20%
ck zoom ZOOM 20%
ck python3 pulsemixer 20%
# DMS's slider and wpctl don't go through the PulseAudio part at all
wpctl set-volume "$(pw-dump | jq -r '.[] | select(.info.props["node.name"]? == "mic") | .id')" 0.7
sleep 0.2; [ "$(level)" = 70% ] && echo "ok   the desktop's own slider" || { echo "FAIL the desktop's own slider: $(level)" >&2; fail=1; }
exit $fail
