#!/usr/bin/env bash
# Title bars battle test (ONI-163), no VM: runs /usr/bin/hyprbars-toggle against fake
# homes for each scenario, then runs general.lua's title bar part in Lua 5.5 (Hyprland's
# version) with a stub `hl`, runs the eval strings it makes through sh, and checks which
# window gets a bar (effective.py), and that the tab's JSON agrees (agree.py).
# Needs jq, flock, python3 and Lua 5.5 (`lua5.5`/`lua`, else `nix shell nixpkgs#lua5_5`).
# Usage: scripts/test-titlebars/run.sh        Writes only under scripts/test-titlebars/home/.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
HOST=""; command -v flatpak-spawn >/dev/null && [ -f /.flatpak-info ] && HOST="flatpak-spawn --host"
LUA="${LUA:-}"
if [ -z "$LUA" ]; then
    for l in lua5.5 lua; do command -v $l >/dev/null && $l -v 2>&1 | grep -q 'Lua 5.5' && LUA=$l && HOST="" && break; done
fi
[ -n "$LUA" ] || LUA=$($HOST nix shell nixpkgs#lua5_5 -c sh -c 'command -v lua')
[ -n "$LUA" ] || { echo "No Lua 5.5 found" >&2; exit 1; }
TOGGLE="$repo/system_files/usr/bin/hyprbars-toggle"
GEN="$repo/system_files/usr/share/oni-blue/hypr/general.lua"
DEFS="$repo/system_files/usr/share/oni-blue/hypr/hyprbars-defaults.txt"
SKEL="$repo/system_files/etc/skel/.config/hypr/hyprbars-user.txt"
export PATH="$here/bin:$PATH" HYPRLAND_INSTANCE_SIGNATURE=test FAKE_CLIENTS="$here/clients.json" ONI_HYPRBARS_DEFAULTS="$DEFS"
pass=0; fail=0
ok() { echo "  PASS $*"; pass=$((pass+1)); }
no() { echo "  FAIL $*"; fail=$((fail+1)); }
check() { local what="$1"; shift; if [[ "$1" == "!" ]]; then shift; if ! "$@"; then ok "$what"; else no "$what"; fi; elif "$@"; then ok "$what"; else no "$what"; fi; }

new_home() {
    H="$here/home/$1"; rm -rf "$H"; mkdir -p "$H/.config/hypr" "$H/.cache/dms" "$H/.config/dms"
    cp "$SKEL" "$H/.config/hypr/"
    export HOME="$H" FAKE_LOG="$H/hyprctl.log"; unset XDG_CONFIG_HOME
    : > "$FAKE_LOG"
}
t() { "$TOGGLE" "$@" > "$H/last.json"; }
# Build what general.lua would make, in a copy that reads our defaults file
lua_state() {
    local g="$H/general.lua"
    sed "s|/usr/share/oni-blue/hypr/hyprbars-defaults.txt|$DEFS|" "$GEN" > "$g"
    $HOST env HOME="$HOME" XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-}" XDG_CACHE_HOME="" CMDS_OUT="$H/cmds.txt" GENERAL_LUA="$g" "$LUA" "$here/stub.lua"
    : > "$H/evals.log"
    while IFS= read -r line; do
        [[ "$line" == "hyprctl eval "* ]] || continue
        FAKE_LOG="$H/evals.log" sh -c "$line" >/dev/null
    done < "$H/cmds.txt"
    : > "$H/rules.tsv"
    while IFS=$'\t' read -r _ code; do
        [[ "$code" == *window_rule* ]] || continue
        printf '%s' "$code" > "$H/eval.lua"
        $HOST "$LUA" "$here/rules.lua" "$H/eval.lua" >> "$H/rules.tsv"
    done < "$H/evals.log"
    python3 "$here/effective.py" "$H/rules.tsv" "$FAKE_CLIENTS" > "$H/effective.json"
}
eff() { jq -r --arg k "$1" '.effective[$k]' "$H/effective.json"; }
res() { jq -r --arg k "$1" '.windows[] | select(.key == $k) | .result' "$H/last.json"; }
style_line() { grep -o '{ enabled = [a-z]*\|bar_buttons_alignment = "[a-z]*"' "$H/evals.log" | sed 's/^{ //' | paste -sd ' '; }
btns() { grep '^BUTTON' "$H/cmds.txt" | sed 's/.*mode = "maximized".*/maximize/; s/.*mode = "fullscreen".*/fullscreen/; s/.*window\.close().*/close/; s/.*window\.float(.*/float/' | paste -sd,; }
agree() {  # toggle's JSON and general.lua's rules agree on every open window
    python3 "$here/agree.py" "$H/last.json" "$H/effective.json" "$FAKE_CLIENTS"
}

