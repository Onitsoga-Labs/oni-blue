#!/bin/bash
# Test VM only (account oni/oni). ONI-178: the Presets app (oniPresets) and its helper.
# Log in as oni on the desktop first, then run as root:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-presets.sh
# Or: scripts/vm-checks/run.sh presets
# Writes /mnt/oniout/check-presets.txt and presets-*.png. Puts the account's shortcuts,
# gestures, scrolling and presets state back as they were at the end.
O=/mnt/oniout
exec > $O/check-presets.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
H=/var/home/oni
BU=$H/.config/hypr/dms/binds-user.lua
STATE=$H/.local/state/oni-blue/presets.json
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim $O/presets-$1.png && echo "  screenshot presets-$1.png"; }
P=0; F=0
ok() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; P=$((P+1)); else echo "FAIL  $1   ($2)"; F=$((F+1)); fi; }
pr() { as /usr/libexec/oni-blue/presets "$@" 2>>$O/check-presets-helper.log; }
gest() { as dms ipc call oniGestures get "$1" 2>/dev/null | sed 's/^ONI_GESTURES_OK //'; }
sget() { as dms ipc call settings get "$1" 2>/dev/null; }
# A bind Hyprland has now: modmask (Super 64, Ctrl 4, Alt 8, Shift 1) and key
bound() { as hyprctl binds -j | jq -e --argjson m "$1" --arg k "$2" 'any(.[]; .modmask == $m and (.key | ascii_downcase) == ($k | ascii_downcase))'; }
desc_of() { as hyprctl binds -j | jq -r --argjson m "$1" --arg k "$2" '[.[] | select(.modmask == $m and (.key | ascii_downcase) == ($k | ascii_downcase)) | .description][0] // ""'; }
noerr() { [ -z "$(as hyprctl configerrors | grep -v '^$' | grep -v 'no errors')" ]; }

echo "== versions"; rpm -q dms quickshell hyprland; grep -E '^(NAME|VERSION)=' /etc/os-release
echo "== rpm -V dms dms-cli dux-qt-runtime quickshell (only T allowed)"; rpm -V dms dms-cli dux-qt-runtime quickshell; echo "rc=$?"
ok "DMS unchanged (no S, 5 or M in rpm -V)"  "! rpm -V dms dms-cli dux-qt-runtime quickshell | grep -E '^..?[S5M]'"

echo "== Files shipped"
ok "plugin"                          "test -f /etc/xdg/quickshell/dms-plugins/oniPresets/PresetsTab.qml"
ok "launcher entry"                  "test -f /usr/share/applications/com.onitsoga.OniBlue.Presets.desktop"
ok "helper"                          "test -x /usr/libexec/oni-blue/presets"
ok "shipped presets pass the allowlist" "/usr/libexec/oni-blue/presets validate /usr/share/oni-blue/presets/presets.json"
ok "first-login unit enabled"        "test -L /etc/systemd/user/graphical-session.target.wants/oni-presets-first-apply.service"
ok "on for new accounts"             "jq -e '.oniPresets.enabled == true' /etc/skel/.config/dms/plugin_settings.json"
ok "Gestures IPC answers"            "as dms ipc call oniGestures ping | grep -q ONI_GESTURES_OK"
ok "no Hyprland config errors"       "noerr"

echo "== Save the account's settings"
B=$(mktemp -d)
cp -a $BU $B/binds-user.lua 2>/dev/null
cp -a $STATE $B/presets.json 2>/dev/null
declare -A G0
for k in swipe3h swipe3up swipe3down swipe4h swipe4up swipe4down pinchIn pinchOut; do G0[$k]=$(gest $k); done
TP0=$(sget touchpadNaturalScroll); MS0=$(sget mouseNaturalScroll); KO0=$(sget keyboardOptions | jq -r . 2>/dev/null)
echo "gestures: ${G0[*]}  touchpad natural: $TP0  mouse natural: $MS0"

