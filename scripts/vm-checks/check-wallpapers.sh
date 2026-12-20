#!/bin/bash
# Test VM only (installed system, account oni/oni). ONI-164: Wallpapers app mode cards,
# the light/dark choice dialog and several groups per picture. Run as root after logging in:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-wallpapers.sh
# Writes /mnt/oniout/check-wallpapers.txt and w2-*.png. Puts the mode, looks and groups back.
O=/mnt/oniout
exec > $O/check-wallpapers.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
H=/var/home/oni
WP=$H/Pictures/Wallpapers
WA=/usr/libexec/oni-blue/wallpapers
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H "$@"; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim $O/w2-$1.png; }
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; else echo "FAIL  $1   ($2)"; fi; }
mode() { as dms ipc call theme getMode; }
win() {  # demo-json: open the window with a scene (it runs the real helper and DMS)
    pkill -u oni -f 'wallpapers-app/shell.qml'; sleep 0.5
    as setsid env ONI_WALLPAPERS_DEMO="$1" $WA >/dev/null 2>&1 &
}
close() { pkill -u oni -f 'wallpapers-app/shell.qml'; sleep 0.5; }

echo "== versions"; rpm -q dms quickshell hyprland; grep -E '^(NAME|VERSION)=' /etc/os-release
echo "== rpm -V dms dms-cli dux-qt-runtime quickshell (only T allowed)"; rpm -V dms dms-cli dux-qt-runtime quickshell; echo "rc=$?"
ok "helper --help lists group-add, group-remove, mode" "$WA --help | grep -q group-add && $WA --help | grep -q group-remove && $WA --help | grep -q 'mode dark|light'"
ok "helper never writes DMS's session.json" "! grep -E 'write_atomic\(SESSION|open\(SESSION, .w' $WA"
ok "next-mode watcher on" "as systemctl --user is-active oni-wallpaper-next.path"
# A make-disk test disk never ran the installer, which fills Pictures/Wallpapers: add a few
if ! ls $WP/Dark/* $WP/Light/* >/dev/null 2>&1; then
    echo "no pictures yet (test disk without the installer): adding 3 dark and 3 light"
    as mkdir -p $WP/Dark $WP/Light
    for f in $(ls /usr/share/backgrounds/oni-blue/dark/* | head -3); do as cp "$f" $WP/Dark/; done
    for f in $(ls /usr/share/backgrounds/oni-blue/light/* | head -3); do as cp "$f" $WP/Light/; done
fi
M0=$(mode); echo "mode at the start: $M0"
cp -a $WP/.groups.json /tmp/groups.before.json 2>/dev/null
echo "groups file shape now:"; jq -c '[.pictures | to_entries[0:2][] | .value]' $WP/.groups.json

echo "== 1. Mode switch through DMS (helper, then the window's card)"
as $WA mode dark | jq -c .
ok "mode dark: DMS says dark" "test \"\$(mode)\" = dark"
as $WA mode light | tee /tmp/m.json | jq -c .
ok "mode light: helper ok" "jq -e '.ok == true and .changed == true' /tmp/m.json"
ok "mode light: DMS says light" "test \"\$(mode)\" = light"
ok "mode light: DMS saved it (isLightMode)" "jq -e '.isLightMode == true' $H/.local/state/dms/session.json"
as $WA mode light | jq -c .
win '{"mode": "dark"}'; shot 1-card-switch-to-dark 6
ok "window card: DMS switched to dark" "test \"\$(mode)\" = dark"
close
win '{}'; shot 2-cards-dark 5
close

echo "== 2. A Light picture while dark: the choice dialog"
as $WA mode dark >/dev/null
L=$(as $WA list | jq -r '[.pictures[] | select(.look == "light" and (.paused | not) and .current.light == false)][0].id')
L2=$(as $WA list | jq -r --arg a "$L" '[.pictures[] | select(.look == "light" and (.paused | not) and .current.light == false and .id != $a)][0].id')
echo "light pictures: $L, $L2"
as $WA use now "$L" | tee /tmp/u.json | jq -c .
ok "use now: needs both (asks first)" "jq -e '.needs == \"both\" and .look == \"light\" and .mode == \"dark\"' /tmp/u.json"
win "{\"use\": \"$L\"}"; shot 3-choice-dialog 5
close
as $WA pause "$L2" >/dev/null
win "{\"use\": \"Paused/$L2\"}"; shot 4-choice-dialog-paused 5
close
as $WA resume "Paused/$L2" >/dev/null
echo "-- choice 1: Switch to light mode and use it (what the window runs)"
as $WA use light "$L" --make-fit | jq -c .
as $WA mode light | tee /tmp/m1.json | jq -c .
ok "choice 1: light mode on" "test \"\$(mode)\" = light"
ok "choice 1: that picture is the wallpaper" "as dms ipc call wallpaper get | grep -qF \"/$L\""
ok "choice 1: says so" "jq -e '.applied == true' /tmp/m1.json"
as $WA mode dark >/dev/null
echo "-- choice 2: Add it to dark mode too"
as $WA use dark "$L2" --make-fit | tee /tmp/u2.json | jq -c .
n2=${L2#Light/}
ok "choice 2: now Both (in Any, linked)" "test -f '$WP/Any/$n2' -a -L '$WP/Dark/$n2' -a -L '$WP/Light/$n2'"
ok "choice 2: used now in dark" "as dms ipc call wallpaper get | grep -qF \"/Dark/$n2\""
as $WA look light "Any/$n2" | jq -c .message

echo "== 3. One picture in two groups"
G=$(as $WA list | jq -r '[.pictures[] | select(.look == "dark" and (.paused | not) and .current.dark == false)][0].id')
gn=${G#Dark/}; echo "group test on: $G"
as $WA group-add "Check A" "$G" | jq -c .message
as $WA group-add "Check B" "$G" | jq -c .message
ok "two groups in the list" "as $WA list | jq -e --arg i '$G' '.pictures[] | select(.id == \$i) | (.groups | index(\"Check A\")) and (.groups | index(\"Check B\"))'"
ok "file: groups[] plus group for a rollback" "jq -e --arg n '$gn' '.pictures[\$n] | (.groups | length) >= 2 and (.group | type) == \"string\"' $WP/.groups.json"
win "{\"select\": [\"$G\"], \"groups\": true}"; shot 5-groups-menu 5
close
win '{"view": "g:Check B"}'; shot 6-group-view 5
close
as $WA group-pause "Check A" on | jq -c .message
as $WA group-pause "Check B" on | jq -c .message
as $WA group-pause "Check A" off | jq -c .message
ok "resume one group: still paused (the other is paused)" "test -f '$WP/Paused/Dark/$gn'"
as $WA group-pause "Check B" off | jq -c .message
ok "resume both: back in rotation" "test -f '$WP/Dark/$gn'"
as $WA group-remove "Check A" "$G" | jq -c .message
ok "group-remove: the other group stays" "as $WA list | jq -e --arg i '$G' '.pictures[] | select(.id == \$i) | ((.groups | index(\"Check B\")) != null) and ((.groups | index(\"Check A\")) == null)'"
as $WA group-delete "Check A" | jq -c .message
as $WA group-delete "Check B" | jq -c .message

echo "== put back"
as $WA mode "$M0" | jq -c .message
ok "mode as at the start" "test \"\$(mode)\" = '$M0'"
echo "groups now vs before (names and counts):"
diff <(jq -c '[.groups[].name]' /tmp/groups.before.json) <(jq -c '[.groups[].name]' $WP/.groups.json) && echo "same group names"
echo "== rpm -V dms dms-cli dux-qt-runtime quickshell at the end (only T allowed)"; rpm -V dms dms-cli dux-qt-runtime quickshell; echo "rc=$?"
echo "== done"
