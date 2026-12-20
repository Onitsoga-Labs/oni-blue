#!/bin/bash
# Test VM only (account oni/oni). Card ONI-128, Oni Blue's launcher (oniLauncher).
# Run as root while oni is logged in to the desktop:  sudo bash /mnt/oniout/check-launcher.sh
# Writes /mnt/oniout/check-launcher.txt and launcher-*.png screenshots next to it.
# Each check prints PASS or FAIL; the summary is at the end.
O=/mnt/oniout
exec > $O/check-launcher.txt 2>&1
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? 2>/dev/null | head -1)")
H=/var/home/oni
HIS=$(ls $R/hypr 2>/dev/null | head -1)
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$HIS XDG_CURRENT_DESKTOP=Hyprland DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$H PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
pass=0; fail=0
ok() { echo "PASS  $*"; pass=$((pass + 1)); }
bad() { echo "FAIL  $*"; fail=$((fail + 1)); }
check() { local what=$1; shift; if "$@"; then ok "$what"; else bad "$what"; fi; }
st() { as dms ipc call oniLauncher status 2>/dev/null; }
field() { st | jq -r ".$1" 2>/dev/null; }
layers() { as hyprctl layers -j 2>/dev/null | jq -r '.. | .namespace? // empty' | sort -u | tr '\n' ' '; }
shot() { as timeout 30 grim "$O/launcher-$1.png" && echo "  screenshot launcher-$1.png"; }
closeall() { as oni-launcher close >/dev/null 2>&1; as dms ipc call spotlight close >/dev/null 2>&1; sleep 0.6; }
# Real key presses (uinput): Hyprland runs no binds for wtype's virtual keyboard
key() { python3 $O/press.py "$@"; sleep 1.2; }
# Windows keys (Presets) give Win+Space to the keyboard layout, as Windows does; Win+S opens search
if [ "$(as /usr/libexec/oni-blue/presets status 2>/dev/null | jq -r '.state.keys')" = windows ]; then LK=super+s; LN="Win+S"; else LK=super+space; LN="Super+Space"; fi
binds=$H/.config/hypr/dms/binds.lua
dmsset=$H/.config/dms/settings.json

echo "== versions"
rpm -q dms quickshell hyprland 2>&1
date
echo "session: wayland=$W hypr=$HIS"

echo
echo "== 1. DMS is unchanged"
v=$(rpm -V dms dms-cli dux-qt-runtime quickshell 2>&1)
echo "$v"
check "rpm -V dms dms-cli dux-qt-runtime quickshell: nothing but timestamps" sh -c "! printf '%s\n' \"\$1\" | grep -E '^[^ ]*[S5M]' >/dev/null" _ "$v"

echo
echo "== 2. Files in the image"
for f in plugin.json LauncherDaemon.qml LauncherWidget.qml LauncherSettings.qml DmsBridge.qml LauncherModel.qml LauncherPanel.qml LauncherWindow.qml Model.js Calc.js; do
    test -f /etc/xdg/quickshell/dms-plugins/oniLauncher/$f || bad "missing $f"
done
check "oni-launcher is executable" test -x /usr/bin/oni-launcher
check "gesture 'launcher' calls oni-launcher" grep -q 'launcher *= run("oni-launcher open")' /usr/share/oni-blue/hypr/gestures.lua
check "skel: dock uses our button, DMS's switched off" jq -e '.dockConfigs[0].launcherEnabled == false and any(.dockConfigs[0].widgets[]; .widgetId == "oniLauncher")' /etc/skel/.config/dms/settings.json
check "skel: plugin on, web search off" jq -e '.oniLauncher.enabled == true and .oniLauncher.webOn == false' /etc/skel/.config/dms/plugin_settings.json

echo
echo "== 3. This account"
echo "plugin setting: $(jq -c '.oniLauncher // "none"' $H/.config/dms/plugin_settings.json 2>&1)"
grep -n 'Super_L\|"SUPER + SPACE"\|"SUPER + R"\|"SUPER + period"' $binds
if [ "$(st | jq -r .takeOver 2>/dev/null)" != true ]; then
    echo "The launcher isn't on for oni (an account from before it): running ujust launcher oni"
    as ujust launcher oni
    sleep 3