echo "== Open the app from the launcher entry"
as dms ipc call dash open plugin_oniPresets >/dev/null; shot open 2.5
as journalctl --user -u dms --since "-5min" --no-pager | grep -i -E 'oniPresets|PresetsTab' | tail -10
ok "no PresetsTab errors"            "! as journalctl --user -u dms --since '-5min' --no-pager | grep -i 'PresetsTab' | grep -i -E 'error|TypeError|ReferenceError'"
as dms ipc call dash close >/dev/null 2>&1

echo "== Keys: a shortcut of the person's own, then Mac, GNOME and back"
pr apply --keys default --cmd-copy off >/dev/null; sleep 1   # start from ONI BLUE's keys (an install may have picked Mac)
as dms keybinds set hyprland "SUPER + SHIFT + 4" "exec true" --desc "Mine" >/dev/null
MINE=$(grep -F '"SUPER + SHIFT + 4"' $BU | grep -F 'Mine')
pr apply --keys mac > $B/out.json; cat $B/out.json; sleep 1
ok "apply mac: ok"                          "jq -e .ok $B/out.json"
ok "Super+Tab switches apps"                "[ \"\$(desc_of 64 Tab)\" = 'Next window' ]"
ok "Ctrl+Up opens the overview"             "bound 4 Up"
ok "the person's Super+Shift+4 kept"        "grep -qxF -- '$MINE' $BU && jq -e '.kept | length == 1' $B/out.json"
pr apply --keys gnome > $B/out.json; sleep 1
ok "apply gnome: ok"                        "jq -e .ok $B/out.json"
ok "Ctrl+Up given back"                     "! bound 4 Up"
ok "Super+V shows notifications"            "[ \"\$(desc_of 64 V)\" = 'Notifications' ]"
ok "Super+Shift+V is the clipboard"         "[ \"\$(desc_of 65 V)\" = 'Clipboard history' ]"
pr apply --keys default > $B/out.json; sleep 1
ok "default: Super+V is the clipboard again" "[ \"\$(desc_of 64 V)\" = 'Clipboard history' ]"
ok "default: the person's Super+Shift+4 still there" "grep -qxF -- '$MINE' $BU"
ok "no Hyprland config errors"              "noerr"

echo "== New keys of each style"
pr apply --keys windows > $B/out.json; sleep 1
ok "Windows: Win+S searches (launcher)"      "bound 64 S"
ok "Windows: Win+; emoji, Win+Print, Win+Space layout" "bound 64 semicolon && bound 64 Print && bound 64 space"
ok "Windows: Win+= zooms in, repeats when held" "as hyprctl binds -j | jq -e 'any(.[]; .modmask == 64 and .key == \"equal\" and .repeat)'"
as /usr/libexec/oni-blue/keys zoom in; sleep 0.3
ok "magnifier: zoom in sets cursor:zoom_factor above 1" "as hyprctl getoption cursor:zoom_factor -j | jq -e '.float > 1.1'"
shot zoom 0.3
as /usr/libexec/oni-blue/keys zoom reset; sleep 0.3
ok "magnifier: back to normal"               "as hyprctl getoption cursor:zoom_factor -j | jq -e '.float < 1.01'"
# Start on a desktop with a window (an earlier check can leave an empty one in front;
# from there the key goes back instead), after the last check's windows have settled
A=$(as hyprctl clients -j | jq -r '[.[] | select(.workspace.id > 0)][0].address // empty')
[ -n "$A" ] && as hyprctl eval "hl.dispatch(hl.dsp.focus({ window = \"address:$A\" }))" >/dev/null 2>&1
sleep 1.5; WS0=$(as hyprctl activeworkspace -j | jq .id)
as /usr/libexec/oni-blue/keys desktop; sleep 1; WS1=$(as hyprctl activeworkspace -j | jq .id)
as /usr/libexec/oni-blue/keys desktop; sleep 1; WS2=$(as hyprctl activeworkspace -j | jq .id)
echo "show desktop: desktops $WS0 -> $WS1 -> $WS2 ($(as hyprctl workspaces -j | jq -c '[.[] | [.id, .windows]]'))"
ok "show desktop: to an empty desktop, again goes back" "[ \"$WS1\" != \"$WS0\" ] && [ \"$WS2\" = \"$WS0\" ]"
pr apply --keys gnome > $B/out.json; sleep 1
ok "GNOME: Super+Alt+→ and Ctrl+Alt+→ next desktop, Super+Shift+Page Down moves the window" "bound 72 Right && bound 12 Right && bound 65 Page_Down"
ok "no Hyprland config errors"               "noerr"

