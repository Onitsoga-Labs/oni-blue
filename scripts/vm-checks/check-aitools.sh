#!/bin/bash
# Test VM only (account oni/oni). AI Tools agents in the launcher and the dock: an agent's
# command line installed through AI Tools opens from the launcher and from a dock pin, in
# the default terminal under its own window id, and keeps working after its program moves
# (what most updates do) and after a desktop app updates. Downloads Claude Code and Claude
# Desktop from their makers (about 300 MB), so it runs only by name:
#   scripts/vm-checks/run.sh aitools
# An ai-tools placed in check-aitools/ replaces the image's, with translations/ next to it
# (to test a change without a build; /usr goes through a temporary overlay).
# Writes /mnt/oniout/check-aitools.txt and aitools-*.png.
O=/mnt/oniout
D=$O/check-aitools
exec > $O/check-aitools.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)")
H=/var/home/oni
SIG=$(ls $R/hypr 2>/dev/null | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H PATH=$H/.local/bin:/usr/local/bin:/usr/bin:/bin "$@"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
note() { echo "      $*"; }
shot() { as timeout 30 grim "$O/aitools-$1.png" && note "screenshot aitools-$1.png"; }
AT=/usr/libexec/oni-blue/ai-tools
ID=com.onitsoga.OniBlue.AiTools.claude_code
E=$H/.local/share/applications/$ID.desktop
S=$H/.local/state/dms/session.json
wins() { as hyprctl clients -j | jq -r --arg c "$1" '[.[] | select(.class == $c)] | length'; }
wait_win() { local i; for i in $(seq 1 40); do [ "$(wins "$1")" -ge 1 ] && return 0; sleep 0.5; done; return 1; }
close_class() { as hyprctl clients -j | jq -r --arg c "$1" '.[] | select(.class == $c) | .pid' | xargs -r kill; sleep 1; }
pin() { as sh -c "jq --arg i '$1' '.dockPins.dock = ((.dockPins.dock // []) - [\$i] + [\$i])' $S > $S.new && mv $S.new $S"; }

PHASE=${PHASE:-1}
if [ "$PHASE" = 1 ]; then
if [ -f $D/ai-tools ]; then
    ostree admin unlock >/dev/null 2>&1 || rpm-ostree usroverlay >/dev/null 2>&1
    install -m755 $D/ai-tools $AT
    [ -d $D/translations ] && cp $D/translations/*.json /usr/share/oni-blue/i18n/translations/
fi

echo "== 1. Install Claude Code through AI Tools"
as $AT remove claude-code >/dev/null 2>&1
as timeout 600 $AT install claude-code 2>&1 | tail -4 | sed 's/^/      /'
ok "claude runs" "as $H/.local/bin/claude --version"   # sudo looks commands up in its own PATH
ok "a launcher entry" "[ -f $E ]"
ok "its icon" "[ -f $H/.local/share/icons/hicolor/scalable/apps/$ID.svg ]"
ok "the entry starts it through ai-tools run" "grep -qx 'Exec=$AT run claude-code' $E"
ok "the window id it gets is the entry's" "grep -qx 'StartupWMClass=$ID' $E"
command -v desktop-file-validate >/dev/null && ok "the entry is valid" "desktop-file-validate $E"

echo; echo "== 2. From the launcher: type its name, press Enter"
close_class $ID
as oni-launcher open; sleep 1.5; as wtype "Claude Code"; sleep 2; shot 1-launcher
python3 $O/press.py enter
ok "a window with its own id opened" "wait_win $ID"
sleep 4; shot 2-running
note "title: $(as hyprctl clients -j | jq -r --arg c $ID '.[] | select(.class == $c) | .title')"
ok "Claude Code runs in it" "pgrep -u oni -x claude"
ok "in the home folder" "[ \"\$(readlink /proc/\$(pgrep -u oni -x claude | head -1)/cwd)\" = $H ]"
close_class $ID

echo; echo "== 3. Pinned to the dock (DMS restarts to read the pin)"
pin $ID
as systemctl --user restart dms; sleep 10
shot 3-dock
note "pins: $(jq -c .dockPins.dock $S)"
echo "PHASE1-DONE"
fi

if [ "$PHASE" = 2 ]; then   # DOCK_X DOCK_Y: the pin's place on the 1280x800 screenshot
echo; echo "== 4. A click on the pin"
close_class $ID
python3 $O/click.py "$DOCK_X" "$DOCK_Y" 1280 800
ok "the pin opens Claude Code" "wait_win $ID"
sleep 3; shot 4-from-dock
close_class $ID

echo; echo "== 5. The program moves (an update does that): the pin still opens it"
real=$(readlink -f $H/.local/bin/claude)
moved=$H/.local/share/claude/versions/moved-by-check
as mkdir -p "$(dirname $moved)"; as cp "$real" $moved; as ln -sfn $moved $H/.local/bin/claude
python3 $O/click.py "$DOCK_X" "$DOCK_Y" 1280 800
ok "the pin opens it after the move" "wait_win $ID"
sleep 3
ok "...the moved program runs" "find /proc/[0-9]*/exe -maxdepth 0 -lname '*moved-by-check*' 2>/dev/null | grep -q ."
close_class $ID
as ln -sfn "$real" $H/.local/bin/claude; as rm -f $moved

echo; echo "== 6. A desktop app updates: Claude Desktop, pinned, goes back a version and updates"
as timeout 900 $AT install claude-desktop 2>&1 | tail -3 | sed 's/^/      /'
CD=$H/.local/share/claude-desktop
CE=$(grep -l "^Exec=.*claude-desktop/current/" $H/.local/share/applications/*.desktop | head -1)
note "entry: $CE"
ok "Claude Desktop has an entry that starts current/" "[ -n \"$CE\" ]"
cid=$(basename "$CE" .desktop); pin "$cid"
v=$(basename "$(readlink $CD/current)"); note "version $v"
# Pretend this is an older version, then let the daily update run
as mv $CD/$v $CD/0.0.1; as ln -sfn 0.0.1 $CD/current
as timeout 900 $AT update claude-desktop 2>&1 | tail -3 | sed 's/^/      /'
ok "it updated back to $v" "[ \"\$(basename \$(readlink $CD/current))\" = $v ]"
ok "its entry is the same file and still starts current/" "grep -q '^Exec=.*claude-desktop/current/' $CE"
ok "no second entry for it" "[ \$(grep -l 'claude-desktop/current/' $H/.local/share/applications/*.desktop | wc -l) = 1 ]"
sleep 3
ok "the pin's entry is the app's own, not an alias" "[ -f $H/.local/share/applications/$cid.desktop ] && ! grep -q X-Oni-Pin-Alias=true $H/.local/share/applications/$cid.desktop"
as systemctl --user restart dms; sleep 10
shot 5-dock-after-update
echo "PHASE2-DONE"
fi

if [ "$PHASE" = 3 ]; then   # DOCK_X DOCK_Y: Claude Desktop's pin
echo; echo "== 7. A click on Claude Desktop's pin after its update"
cls=$(grep -h '^StartupWMClass=' $(grep -l "claude-desktop/current/" $H/.local/share/applications/*.desktop | head -1) | cut -d= -f2)
before=$(as hyprctl clients -j | jq length)
python3 $O/click.py "$DOCK_X" "$DOCK_Y" 1280 800
for i in $(seq 1 60); do [ "$(as hyprctl clients -j | jq length)" -gt "$before" ] && break; sleep 1; done
ok "the pin opens Claude Desktop" "pgrep -u oni -f claude-desktop/"
note "windows: $(as hyprctl clients -j | jq -r '[.[].class] | join(" ")') (entry's class: $cls)"
sleep 5; shot 6-claude-desktop
pkill -u oni -f claude-desktop/; sleep 2
fi

echo; echo "== Put the account back"
if [ "$PHASE" = 3 ]; then
    as $AT remove claude-code 2>&1 | tail -3 | sed 's/^/      /'
    ok "removing it removes the entry and icon" "[ ! -e $E ] && [ ! -e $H/.local/share/icons/hicolor/scalable/apps/$ID.svg ]"
    as sh -c "jq '.dockPins.dock = []' $S > $S.new && mv $S.new $S"
    as systemctl --user restart dms
fi
echo "passed $P, failed $F"
