#!/bin/bash
# Test VM only (account oni/oni, logged in to the desktop). Windows with our title bar
# that go away without cleaning up (a killed app, Nubo Bot) must not take Hyprland with
# them: on 2026-12-22 one did, in hyprbars' oniDrawsOwnTitleBar (build_files/build-hyprbars.sh).
#   scripts/vm-checks/run.sh titlebar-close
O=/mnt/oniout
exec > $O/check-titlebar-close.txt 2>&1
R=/run/user/1000
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY="$(basename "$(ls $R/wayland-? | head -1)")" HYPRLAND_INSTANCE_SIGNATURE="$(ls -t $R/hypr | head -1)" DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=/var/home/oni "$@"; }
echo "      plugin: $(as hyprctl plugin list | tr '\n' ' ')"
ok "the title bar plugin is loaded" 'as hyprctl plugin list | grep -q hyprbars'
PID=$(pgrep -u oni -x Hyprland | head -1)
as python3 -I $O/rudeclose.py 4 & sleep 2.5
ok "the test window is open" 'as hyprctl clients -j | jq -e "any(.[]; .class == \"oni-rudeclose\")"'
as timeout 20 grim $O/titlebar-close.png
wait
n=0
for i in $(seq 1 25); do   # one alone, then with others open (every window's bar looks at the list)
    [ $((i % 3)) = 0 ] && { as python3 -I $O/rudeclose.py 1.2 & }
    as timeout 15 python3 -I $O/rudeclose.py 0.7
    [ "$(pgrep -u oni -x Hyprland | head -1)" = "$PID" ] || break
    n=$i
done
wait; sleep 2
echo "      windows that went away: $n of 25"
ok "Hyprland still runs after 25 windows went away without closing" '[ $n = 25 ] && [ "$(pgrep -u oni -x Hyprland | head -1)" = "$PID" ]'
[ $F = 0 ] || coredumpctl info "$PID" 2>/dev/null | grep -E "#[0-9]+ .*(fromResource|hyprbars|unmapWindow)" | cut -c1-160
echo "PASSED $P FAILED $F"