echo "S1 New account: defaults only"
new_home s1; t json; lua_state
check "no Lua errors" ! grep -q '^ERROR' "$H/cmds.txt"
check "one rules eval (order holds)" test "$(grep -c window_rule "$H/evals.log")" = 1
check "Ghostty bar by default" test "$(eff 'com.mitchellh.ghostty | ~/code')" = bar
check "Wallpapers no bar by default (its own buttons, its own app id)" test "$(eff 'com.onitsoga.OniBlue.Wallpapers | Wallpapers')" = nobar
check "another Quickshell window plain Auto" test "$(eff 'org.quickshell | Browser picker')" = auto
check "DMS Settings no bar" test "$(eff 'dev.duxlabs.shell | Settings')" = nobar
check "Firefox plain Auto" test "$(eff 'org.mozilla.firefox | Mozilla Firefox')" = auto
check "tab and rules agree" agree
check "last-used window is Ghostty" test "$(jq -r '.windows[0].class + " " + (.windows[0].last|tostring)' "$H/last.json")" = "com.mitchellh.ghostty true"
check "Firefox grouped (2 windows)" test "$(jq -r '.windows[] | select(.class=="org.mozilla.firefox") | .count' "$H/last.json")" = 2
check "org.quickshell listed per title" test "$(jq '[.windows[] | select(.class=="org.quickshell")] | length' "$H/last.json")" = 2
check "default buttons close, maximize, float" test "$(grep -c '^BUTTON' "$H/cmds.txt")" = 3
check "buttons on the right" test "$(style_line)" = 'enabled = true bar_buttons_alignment = "right"'
check "nothing saved" test "$(jq '.saved | length' "$H/last.json")" = 0

echo "S2 Two title bars on Firefox: Hide it, then Undo"
new_home s2; t set org.mozilla.firefox nobar; lua_state
check "file line" grep -qxP 'org\.mozilla\.firefox\tnobar' "$H/.config/hypr/hyprbars-user.txt"
check "applied at once (reload)" grep -qx reload "$FAKE_LOG"
check "both Firefox windows lose the bar" test "$(eff 'org.mozilla.firefox | Mozilla Firefox')$(eff 'org.mozilla.firefox | Library')" = nobarnobar
check "tab and rules agree" agree
check "saved shows open" test "$(jq -r '.saved[0].open' "$H/last.json")" = true
t set org.mozilla.firefox auto; lua_state
check "undo removes the line" ! grep -q firefox "$H/.config/hypr/hyprbars-user.txt"
check "back to Auto" test "$(eff 'org.mozilla.firefox | Mozilla Firefox')" = auto

echo "S3 No bar on an X11 game (class with _ and a title with quotes)"
new_home s3; t set steam_app_1091500 bar; lua_state
check "bar on" test "$(eff $'steam_app_1091500 | Bob\'s "notes" \\ é 日本')" = bar
check "no RE2-breaking escapes" test "$(jq '.bad_regex | length' "$H/effective.json")" = 0
check "tab and rules agree" agree

echo "S4 Shared class: hide only Wallpapers"
new_home s4; t set org.quickshell nobar Wallpapers; lua_state
check "file line has the title" grep -qxP 'org\.quickshell\tnobar\tWallpapers' "$H/.config/hypr/hyprbars-user.txt"
check "Wallpapers no bar" test "$(eff 'org.quickshell | Wallpapers')" = nobar
check "Browser picker stays Auto" test "$(eff 'org.quickshell | Browser picker')" = auto
check "tab and rules agree" agree

echo "S5 Old two-column file (people have these)"
new_home s5
printf '%s\n' '# class<TAB>bar or nobar. Missing line = Auto (a bar only if the app draws none).' $'com.mitchellh.ghostty\tbar' $'org.quickshell\tnobar' $'XTerm\tnobar ' > "$H/.config/hypr/hyprbars-user.txt"
t json; lua_state
check "class-wide org.quickshell beats our title defaults" test "$(eff 'org.quickshell | Wallpapers')$(eff 'org.quickshell | Browser picker')" = nobarnobar
check "trailing space still read" test "$(eff 'XTerm | xterm')" = nobar
check "tab shows Wallpapers as Hide (from the app line)" test "$(jq -r '.windows[] | select(.title=="Wallpapers") | .result + " " + .inherited' "$H/last.json")" = "nobar nobar"
check "tab and rules agree" agree
t set org.quickshell bar Wallpapers; lua_state
check "a title line beats the class line" test "$(eff 'org.quickshell | Wallpapers')$(eff 'org.quickshell | Browser picker')" = barnobar
check "old lines kept" test "$(grep -c $'\t' "$H/.config/hypr/hyprbars-user.txt")" = 4
check "tab and rules agree" agree

