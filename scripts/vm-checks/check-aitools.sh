#!/bin/bash
# Test VM only (account oni/oni). The AI Tools window on the desktop: it opens from its
# launcher entry as one window, typing finds a tool, Enter then Enter installs
# Claude Code with the installer's lines showing, Open starts it in the terminal, the
# desktop app installs with its maker's own menu entry and keeps it through an update,
# Remove takes both away, Escape twice closes the window. Command lines get no launcher
# entry, and one an older version wrote is deleted. Downloads Claude Code and Claude
# Desktop from their makers (about 300 MB), so it runs only by name:
#   scripts/vm-checks/run.sh aitools
# Files placed in check-aitools/ replace the image's, to test a change without a build
# (/usr goes through a temporary overlay): ai-tools, shell.qml, logos/, translations/.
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
win() { as hyprctl clients -j | jq -c 'map(select(.title == "AI Tools" and .class == "com.onitsoga.OniBlue.AiTools"))'; }
count() { win | jq length; }
key() { as wtype "$@"; sleep 0.4; }
wait_for() { local i; for i in $(seq 1 "${2:-60}"); do eval "$1" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }
front() { as hyprctl dispatch focuswindow "title:^(AI Tools)\$" >/dev/null; sleep 0.5; }
AT=/usr/libexec/oni-blue/ai-tools
APPS=$H/.local/share/applications
OLD=com.onitsoga.OniBlue.AiTools.claude_code