echo "== Use ⌘ in apps, like a Mac: DMS keybinds that run /usr/libexec/oni-blue/cmd-key"
pr apply --keys mac --cmd-copy on > $B/out.json; sleep 1.5
ok "cmd on: ok"                              "jq -e '.ok and .state.cmdCopy' $B/out.json"
ok "Super+C is ours (sends Ctrl+C)"          "[ \"\$(desc_of 64 C)\" = '⌘C → app (Ctrl+C)' ]"
# Every ⌘ key the helper makes is bound (most run cmd-key; ⌘Tab, ⌘Space and others run DMS actions)
cmd_missing() { python3 -I - "$BU" <<'PY2'
import runpy, sys
ops = runpy.run_path("/usr/libexec/oni-blue/presets", run_name="probe")["CMD_OPS"]
text = open(sys.argv[1]).read()
print(sum('hl.bind("%s"' % k not in text for k, _ in ops))
PY2
}
ok "every ⌘ key is a DMS keybind (binds-user.lua)" "[ \"\$(cmd_missing)\" = 0 ]"
ok "no Lua of ours binds keys behind DMS (cmd-keys.lua gone)" "test ! -e /usr/share/oni-blue/hypr/cmd-keys.lua"
ok "Super+V is ours, not the clipboard"      "[ \"\$(desc_of 64 V)\" = '⌘V → app (Ctrl+V)' ]"
ok "Super+Shift+V goes to the app too"       "[ \"\$(desc_of 65 V)\" = '⌘⇧V → app (Ctrl+Shift+V)' ]"
ok "clipboard on ⌃⌘V (Super+Ctrl+V)"         "[ \"\$(desc_of 68 V)\" = 'Clipboard history' ]"
ok "⌥← jumps a word; Ctrl+← is the previous desktop" "bound 8 Left && bound 4 Left"
ok "⌘Z repeats when held, ⌘C doesn't"        "as hyprctl binds -j | jq -e 'any(.[]; .modmask == 64 and (.key|ascii_downcase) == \"z\" and .repeat) and (any(.[]; .modmask == 64 and (.key|ascii_downcase) == \"c\" and .repeat) | not)'"
ok "no Hyprland config errors"               "noerr"
# A normal app: ⌘V pastes, as Ctrl+V
as wl-copy "oni-cmd-paste"
as sh -c 'zenity --entry --title=oni-cmd-test --text=Paste > /tmp/oni-cmd-out.txt' &
sleep 2.5
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ window = "title:oni-cmd-test" }))' >/dev/null 2>&1
python3 $O/press.py super+v; sleep 0.5; shot cmd-gtk 0.5
# ⌘⌫ deletes to the start of the line, then ⌘V again
python3 $O/press.py super+backspace super+v; sleep 0.4
as wtype -k Return; sleep 1.5
ok "⌘V pastes in a GTK app (and ⌘⌫ cleared the line first)" "grep -qx oni-cmd-paste /tmp/oni-cmd-out.txt"
pkill -u oni -f 'zenity --entry --title=oni-cmd-test'
# A terminal: ⌘V pastes as Ctrl+Shift+V (Ctrl+V would not)
rm -f /tmp/oni-cmd-term
as wl-copy "touch /tmp/oni-cmd-term"
as sh -c 'uwsm app -- ghostty --title=oni-cmd-term -e bash --norc' >/dev/null 2>&1 &
sleep 4
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ window = "title:oni-cmd-term" }))' >/dev/null 2>&1
python3 $O/press.py super+v; sleep 0.5; as wtype -k Return; sleep 1; shot cmd-terminal 0.3
ok "⌘V pastes in Ghostty (Ctrl+Shift+V)"     "test -e /tmp/oni-cmd-term"
as hyprctl eval 'hl.dispatch(hl.dsp.window.close({ window = "title:oni-cmd-term" }))' >/dev/null 2>&1
pr apply --cmd-copy off > $B/out.json; sleep 1.5
ok "cmd off: Super+V is the clipboard again"  "[ \"\$(desc_of 64 V)\" = 'Clipboard history' ]"
ok "cmd off: no bind on Super+C"              "! bound 64 C"

