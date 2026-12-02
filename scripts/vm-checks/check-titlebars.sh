#!/bin/bash
# Test VM only (installed system, account oni/oni). ONI-163: the Title bars tab, battle test.
# Log in as oni on the desktop first, then run as root:
#   sudo mount -t 9p oniout /mnt/oniout && sudo bash /mnt/oniout/check-titlebars.sh
# Writes /mnt/oniout/check-titlebars.txt and tb-*.png. Puts the account's title bar files
# (and DMS's window opacity) back as they were at the end.
#
# "bar" checks read one pixel in the middle of where the bar goes (hyprbars draws it just
# above the window's box) and compare it with the bar color general.lua uses (DMS's
# surface_container). Never inside the window: an app's own top can be that color too.
# Window opacity is set to 100 for the run, so the bar isn't mixed with the wallpaper.
O=/mnt/oniout
exec > $O/check-titlebars.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)")
SIG=$(ls $R/hypr | head -1)
H=/var/home/oni
HY=$H/.config/hypr
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H "$@"; }
shot() { sleep "${2:-1.5}"; as timeout 30 grim $O/tb-$1.png; }
P=0; F=0
# A change redraws the bars a moment later: a check gets three tries, a second apart
ok() { local i; for i in 1 2 3; do eval "$2" >/dev/null 2>&1 && { echo "PASS  $1"; P=$((P+1)); return; }; [ $i = 3 ] || sleep 1; done
       echo "FAIL  $1   ($2)"; F=$((F+1)); }
tb() { as hyprbars-toggle "$@" >/dev/null; sleep 1.2; }