echo "S6 All windows: Off, On for all, Auto"
new_home s6; t set org.gnome.Nautilus nobar; t global off; lua_state
check "Off: enabled false" test "$(style_line)" = 'enabled = false bar_buttons_alignment = "right"'
check "Off keeps app choices" grep -q Nautilus "$H/.config/hypr/hyprbars-user.txt"
check "tab says off" test "$(jq -r .global "$H/last.json")" = off
t global all; lua_state
check "On for all: catch-all first" test "$(head -1 "$H/rules.tsv" | cut -f1,2,4)" = $'hyprbars-all\t.*\tfalse'
check "On for all: Firefox gets a bar" test "$(eff 'org.mozilla.firefox | Mozilla Firefox')" = bar
check "On for all: your Hide still wins" test "$(eff 'org.gnome.Nautilus | Home')" = nobar
check "On for all: DMS still none" test "$(eff 'dev.duxlabs.shell | Settings')" = nobar
check "enabled true again" test "$(style_line)" = 'enabled = true bar_buttons_alignment = "right"'
t global auto; lua_state
check "Auto: no catch-all" ! grep -q hyprbars-all "$H/rules.tsv"
t global on
check "old 'on' = auto" test "$(jq -r .global "$H/last.json")" = auto
printf 'enabled=0\n' > "$H/.config/hypr/hyprbars-style.txt"; t json; lua_state
check "old style file (enabled=0) read" test "$(jq -r .global "$H/last.json") $(style_line)" = 'off enabled = false bar_buttons_alignment = "right"'

echo "S7 Buttons: order, always on the right, old float line"
new_home s7; t buttons fullscreen,close; lua_state
check "order saved" test "$(grep -v '^#' "$H/.config/hypr/hyprbars-buttons.txt" | cut -f2 | paste -sd,)" = fullscreen,close
check "Lua adds them in order" test "$(btns)" = fullscreen,close
printf 'side=left\n' > "$H/.config/hypr/hyprbars-style.txt"; lua_state
check "an old side=left is ignored: right" test "$(style_line)" = 'enabled = true bar_buttons_alignment = "right"'
check "no side command" bash -c "! '$TOGGLE' side left >/dev/null 2>&1"
check "no side in the tab's JSON" test "$(jq 'has("side")' "$H/last.json")" = false
t button-remove fullscreen; t button-add maximize
check "remove then add" test "$(jq -r '.buttons | join(",")' "$H/last.json")" = close,maximize
t buttons ""; lua_state
check "no buttons at all" test "$(grep -c '^BUTTON' "$H/cmds.txt")" = 0
printf '%s\n' $'×\tclose' $'⇱\tfloat' $'+\tmaximize' > "$H/.config/hypr/hyprbars-buttons.txt"; t json; lua_state
check "a float line is kept (tab and Lua)" test "$(jq -r '.buttons | join(",")' "$H/last.json") $(grep -c '^BUTTON' "$H/cmds.txt")" = "close,float,maximize 3"
t buttons close,close,bogus,maximize
check "repeats and unknown ids dropped" test "$(jq -r '.buttons | join(",")' "$H/last.json")" = close,maximize

echo "S8 Reset all, then Undo"
new_home s8; t set org.mozilla.firefox nobar; t set XTerm bar; t set org.quickshell nobar Wallpapers
before=$(grep -v '^#' "$H/.config/hypr/hyprbars-user.txt" | sort)
t reset; lua_state
check "reset leaves only comments" test "$(grep -vc '^#' "$H/.config/hypr/hyprbars-user.txt")" = 0
check "Ghostty keeps its bar after reset" test "$(eff 'com.mitchellh.ghostty | ~/code')" = bar
t set-many org.mozilla.firefox nobar "" XTerm bar "" org.quickshell nobar Wallpapers
check "undo puts every line back" test "$(grep -v '^#' "$H/.config/hypr/hyprbars-user.txt" | sort)" = "$before"

echo "S9 A closed or uninstalled app stays listed"
new_home s9; t set org.gimp.GIMP nobar
check "saved, not open" test "$(jq -r '.saved[] | select(.class=="org.gimp.GIMP") | .open' "$H/last.json")" = false
t set org.gimp.GIMP auto
check "Reset removes it" test "$(jq '.saved | length' "$H/last.json")" = 0