fi
echo "status: $(st)"
answers() { [ -n "$(st)" ]; }
check "plugin answers on IPC (dms ipc call oniLauncher status)" answers
check "dock shows our button" [ "$(field dock)" = oni ]
check "web search is off" [ "$(field webSearch)" = false ]

echo
echo "== 4. The plugin loads with no QML errors"
as journalctl --user -u dms -b --no-pager 2>/dev/null | grep -iE 'oniLauncher' | tail -40
errs=$(as journalctl --user -u dms -b --no-pager 2>/dev/null | grep -iE 'oniLauncher.*(error|warn|TypeError|ReferenceError|is not a type|unavailable|Binding loop)' | grep -v 'oniLauncher_state.json failed: File does not exist')
check "no QML errors or binding loops for oniLauncher in journalctl --user -u dms" [ -z "$errs" ]

echo
echo "== 5. Keys and ways in open ours"
closeall
echo "layers before: $(layers)"
key $LK
echo "after $LN: $(st)"; echo "layers: $(layers)"
check "$LN opens ours" [ "$(field open)" = true ]
shot super-space
key esc
check "Esc closes it" [ "$(field open)" = false ]

# Super alone opens nothing (owner, 2026-12-03): Super+Space is the launcher
key super
echo "after Super tap: $(st)"
check "Super tap opens nothing" [ "$(field open)" = false ]

in_mode() { [ "$(field open)" = true ] && st | jq -e --arg m "$1" '.mode | startswith($m)' >/dev/null; }
if [ "$(as /usr/libexec/oni-blue/presets status 2>/dev/null | jq -r '.state.cmdCopy')" = true ]; then
    # ⌘ for copy and paste (Presets): ⌘R and ⌘. go to the app, as on a Mac
    echo "  ⌘ copy is on: Super+R and Super+. belong to the app"
    check "Super+R sends Ctrl+R to the app (⌘ copy)" grep -q '"SUPER + R".*cmd-key r"' $H/.config/hypr/dms/binds-user.lua
    check "Super+. sends Ctrl+. to the app (⌘ copy)" grep -q '"SUPER + period".*cmd-key send CTRL period' $H/.config/hypr/dms/binds-user.lua
else
key super+r
echo "after Super+R: $(st)"
check "Super+R opens ours in Run" in_mode run:run
key esc; key esc; closeall

key super+period
echo "after Super+.: $(st)"
check "Super+. opens ours in Emoji" in_mode dms:
shot emoji
closeall
fi

as oni-launcher open
sleep 1
check "oni-launcher open (the gesture's command) opens ours" [ "$(field open)" = true ]
closeall

echo "-- a search, the calculator and the details pane"
as oni-launcher open; sleep 1; as wtype "te"; sleep 2; shot search
as wtype -k BackSpace -k BackSpace; as wtype "12*4+5%"; sleep 1.5; shot calc
closeall

echo "-- the dock button: our widget is in the dock, DMS's button is off"
jq -c '.dockConfigs[] | {id, launcherEnabled, widgets: [.widgets[].widgetId]}' $dmsset
check "dock config: oniLauncher widget on, launcherEnabled false" jq -e 'all(.dockConfigs[]; .launcherEnabled == false and any(.widgets[]; .widgetId == "oniLauncher" and .enabled == true))' $dmsset
as hyprctl layers -j | jq -c '.. | objects | select(.namespace? == "dms:dock") | {x, y, w, h}' 2>/dev/null | head -3
shot dock
echo "  (look at launcher-dock.png: the Oni mark at the left end of the dock, no second button)"

