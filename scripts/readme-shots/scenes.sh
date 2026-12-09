#!/bin/bash
# Test VM only, run as root by scripts/readme-shots/run.sh (account oni/oni, its desktop up).
# Sets up each README picture on the real desktop (DMS's own glass: window opacity and
# background blur as a new account has them) and saves it full size in OUT.
#   bash scenes.sh DIR [scene ...]     DIR: this folder as the VM sees it; no scene: all
# Scenes are plain functions below; add one, then its name to ALL and a line in the README.
set -u
DIR="$1"; shift
OUT="$DIR/out"; mkdir -p "$OUT"
exec > "$DIR/scenes.log" 2>&1
RES="${SHOTS_RES:-2560x1600}"; SCALE="${SHOTS_SCALE:-1.6}"
R=/run/user/1000; W=$(basename "$(ls $R/wayland-? | head -1)"); SIG=$(ls -t $R/hypr | head -1)
HOMEDIR=/var/home/oni
as() { sudo -u oni XDG_RUNTIME_DIR=$R WAYLAND_DISPLAY=$W HYPRLAND_INSTANCE_SIGNATURE=$SIG XDG_CURRENT_DESKTOP=Hyprland \
    DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus HOME=$HOMEDIR "$@"; }
dmsc() { as dms ipc call "$@" >/dev/null 2>&1; }
ev() { as hyprctl eval "$1" >/dev/null 2>&1; }
run() { ev "hl.dispatch(hl.dsp.exec_cmd([[$1]]))"; }          # started by Hyprland, as from the launcher
ws() { ev "hl.dispatch(hl.dsp.focus({ workspace = $1 }))"; sleep 0.4; }
clients() { as hyprctl clients -j 2>/dev/null || echo '[]'; }
waitwin() { # waitwin CLASS-REGEX [SECONDS]
    local i; for i in $(seq 1 $(( ${2:-20} * 2 ))); do
        clients | jq -e --arg c "$1" 'any(.[]; .class | test($c))' >/dev/null && return 0; sleep 0.5
    done; echo "  no window $1"; return 1; }
WALLS=$HOMEDIR/Pictures/Wallpapers   # where the installer puts the extras it copies
OB=/usr/share/backgrounds/oni-blue
wall() { case "$1" in oni-blue-*) echo "$OB/${1##*-}/$1.png" ;; *) find "$WALLS" -name "$1.webp" -type f | head -1 ;; esac; }

reset() {   # no windows, no panels, desktop 1
    for p in "launcher close" "oniLauncher close" "dash close" "control-center hide" "settings close" \
             "hypr closeOverview" "notifications close" "clipboard close"; do dmsc $p; done
    # A killed picker still hands its link to the default browser: let that window come, then close it
    pkill -u oni -f "[b]rowser-picker/shell.qml" && sleep 5; pkill -u oni -f "[i]nstaller/shell.qml"; sleep 0.5
    for a in $(clients | jq -r '.[].address'); do ev "hl.dispatch(hl.dsp.window.close({ window = \"address:$a\" }))"; done
    sleep 1.5; ws 1
}
look() {    # look dark|light WALLPAPER: DMS's theme follows the wallpaper's colors
    # One wallpaper per mode: set it once the mode has switched, or it lands on the other mode
    dmsc theme "$1"; sleep 1.5; dmsc wallpaper set "$(wall "$2")"; sleep 4
}
size() { as hyprctl monitors -j | jq -r '.[0] | "\(.width)x\(.height)"'; }
blur() { as hyprctl getoption decoration:blur:size -j | jq -r .int; }
# Hyprland's blur radius counts screen pixels, not scaled ones: at scale 1.6 the glass would
# blur less than on a normal screen and the wallpaper shows through in blotches. So the
# pictures use DMS's radius times the scale (8 -> 13), which looks like the real thing.
BLUR0=""; BLUR=""
screen() {  # full size, no pointer, scaled blur; a Hyprland reload (DMS writes its files) undoes all three
    ev "hl.monitor({ output = \"$(as hyprctl monitors -j | jq -r '.[0].name')\", mode = \"$RES\", position = \"0x0\", scale = $SCALE })"
    ev 'hl.config({ cursor = { invisible = true } })'
    local b; b=$(blur); [ "$b" != "$BLUR" ] && { BLUR0=$b; BLUR=$(awk -v b="$b" -v s="$SCALE" 'BEGIN { printf "%d", b * s + 0.5 }'); }
    ev "hl.config({ decoration = { blur = { size = $BLUR } } })"
}
shot() {
    sleep "${2:-1.5}"
    { [ "$(size)" = "$RES" ] && [ "$(blur)" = "$BLUR" ]; } || { screen; sleep 2.5; }
    [ "$(size)" = "$RES" ] || { echo "  $1: screen is $(size), not $RES; no picture"; return 1; }
    as grim -t png "$OUT/$1.png" && echo "  shot $1"
}