echo "S10 XDG_CONFIG_HOME"
new_home s10; mkdir -p "$H/xdg/hypr"; export XDG_CONFIG_HOME="$H/xdg"; t set XTerm nobar; lua_state
check "files in XDG_CONFIG_HOME" test -s "$H/xdg/hypr/hyprbars-user.txt"
check "Lua reads them there" test "$(eff 'XTerm | xterm') $(style_line)" = 'nobar enabled = true bar_buttons_alignment = "right"'
export XDG_CONFIG_HOME=""; t set XTerm bar
check "empty XDG_CONFIG_HOME = ~/.config" grep -qP '^XTerm\tbar$' "$H/.config/hypr/hyprbars-user.txt"
unset XDG_CONFIG_HOME

echo "S11 DMS Settings → Theme → Title bars off"
new_home s11; echo '{"floatingWindowTitleBars": false}' > "$H/.config/dms/settings.json"; t json; lua_state
check "DMS Settings gets our bar" test "$(eff 'dev.duxlabs.shell | Settings')" = bar
check "tab and rules agree" agree

echo "S12 Bad input"
new_home s12
check "bad mode refused" bash -c "! '$TOGGLE' set XTerm maybe >/dev/null 2>&1"
check "no class refused" bash -c "! '$TOGGLE' set '' bar >/dev/null 2>&1"
check "unknown command refused" bash -c "! '$TOGGLE' frobnicate >/dev/null 2>&1"
check "file unchanged" test "$(grep -vc '^#' "$H/.config/hypr/hyprbars-user.txt")" = 0
FAKE_CLIENTS=/nonexistent t json
check "no Hyprland: still JSON" test "$(jq '.windows | length' "$H/last.json")" = 0
printf 'garbage line\n\tbar\nXTerm\tBAR\n' >> "$H/.config/hypr/hyprbars-user.txt"; t json; lua_state
check "junk lines ignored by both" test "$(jq '.saved | length' "$H/last.json") $(grep -c hyprbars-user "$H/rules.tsv")" = "0 0"

echo "S13 No arguments: opens DMS → Title bars (the old Zenity screens are gone)"
new_home s13; before=$(cat "$H/.config/hypr/hyprbars-user.txt" 2>/dev/null)
"$TOGGLE" >/dev/null 2>&1
check "opened the tab" test "$(grep '^dms' "$FAKE_LOG" | paste -sd '|')" = 'dms ipc call dash open plugin_titleBars'
check "changed nothing" test "$(cat "$H/.config/hypr/hyprbars-user.txt" 2>/dev/null)" = "$before"
check "no Zenity left" bash -c "! grep -qi zenity '$TOGGLE'"

echo "S14 Click a window"
new_home s14; FAKE_BOXES="$H/boxes" FAKE_PICK=0x2 "$TOGGLE" pick
check "dash closed, then opened on the tab" test "$(grep '^dms' "$FAKE_LOG" | paste -sd '|')" = 'dms ipc call dash close|dms ipc call dash open plugin_titleBars'
check "picked window focused" grep -q 'address:0x2' "$FAKE_LOG"
check "only windows on the shown workspace" test "$(grep -c . "$H/boxes")" = 7
check "floating windows offered first" test "$(head -1 "$H/boxes" | awk '{print $3}')" = 0x6
: > "$FAKE_LOG"; FAKE_BOXES="$H/boxes" FAKE_PICK=cancel "$TOGGLE" pick
check "Esc: nothing focused, tab back" test "$(grep -c address "$FAKE_LOG") $(grep -c 'dash open' "$FAKE_LOG")" = "0 1"

echo "S15 Apps' own title bars follow (GNOME button-layout)"
new_home s15; KEY="gsettings set org.gnome.desktop.wm.preferences button-layout"
printf 'side=left\n' > "$H/.config/hypr/hyprbars-style.txt"
: > "$FAKE_LOG"; "$TOGGLE" buttons fullscreen,maximize,close >/dev/null
check "always right, even with an old side=left" grep -qx "$KEY appmenu:close,maximize" "$FAKE_LOG"
: > "$FAKE_LOG"; "$TOGGLE" button-remove maximize >/dev/null
check "right, close only" grep -qx "$KEY appmenu:close" "$FAKE_LOG"
: > "$FAKE_LOG"; "$TOGGLE" buttons close,maximize,float >/dev/null
check "our default: the system's again (reset, not written)" grep -qx "gsettings reset org.gnome.desktop.wm.preferences button-layout" "$FAKE_LOG"
check "the system default is that layout" grep -qx "button-layout='appmenu:maximize,close'" "$here/../../system_files/usr/share/glib-2.0/schemas/90_oni-blue.gschema.override"

echo; echo "passed $pass, failed $fail"; [ "$fail" = 0 ]