if [ -d $D ]; then    # newer files to try without a build; a leftover folder tests old code
    echo "NOTE  using $(ls $D | tr '\n' ' ')from $D, not the image's (delete it when done)"
    ostree admin unlock >/dev/null 2>&1 || rpm-ostree usroverlay >/dev/null 2>&1
    [ -f $D/ai-tools ] && install -m755 $D/ai-tools $AT
    [ -f $D/shell.qml ] && install -m644 $D/shell.qml /usr/share/oni-blue/ai-tools-app/shell.qml
    [ -d $D/logos ] && mkdir -p /usr/share/oni-blue/ai-tools-app/logos && cp $D/logos/*.svg /usr/share/oni-blue/ai-tools-app/logos/
    [ -d $D/translations ] && cp $D/translations/*.json /usr/share/oni-blue/i18n/translations/
fi

echo "== 0. Clean start"
# A VM left idle locks itself, and the keys below would go into the lock screen
locked() { as dms ipc call lock isLocked 2>/dev/null | grep -qx true; }
if locked; then
    key oni; key -k Return
    ok "unlocked the screen first" "wait_for '! locked' 15"
fi
as $AT remove claude-code >/dev/null 2>&1
pkill -u oni -f ai-tools-app/shell.qml; sleep 1

echo "== 1. From the launcher entry"
as gio launch /usr/share/applications/com.onitsoga.OniBlue.AiTools.desktop >/dev/null 2>&1 &
ok "the window opened" "wait_for '[ \$(count) -eq 1 ]' 20"
sleep 2
note "$(win | jq -c '.[0] | {floating, size, at}')"
ok "it tiles, like other apps (since 2026-12-14)" "[ \"\$(win | jq '.[0].floating')\" = false ]"
ok "the list has Claude's logo" "as $AT list --json | jq -e '.[] | select(.id == \"claude-code\") | .logo | endswith(\"logos/claude-code.svg\")'"
shot 1-open
as /usr/libexec/oni-blue/ai-tools-app; sleep 2
ok "opened again: still one window" "[ \$(count) -eq 1 ]"

echo "== 2. Type a name"
key "claude c"; sleep 1; shot 2-typed

echo "== 3. Enter, Enter: install Claude Code"
key -k Return; key -k Return
sleep 6; shot 3-installing
ok "Claude Code installed (within 5 min)" "wait_for '[ -x $H/.local/bin/claude ]' 300"
sleep 4; shot 4-installed
ok "no launcher entry for the command line" "[ ! -e $APPS/$OLD.desktop ]"

echo "== 4. An entry an older version wrote goes when the list is read"
as mkdir -p $APPS $H/.local/share/icons/hicolor/scalable/apps
as sh -c "printf '[Desktop Entry]\nType=Application\nName=Claude Code\nExec=$AT run claude-code\nIcon=$OLD\nX-Oni-AI-Tools=claude-code\n' > $APPS/$OLD.desktop"
as sh -c "echo '<svg xmlns=\"http://www.w3.org/2000/svg\"/>' > $H/.local/share/icons/hicolor/scalable/apps/$OLD.svg"
as $AT list --json >/dev/null
ok "the old entry and its icon are gone" "[ ! -e $APPS/$OLD.desktop ] && [ ! -e $H/.local/share/icons/hicolor/scalable/apps/$OLD.svg ]"

echo "== 5. Open it from the window"
ok "Claude Desktop came with it (within 5 min)" "wait_for '[ -e $H/.local/share/claude-desktop/current ]' 300"; sleep 2
front
before=$(as hyprctl clients -j | jq -c '[.[].address]')
key -k Escape   # back to the search
key -k Return   # to the first button: Claude Desktop's Open (Install brought it along, after its command line)
key -k Tab; key -k Tab; key -k Tab; key -k Tab   # past its Update, Remove and Details to Claude Code's Open
key -k Return
ok "Claude Code runs (in the terminal)" "wait_for 'pgrep -u oni -x claude' 20"
ok "in the home folder" "[ \"\$(readlink /proc/\$(pgrep -u oni -x claude | head -1)/cwd)\" = $H ]"
sleep 3; shot 5-opened
as hyprctl clients -j | jq -r --argjson b "$before" '.[] | select(.address as $a | $b | index($a) | not) | .pid' | xargs -r kill; sleep 1

echo "== 6. The desktop app, with its progress bar (a second window, started on it)"
pkill -u oni -f ai-tools-app/shell.qml; sleep 1
as env ONI_AI_PICK=claude-code ONI_AI_DO=install:claude-desktop qs -n -p /usr/share/oni-blue/ai-tools-app/shell.qml >/dev/null 2>&1 &
sleep 8; shot 6-app-installing
CD=$H/.local/share/claude-desktop
ok "Claude Desktop installed (within 8 min)" "wait_for '[ -d $CD/current ]' 480"
sleep 4; shot 7-app-installed
CE=$(grep -l "^Exec=.*claude-desktop/current/" $APPS/*.desktop 2>/dev/null | head -1)
note "entry: $CE ($(grep -m1 '^Icon=' "$CE" 2>/dev/null))"
ok "its menu entry is the maker's, pointing at current/" "[ -n \"$CE\" ] && ! grep -q X-Oni-AI-Tools \"$CE\""
ok "with the maker's icon, not one of ours" "! grep -q '^Icon=com.onitsoga' \"$CE\""
ok "sign-ins go to the keyring (entry and launcher)" "grep -q '^Exec=.*--password-store=gnome-libsecret' \"$CE\" && grep -q -- '--password-store=gnome-libsecret' $H/.local/bin/claude-desktop"

echo "== 7. An update keeps that one entry"
v=$(basename "$(readlink $CD/current)"); note "version $v"
as mv $CD/$v $CD/0.0.1; as ln -sfn 0.0.1 $CD/current
as timeout 900 $AT update claude-desktop 2>&1 | tail -2 | sed 's/^/      /'
ok "it updated back to $v" "[ \"\$(basename \$(readlink $CD/current))\" = $v ]"
ok "one entry for it, still starting current/" "[ \$(grep -l 'claude-desktop/current/' $APPS/*.desktop | wc -l) = 1 ] && grep -q '^Exec=.*claude-desktop/current/' \"$CE\""
as sed -i 's/ --password-store=gnome-libsecret//' "$CE"
as timeout 300 $AT update claude-desktop >/dev/null 2>&1
ok "an entry from before the keyring flag gets it at the next update" "grep -q '^Exec=.*--password-store=gnome-libsecret' \"$CE\""
out=$(as timeout 600 $AT update claude-code claude-desktop 2>&1); rc=$?; echo "$out" | tail -4 | sed 's/^/      /'
ok "Update now: Claude Code by its installer, the app checked (both up to date)" "[ $rc = 0 ] && [ -x $H/.local/bin/claude ] && echo \"\$out\" | grep -q 'Claude Code is up to date' && echo \"\$out\" | grep -q 'Claude Desktop .* is up to date'"
ok "the window has Update buttons" "grep -q 'onUpdate: root.start(root.cur, \"update\", p)' /usr/share/oni-blue/ai-tools-app/shell.qml"

echo "== 8. Remove the command line (takes the app too)"
pkill -u oni -f ai-tools-app/shell.qml; sleep 1
as env ONI_AI_PICK=claude-code ONI_AI_DO=remove:claude-code qs -n -p /usr/share/oni-blue/ai-tools-app/shell.qml >/dev/null 2>&1 &
ok "Claude Code removed" "wait_for '[ ! -e $H/.local/bin/claude ]' 120"
ok "Claude Desktop removed with it" "wait_for '[ ! -d $CD/current ]' 60"
ok "its menu entry too" "! grep -l 'claude-desktop/current/' $APPS/*.desktop"
sleep 3; shot 8-removed

echo "== 9. Escape twice closes it"
key -k Escape; key -k Escape; sleep 2
ok "closed" "[ \$(count) -eq 0 ]"
ok "nothing left running" "! pgrep -u oni -f ai-tools-app/shell.qml"
echo; echo "passed $P, failed $F"