# A floating window (Security, AI Tools) opens centered on the screen as it is then: so the
# screen gets its picture size first, and the window is centered again once it's up
fit() { { [ "$(size)" = "$RES" ] && [ "$(blur)" = "$BLUR" ]; } || { screen; sleep 2.5; }; }
center() { sleep "${1:-5}"; ev 'hl.dispatch(hl.dsp.window.center())'; }

# Pictures/Wallpapers as an install leaves it (oni-install): dark ones in Dark, light in
# Light, colorful ones in Any with a link in Dark and Light, and the styles as the
# Wallpapers app's groups. Tone and style come from the installer's list (run.sh).
walls_like_an_install() {
    local idx="$DIR/wallpapers/index.json" id tone style
    rm -f "$WALLS"/*.webp; as mkdir -p "$WALLS/Dark" "$WALLS/Light" "$WALLS/Any"
    [ -f "$idx" ] || { cp -n "$DIR"/walls/*.webp "$WALLS/Any/"; chown -R oni: "$WALLS"; return; }
    while IFS=$'\t' read -r id tone style; do
        [ -f "$DIR/walls/$id" ] || continue
        case "$tone" in
            any) cp -n "$DIR/walls/$id" "$WALLS/Any/"; ln -sfn "../Any/$id" "$WALLS/Dark/$id"; ln -sfn "../Any/$id" "$WALLS/Light/$id" ;;
            dark) cp -n "$DIR/walls/$id" "$WALLS/Dark/" ;;
            *) cp -n "$DIR/walls/$id" "$WALLS/Light/" ;;
        esac
    done < <(jq -r '.[] | select(.always | not) | [.id, .tone, .style] | @tsv' "$idx")
    [ -e "$WALLS/.groups.json" ] || jq '[.[] | select(.always | not)] as $r
        | {version: 1, groups: ([$r[].style] | reduce .[] as $g ([]; if index([$g]) then . else . + [$g] end) | map({name: ., paused: false})),
           pictures: ([$r[] | {key: .id, value: {groups: [.style], group: .style, qh: ""}}] | from_entries)}' "$idx" > "$WALLS/.groups.json"
    chown -R -h oni: "$WALLS"
}
setup() {
    screen; sleep 2; echo "screen $(size)"
    walls_like_an_install
    dmsc notifications enableDoNotDisturbIndefinitely
    dmsc settings set hyprlandWindowOpacity 87; dmsc settings set blurEnabled true   # a new account's glass
}

# --- The scenes --------------------------------------------------------------------
desktop() {     # the hero: terminal and files side by side, glass over a vivid wallpaper
    look dark cosmic-prism-rift
    # Files first, so the terminal opens at its final size and fastfetch isn't rewrapped
    run dfiles; waitwin 'duxlabs\.files'; sleep 1
    run ghostty; waitwin ghostty; shot desktop 3
}
launcher() {
    look light pixel-vivid-sakura-teaboat
    as oni-launcher open; shot launcher 2
}
quicksettings() {
    look dark pixel-vivid-bioluminescent-grotto
    dmsc control-center open; shot quick-settings 2
}
style() {
    look light anime-coastal-lookout
    dmsc dash open plugin_oniPresets; shot your-style 2.5
}
dash() {
    look light anime-cliffside-teahouse
    dmsc dash open overview; shot dash 2.5
}
wallpapers() {
    look dark cosmic-supernova-lake
    run "/usr/libexec/oni-blue/wallpapers"; sleep 6; shot wallpapers 1
}
picker() {      # the browser picker over a window, as when an app opens a link
    look light pixel-vivid-bazaar-loft
    as sh -c 'xdg-open https://github.com/Onitsoga-Labs/oni-blue >/dev/null 2>&1 &'; shot browser-picker 3
}
guide() {
    look dark oni-blue-procession-dark
    run "/usr/libexec/oni-blue/welcome"; sleep 6; shot welcome-guide 1
}
settings() {
    look light oni-blue-moonrise-light
    dmsc settings openWith theme; shot settings 3
}
security() {
    look dark pixel-vivid-neon-vinyl-shop
    run "/usr/libexec/oni-blue/security-app"; sleep 5; shot security 1
}
steam() {       # Steam from Flathub, to show games run; skipped while Flathub fails
    look dark painterly-minimal-aurora-peaks
    flatpak info --system com.valvesoftware.Steam >/dev/null 2>&1 \
        || timeout 1200 flatpak install --system -y --noninteractive flathub com.valvesoftware.Steam \
        || { echo "  steam: could not install from Flathub, no picture"; return 0; }
    run "flatpak run com.valvesoftware.Steam"
    # First start updates Steam itself, then shows its sign-in window
    local i; for i in $(seq 1 120); do
        clients | jq -e 'any(.[]; (.class | test("^steam$")) and (.title | test("Steam|Sign in")))' >/dev/null && break; sleep 3
    done
    waitwin '^steam$' 5 && shot steam 6
}
firewall() {    # Security → Firewall: the rules a new account has, all off
    # A test may have turned some on (check-firewall.sh turns SSH on): off for the picture, on again after
    local fw=/usr/libexec/oni-blue/firewall on r
    on=$($fw list 2>/dev/null | jq -r '.rules[] | select(.on) | .id')
    for r in $on; do $fw rule-on "$r" off >/dev/null 2>&1; done
    look dark pixel-oni-lighthouse-watch; fit
    run "/usr/libexec/oni-blue/security-app firewall"; center 5; shot firewall 1.5
    for r in $on; do $fw rule-on "$r" on >/dev/null 2>&1; done
}
aitools() {
    look light pixel-oni-helium-library; fit
    run "/usr/libexec/oni-blue/ai-tools-app"; center 8; shot ai-tools 1.5
}
dictation() {   # the first Alt+Space asks before anything downloads; the words go to the editor
    look dark anime-blue-hour-wetlands; fit
    # Turned on while testing: off for the picture, on again after (its model stays on disk)
    local was=""; as systemctl --user -q is-active voxtype.service && { was=on; as /usr/libexec/oni-blue/dictation off >/dev/null 2>&1; }
    local note="$HOMEDIR/Documents/Trip plan.txt"
    as mkdir -p "$HOMEDIR/Documents"
    printf 'Trip plan\n\nTrain at 9:40, platform 4\nPack the camera and the rain jacket\n\n' | as tee "$note" >/dev/null
    run "flatpak run org.gnome.TextEditor '$note'"; waitwin 'TextEditor' 20; sleep 2
    # Floating and smaller, so the wallpaper and the question in the corner both show
    ev 'hl.dispatch(hl.dsp.window.float({ action = "toggle" }))'; sleep 0.5
    ev 'hl.dispatch(hl.dsp.window.resize({ x = 980, y = 620 }))'; ev 'hl.dispatch(hl.dsp.window.center())'
    # A question left from an earlier press holds dictation's lock, and Alt+Space then does nothing
    pkill -u oni -f "[T]urn on dictation"; sleep 0.5
    dmsc notifications disableDoNotDisturb
    run "/usr/libexec/oni-blue/dictation toggle"; shot dictation 3
    pkill -u oni -f "[T]urn on dictation"; dmsc notifications dismissAllPopups
    dmsc notifications enableDoNotDisturbIndefinitely; rm -f "$note"
    [ -n "$was" ] && as /usr/libexec/oni-blue/dictation on >/dev/null 2>&1
}
emoji() {
    look dark pixel-vivid-prismatic-studio
    as oni-launcher emoji; shot emoji 2
}
blender() {     # Blender from Flathub with a scene open; Mesa's software OpenGL in the VM
    flatpak info --system org.blender.Blender >/dev/null 2>&1 \
        || timeout 1500 flatpak install --system -y --noninteractive flathub org.blender.Blender \
        || { echo "  blender: could not install from Flathub, no picture"; return 0; }
    local f=$HOMEDIR/Documents/Suzanne.blend py=$HOMEDIR/.cache/oni-shot-scene.py
    install -o oni -g oni -m 0644 "$DIR/blender-scene.py" "$py"; as mkdir -p "$HOMEDIR/Documents"
    as flatpak run org.blender.Blender -b --python "$py" -- "$f" >"$DIR/blender.log" 2>&1
    [ -f "$f" ] || { echo "  blender: no scene file, no picture"; return 0; }
    look dark cosmic-amber-nebula
    # A file on the command line skips the splash; Vulkan can't open on Hyprland (Blender 167536)
    run "flatpak run --env=LIBGL_ALWAYS_SOFTWARE=1 org.blender.Blender --gpu-backend opengl '$f'"
    waitwin '^blender$' 90 && shot blender 8
    pkill -u oni -f "[S]uzanne.blend"; sleep 2; rm -f "$f" "$f"1 "$py"
}
lock() {
    look dark oni-blue-city-dark
    dmsc lock lock; shot lock-screen 3; dmsc lock unlock; sleep 1.5   # demo would show its edit bar
}

# --- Installer screens: the real wizard on this desktop, with a stand-in backend ----
# A copy in /var/tmp, next to links to the image's i18n and mark folders (the wizard's
# OniI18n.qml and OniMark.qml point at ../i18n and ../mark, as on the USB stick).
Q=/var/tmp/oni-readme-shots
installer_page() { # installer_page PAGE NAME
    # Past the disk step the copy runs in the background, as in a real install
    local copy=""; [ "$1" -gt 2 ] && copy='Timer { running: true; interval: 400; onTriggered: startCopy.running = true }'
    sed -e "s/^    property int page: 0 /    property int page: $1 /" -e "/^    property int page: $1 /a\\    $copy" \
        -e "s|/usr/share/oni-blue/wallpapers/index.json|$Q/wallpapers/index.json|" \
        "$DIR/installer/shell.qml" > "$Q/installer/shell.qml"
    grep -q "property int page: $1 " "$Q/installer/shell.qml" || { echo "  installer: page line not found"; return 1; }
    as env PATH="$Q/fakebin:/usr/bin:/bin" sh -c "qs -p '$Q/installer/shell.qml' >'$DIR/installer-$2.log' 2>&1 &"
    sleep 5; shot "installer-$2" 1
    pkill -u oni -f "[i]nstaller/shell.qml"; sleep 1
}
installer() {
    rm -rf "$Q"; mkdir -p "$Q"; cp -r "$DIR/installer" "$DIR/fakebin" "$Q"/
    # The wallpaper list and thumbnails, from the installer image (run.sh), at this copy's path
    [ -f "$DIR/wallpapers/index.json" ] && cp -r "$DIR/wallpapers" "$Q"/ \
        && sed -i "s|/usr/share/oni-blue/wallpapers/|$Q/wallpapers/|g" "$Q/wallpapers/index.json"
    for d in i18n mark; do ln -sfn "/usr/share/oni-blue/$d" "$Q/$d"; done; chown -R oni: "$Q"; chmod +x "$Q/fakebin/sudo"
    look dark oni-blue-procession-dark      # behind the wizard, as on the live USB
    installer_page 7 wallpapers   # the welcome page opens with its language list showing
    installer_page 1 disk
    installer_page 13 style
    installer_page 8 privacy
}

ALL="desktop launcher quicksettings style dash wallpapers picker guide settings security firewall aitools dictation emoji steam blender installer lock"
setup
for s in ${@:-$ALL}; do echo "== $s"; reset; "$s"; done
reset
dmsc notifications disableDoNotDisturb; ev 'hl.config({ cursor = { invisible = false } })'
[ -n "$BLUR0" ] && ev "hl.config({ decoration = { blur = { size = $BLUR0 } } })"
echo "scenes: done"