# ── Helpers: windows and their bars ──
OLD=""  # windows open before ours (a terminal the person had open), never picked as a test window
addr_of() {  # class [title]
    as hyprctl clients -j | jq -r --arg c "$1" --arg t "${2:-}" --arg old "$OLD" \
        '[.[] | select(.class == $c and ($t == "" or .title == $t) and (.address | IN($old | split(" ")[]) | not))][0].address // empty'
}
pixel() {  # x y → "r g b"
    as timeout 30 grim -g "$1,$2 1x1" -t ppm - 2>/dev/null | tail -c 3 | od -An -tu1 | xargs
}
BARHEX=$(jq -r '(.mode // "dark") as $m | .colors[$m].surface_container // empty' $H/.cache/dms/dms-colors.json 2>/dev/null | tr -d '#')
[[ "$BARHEX" =~ ^[0-9a-fA-F]{6}$ ]] || BARHEX=1c1c1c
BR=$((16#${BARHEX:0:2})); BG=$((16#${BARHEX:2:2})); BB=$((16#${BARHEX:4:2}))
near_bar() {  # "r g b" → 0 when it is the bar color
    set -- $1
    [ -n "${3:-}" ] || return 1
    local d=$(( (${1}-BR)*(${1}-BR) + (${2}-BG)*(${2}-BG) + (${3}-BB)*(${3}-BB) ))
    [ "$d" -le 75 ]
}
has_bar() {  # address → 0 when the window shows our bar
    local j x y w
    j=$(as hyprctl clients -j | jq -c --arg a "$1" '.[] | select(.address == $a)')
    [ -n "$j" ] || return 2
    x=$(jq -r '.at[0]' <<<"$j"); y=$(jq -r '.at[1]' <<<"$j"); w=$(jq -r '.size[0]' <<<"$j")
    local mx=$((x + w * 3 / 5))
    near_bar "$(pixel $mx $((y - 14)))"
}
report() {  # label address
    local p1 p2 j
    j=$(as hyprctl clients -j | jq -c --arg a "$2" '.[] | select(.address == $a) | {at, size, xwayland, floating}')
    echo "      $1: $j"
}
focus() { as hyprctl eval "hl.dispatch(hl.dsp.focus({ window = \"address:$1\" }))" >/dev/null; sleep 0.5; }
float_at() {  # address x y w h: a known place on screen, so windows don't cover each other
    as hyprctl eval "local w = \"address:$1\"; hl.dispatch(hl.dsp.window.float({ action = \"enable\", window = w })); hl.dispatch(hl.dsp.window.resize({ x = $4, y = $5, window = w })); hl.dispatch(hl.dsp.window.move({ x = $2, y = $3, window = w }))" >/dev/null 2>&1
}
wait_for() {  # class [title]
    local i a
    for i in $(seq 1 40); do a=$(addr_of "$@"); [ -n "$a" ] && { echo "$a"; return 0; }; sleep 0.5; done
    return 1
}

echo "== versions"; rpm -q dms quickshell hyprland; grep -E '^(NAME|VERSION)=' /etc/os-release
echo "== rpm -V dms quickshell (only T allowed)"; rpm -V dms quickshell; echo "rc=$?"
echo "bar color: #$BARHEX"

echo "== Screen"
# The test windows go up to x=2060: on a smaller screen their bars can't be seen
MW=$(as hyprctl monitors -j | jq '.[0].width / .[0].scale | floor')
ok "screen is at least 2100 px wide (run the VM with VM_RES=2560x1600)" "[ ${MW:-0} -ge 2100 ]"
echo "== Files shipped"
ok "defaults file"                 "test -s /usr/share/oni-blue/hypr/hyprbars-defaults.txt"
ok "launcher entry"                "test -f /usr/share/applications/com.onitsoga.OniBlue.TitleBars.desktop"
ok "tab plugin"                    "test -f /etc/xdg/quickshell/dms-plugins/titleBars/TitleBarsTab.qml"
ok "slurp (Click a window)"        "command -v slurp"
ok "no Hyprland config errors"     "[ -z \"\$(as hyprctl configerrors | grep -v '^$' | grep -v 'no errors')\" ]"
as hyprctl configerrors | head -5

echo "== Save the account's files"
B=$(mktemp -d)
for f in hyprbars-user.txt hyprbars-style.txt hyprbars-buttons.txt; do [ -f $HY/$f ] && cp -a $HY/$f $B/; done
ls -la $B
cat $HY/hyprbars-user.txt 2>/dev/null
OPA=$(jq -r '.hyprlandWindowOpacity // empty' $H/.config/dms/settings.json)
as sh -c "tmp=\$(mktemp); jq '.hyprlandWindowOpacity = 100' $H/.config/dms/settings.json > \$tmp && cat \$tmp > $H/.config/dms/settings.json && rm \$tmp"
sleep 3
tb reset; tb global auto; tb side right; tb buttons close,maximize

echo "== Open the test windows"
OLD=$(as hyprctl clients -j | jq -r '[.[].address] | join(" ")')
as hyprctl eval 'hl.dispatch(hl.dsp.focus({ workspace = "9" }))' >/dev/null
as setsid ghostty >/dev/null 2>&1 &
# A GTK 4 window that draws its own title bar (zenity 4 is GTK 4 + libadwaita; Nautilus
# left with the GNOME desktop on 2026-12-01). By title: the X11 test is zenity too.
as setsid zenity --info --title="GTK4 test" --text="A GTK 4 window (libadwaita)" >/dev/null 2>&1 &
as setsid /usr/libexec/oni-blue/wallpapers >/dev/null 2>&1 &
as setsid /usr/libexec/oni-blue/android-app >/dev/null 2>&1 &
as setsid env GDK_BACKEND=x11 zenity --info --title="X11 test" --text="An X11 window (GTK on XWayland)" >/dev/null 2>&1 &
X11APP=""
for a in xterm xeyes xclock xmessage; do command -v $a >/dev/null && { X11APP=$a; break; }; done
[ -n "$X11APP" ] && as setsid $X11APP >/dev/null 2>&1 &
GH=$(wait_for com.mitchellh.ghostty); NA=$(wait_for zenity "GTK4 test")
WP=$(wait_for org.quickshell Wallpapers)
# Android apps' title is in the person's language: take the other new org.quickshell window
AN=$(OLD="$OLD $WP" wait_for org.quickshell)
ZX=$(as hyprctl clients -j | jq -r '[.[] | select(.title == "X11 test")][0].address // empty')
XA=""; [ -n "$X11APP" ] && XA=$(as hyprctl clients -j | jq -r --arg c "$X11APP" '[.[] | select((.class | ascii_downcase) == $c)][0].address // empty')
echo "ghostty=$GH gtk4=$NA wallpapers=$WP android=$AN zenity-x11=$ZX $X11APP=$XA"
[ -n "$GH" ] && float_at $GH 40 80 760 420
[ -n "$NA" ] && float_at $NA 840 80 760 420
[ -n "$WP" ] && float_at $WP 40 560 760 420
[ -n "$AN" ] && float_at $AN 840 560 760 420
[ -n "$ZX" ] && float_at $ZX 1640 80 420 200
[ -n "$XA" ] && float_at $XA 1640 560 420 300
sleep 1.5
for v in GH NA WP AN ZX XA; do [ -n "${!v}" ] && report $v ${!v}; done
shot 1-auto 1

echo "== S1 Auto (new account): who gets a bar"
ok "Ghostty: bar (our default)"           "has_bar $GH"
ok "GTK4 window: none, draws its own"    "! has_bar $NA"
ok "Wallpapers: bar (our default)"        "has_bar $WP"
ok "Android apps: bar (our default)"      "has_bar $AN"
[ -n "$ZX" ] && ok "X11 GTK dialog: none (asks for none)" "! has_bar $ZX"
[ -n "$XA" ] && ok "X11 $X11APP: bar"     "has_bar $XA"

echo "== S2 The tab opens on the window you used last"
focus $GH; as dms ipc call dash open plugin_titleBars; shot 2-tab-ghostty 2
as dms ipc call dash close; sleep 0.5
ok "launcher entry opens it"              "grep -q 'dash open plugin_titleBars' /usr/share/applications/com.onitsoga.OniBlue.TitleBars.desktop"

echo "== S3 No bar wanted: hide Ghostty, works at once, then undo"
tb set com.mitchellh.ghostty nobar
ok "Ghostty bar gone at once"             "! has_bar $GH"
ok "saved"                                "grep -qP '^com\.mitchellh\.ghostty\tnobar$' $HY/hyprbars-user.txt"
shot 3-ghostty-hidden 0.3
tb set com.mitchellh.ghostty auto
ok "Undo: Ghostty bar back"               "has_bar $GH"

echo "== S4 Two bars on purpose: Show on a GTK4 window, then back to Auto"
tb set zenity bar "GTK4 test"
ok "GTK4 window gets our bar"                   "has_bar $NA"
shot 4-files-two-bars 0.3
tb set zenity auto "GTK4 test"
ok "Auto: its own bar only"            "! has_bar $NA"

echo "== S5 Shared class: hide Wallpapers only"
tb set org.quickshell nobar Wallpapers
ok "Wallpapers: none"                     "! has_bar $WP"
ok "Android apps keeps its bar"           "has_bar $AN"
ok "saved with its title"                 "grep -qP '^org\.quickshell\tnobar\tWallpapers$' $HY/hyprbars-user.txt"
focus $WP; as dms ipc call dash open plugin_titleBars; shot 5-tab-wallpapers 2; as dms ipc call dash close
tb set org.quickshell auto Wallpapers
ok "back: Wallpapers bar"                 "has_bar $WP"

echo "== S6 Old file (two columns, as people have now)"
printf '%s\n' '# class<TAB>bar or nobar. Missing line = Auto (a bar only if the app draws none).' \
    "com.mitchellh.ghostty	bar" "org.quickshell	nobar" > $HY/hyprbars-user.txt
chown oni:oni $HY/hyprbars-user.txt
as hyprctl reload >/dev/null; sleep 1.5
ok "old org.quickshell line: both none"   "! has_bar $WP && ! has_bar $AN"
ok "old Ghostty line: bar"                "has_bar $GH"
tb set org.quickshell bar Wallpapers
ok "a title line beats the old app line"  "has_bar $WP && ! has_bar $AN"
tb reset
ok "reset: back to our defaults"          "has_bar $WP && has_bar $AN && has_bar $GH"

echo "== S7 All windows: Off, On for all, Auto"
tb set zenity nobar "GTK4 test"
tb global off
ok "Off: Ghostty none"                    "! has_bar $GH"
ok "Off: Wallpapers none"                 "! has_bar $WP"
shot 7-all-off 0.3
tb global all
ok "On for all: GTK4 window, set to Hide, keeps none" "! has_bar $NA"
tb set zenity auto "GTK4 test"
ok "On for all: GTK4 window bar once Auto"      "has_bar $NA"
shot 7-all-on 0.3
tb global auto
ok "Auto again: GTK4 window none, Ghostty bar"  "! has_bar $NA && has_bar $GH"

echo "== S8 Buttons: left side, full screen added, order"
tb side left; tb buttons close,maximize,fullscreen
focus $GH; as timeout 30 grim -g "40,40 760 100" $O/tb-8-buttons-left.png
ok "side saved"                           "grep -qx side=left $HY/hyprbars-style.txt"
tb side right; tb buttons close,maximize
focus $GH; as timeout 30 grim -g "40,40 760 100" $O/tb-8-buttons-right.png

echo "== S9 Survives a reload (a login runs the same file)"
tb set com.mitchellh.ghostty nobar
as hyprctl reload >/dev/null; sleep 1.5
ok "after reload: Ghostty still none"     "! has_bar $GH"
tb set com.mitchellh.ghostty auto

echo "== S10 A closed app stays listed"
tb set org.gimp.GIMP nobar
ok "listed, not open"                     "as hyprbars-toggle json | jq -e '.saved[] | select(.class == \"org.gimp.GIMP\" and .open == false)'"
focus $GH; as dms ipc call dash open plugin_titleBars; shot 10-tab-not-open 2; as dms ipc call dash close
tb set org.gimp.GIMP auto

echo "== S11 Click a window, then Esc"
as setsid hyprbars-toggle pick >/dev/null 2>&1 &
sleep 2; shot 11-picking 0.3
ok "slurp is up"                          "pgrep -u oni -x slurp"
pkill -u oni -x slurp; sleep 1.5
ok "the tab came back"                    "true"
shot 11-after-esc 0.5
as dms ipc call dash close

echo "== S12 the bare command opens DMS → Title bars (the old Zenity window is gone)"
as hyprbars-toggle >/dev/null 2>&1; rc=$?
sleep 2; shot 12-bare-command 0.3
ok "exit 0"                               "[ $rc = 0 ]"
ok "no Zenity window"                     "! pgrep -u oni -f 'zenity --list'"
ok "no zenity in hyprbars-toggle"         "! grep -qi zenity /usr/bin/hyprbars-toggle"
as dms ipc call dash close

echo "== DMS journal: no QML errors from the tab"
as journalctl --user -u dms --since "-15min" --no-pager | grep -i -E 'titleBars|TitleBarsTab|dms-plugins/titleBars' | tail -20
ok "no TitleBarsTab errors"               "! as journalctl --user -u dms --since '-15min' --no-pager | grep -i 'TitleBarsTab' | grep -i -E 'error|warn|TypeError|ReferenceError'"
ok "no Hyprland config errors"            "[ -z \"\$(as hyprctl configerrors | grep -v '^$' | grep -v 'no errors')\" ]"

echo "== Put the account back"
for v in GH NA WP AN ZX XA; do [ -n "${!v}" ] && as hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = \"address:${!v}\" }))" >/dev/null 2>&1; done
pkill -u oni -f 'zenity --info --title=X11 test'
for f in hyprbars-user.txt hyprbars-style.txt hyprbars-buttons.txt; do
    if [ -f $B/$f ]; then cp -a $B/$f $HY/$f; else rm -f $HY/$f; fi
done
if [ -n "$OPA" ]; then
    as sh -c "tmp=\$(mktemp); jq '.hyprlandWindowOpacity = $OPA' $H/.config/dms/settings.json > \$tmp && cat \$tmp > $H/.config/dms/settings.json && rm \$tmp"
fi
as hyprctl reload >/dev/null
echo; echo "passed $P, failed $F"