echo
echo "== 6. Fallback: DMS's launcher when ours is off"
cp $H/.config/dms/plugin_settings.json /tmp/ps.bak
as jq '.oniLauncher.takeOver = false' /tmp/ps.bak > /tmp/ps.new && cat /tmp/ps.new > $H/.config/dms/plugin_settings.json
# DMS keeps plugin settings in memory (Settings → Plugins changes them live); a file edit needs a DMS restart
dmsrestart() { as systemctl --user restart dms.service; for i in $(seq 30); do [ -n "$(st)" ] && break; sleep 1; done; sleep 2; }
dmsrestart
echo "takeOver after the file change: $(field takeOver)"
echo "toggle with takeOver off: $(as dms ipc call oniLauncher toggle 2>&1)"
closeall
as oni-launcher toggle; sleep 1.2
echo "layers: $(layers)"
check "takeOver off: ours stays closed" [ "$(field open)" = false ]
shot fallback-takeover-off
closeall
cat /tmp/ps.bak > $H/.config/dms/plugin_settings.json; dmsrestart
check "takeOver back on" [ "$(field takeOver)" = true ]

as dms ipc call plugins disable oniLauncher; sleep 2
echo "IPC with the plugin off: $(as dms ipc call oniLauncher toggle 2>&1)"
as oni-launcher toggle; sleep 1.2
echo "layers: $(layers)"
shot fallback-plugin-off
check "plugin off: oni-launcher still exits 0 (opens DMS's)" as oni-launcher close
closeall
as dms ipc call plugins enable oniLauncher; sleep 3
check "plugin back on" answers

echo
echo "== 7. ujust launcher dms | oni"
cp $binds /tmp/binds.before
as ujust launcher dms
sleep 3
grep -n 'Super_L\|"SUPER + SPACE"\|"SUPER + R"\|"SUPER + period"' $binds
check "dms: the three keys call DMS's spotlight" [ "$(grep -c 'dms ipc call spotlight' $binds)" -ge 3 ]
# Extra keys (Copilot, Search, Calculator, LaunchB) keep oni-launcher: it opens DMS's launcher when ours is off
check "dms: the plugin is off" [ "$(as dms ipc call plugins status oniLauncher 2>&1)" = disabled ]
check "dms: DMS's dock button is back" jq -e 'all(.dockConfigs[]; .launcherEnabled == true and (any(.widgets[]; .widgetId == "oniLauncher") | not))' $dmsset
key $LK
echo "layers after $LN: $(layers)"
shot ujust-dms
closeall
as ujust launcher oni
sleep 3
grep -n 'Super_L\|"SUPER + SPACE"\|"SUPER + R"\|"SUPER + period"' $binds
check "oni: the three keys call oni-launcher" [ "$(grep -c 'oni-launcher' $binds)" -ge 3 ]
check "oni: plugin on, our dock button" [ "$(field dock)" = oni ]
check "oni: only the launcher lines changed (round trip)" diff /tmp/binds.before $binds
key $LK
check "oni: $LN opens ours again" [ "$(field open)" = true ]
closeall

echo "-- a key the person changed stays theirs"
cp $binds /tmp/binds.keep
sed -i 's|hl.bind("SUPER + R", hl.dsp.exec_cmd("oni-launcher run")|hl.bind("SUPER + R", hl.dsp.exec_cmd("my-own-runner")|' $binds
as ujust launcher dms >/dev/null; sleep 2
check "user's Super+R line kept by ujust launcher dms" grep -q 'my-own-runner' $binds
as ujust launcher oni >/dev/null; sleep 2
check "user's Super+R line kept by ujust launcher oni" grep -q 'my-own-runner' $binds
cat /tmp/binds.keep > $H/.config/hypr/dms/binds.lua; as hyprctl reload >/dev/null

echo
echo "== 8. Keybinds list in DMS Settings"
as dms keybinds show hyprland 2>/dev/null | grep -iE 'oni-launcher|Launcher|Emoji|Run' | head -10
echo "  (open DMS Settings -> Keybinds: Super+Space, Super+R and Super+. show with their names)"

echo
echo "== 9. ujust privacy lists web search"
as ujust privacy 2>&1 | grep -i 'web search'
privacy_off() { as ujust privacy 2>&1 | grep -qi 'off  *Launcher web search'; }
check "ujust privacy: launcher web search is off" privacy_off

echo
echo "== 10. Journal after the run"
as journalctl --user -u dms -b --no-pager --since "-10 min" 2>/dev/null | grep -iE 'oniLauncher|LauncherModel|LauncherPanel|DmsBridge' | grep -v 'File does not exist' | tail -30

echo
echo "SUMMARY: $pass passed, $fail failed"
sync