echo "== Put ⌘ next to the space bar (DMS's keyboardOptions)"
pr apply --swap-alt-win on > $B/out.json; sleep 1.5
ok "swap on: in DMS's keyboardOptions"        "sget keyboardOptions | grep -q altwin:swap_alt_win"
ok "swap on: Hyprland has it"                 "as hyprctl getoption input:kb_options -j | jq -r .str | grep -q altwin:swap_alt_win"
ok "status reads it from DMS"                 "pr status | jq -e .state.swapAltWin"
pr apply --swap-alt-win off > $B/out.json; sleep 1.5
ok "swap off: gone, other options kept"       "! sget keyboardOptions | grep -q altwin:swap_alt_win"

echo "== Gestures and scrolling"
pr apply --gestures windows --scroll mac > $B/out.json; sleep 2
ok "apply: ok"                               "jq -e .ok $B/out.json"
# Windows style (2026-12-03): three fingers sideways switch desktops, four switch apps
ok "3 fingers sideways: desktops"            "[ \"\$(gest swipe3h)\" = desktops ]"
ok "4 fingers sideways: switch apps"         "[ \"\$(gest swipe4h)\" = switchApps ]"
ok "touchpad natural scrolling on"           "[ \"\$(sget touchpadNaturalScroll)\" = true ]"
ok "Hyprland has natural scrolling on"       "as hyprctl getoption input:touchpad:natural_scroll -j | jq -e '.bool == true or .int == 1'"
ok "no Hyprland config errors"               "noerr"

echo "== Check for newer presets (GitHub)"
pr update > $B/out.json; cat $B/out.json
ok "update answers current, updated or failed (offline)" "jq -e '.result | IN(\"current\", \"updated\", \"failed\")' $B/out.json"

echo "== Back to defaults"
pr reset > $B/out.json; sleep 1.5
ok "reset: ok"                               "jq -e .ok $B/out.json"
ok "gestures back: 3 fingers sideways = desktops" "[ \"\$(gest swipe3h)\" = desktops ]"
ok "touchpad back to traditional"            "[ \"\$(sget touchpadNaturalScroll)\" = false ]"
ok "nothing owned"                           "jq -e '.owned == 0' <<<\"\$(pr status | jq .state)\""
as dms ipc call dash open plugin_oniPresets >/dev/null; shot after-reset 2.5; as dms ipc call dash close >/dev/null 2>&1

echo "== Put the account back"
as dms keybinds reset hyprland "SUPER + SHIFT + 4" >/dev/null
if [ -f $B/binds-user.lua ]; then cat $B/binds-user.lua > $BU; fi
if [ -f $B/presets.json ]; then cp -a $B/presets.json $STATE; else rm -f $STATE; fi
for k in "${!G0[@]}"; do [ -n "${G0[$k]}" ] && as dms ipc call oniGestures set "$k" "${G0[$k]}" >/dev/null; done
[ -n "$TP0" ] && as dms ipc call settings set touchpadNaturalScroll "$TP0" >/dev/null
[ -n "$MS0" ] && as dms ipc call settings set mouseNaturalScroll "$MS0" >/dev/null
as dms ipc call settings set keyboardOptions "$KO0" >/dev/null
as hyprctl reload >/dev/null
echo; echo "passed $P, failed $F"
