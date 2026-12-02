#!/usr/bin/env bash
# Wallpapers app: DMS is never left on a missing picture (the "Theme worker failed" toast
# from ONI-166). No VM: runs the real /usr/libexec/oni-blue/wallpapers against a fake DMS
# (bin/dms) in throwaway homes. Must end with "failed 0".
#   scripts/test-wallpapers/run.sh [path/to/wallpapers]   (an older copy, to see it fail)
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
WA="${1:-$repo/system_files/usr/libexec/oni-blue/wallpapers}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
export PATH="$here/bin:$PATH" XDG_CURRENT_DESKTOP=Hyprland ONI_WALLPAPERS_DMS="$here/bin/dms" \
       ONI_WALLPAPERS_BRIDGE_GRACE=1
pass=0 fail=0
ok() { echo "  PASS $*"; pass=$((pass+1)); }
no() { echo "  FAIL $*"; fail=$((fail+1)); }
check() { local what="$1"; shift; if "$@"; then ok "$what"; else no "$what"; fi; }

# new_home NAME MODE: Dark a b c, Light l m, Any x (linked into Dark and Light)
new_home() {
    H="$tmp/$1"; mkdir -p "$H"
    export HOME="$H" XDG_STATE_HOME="$H/.local/state" XDG_CONFIG_HOME="$H/.config" \
           XDG_CACHE_HOME="$H/.cache" XDG_DATA_HOME="$H/.local/share" FAKE_DMS_LOG="$H/dms.log"
    W="$H/Pictures/Wallpapers"; export ONI_WALLPAPERS_DIR="$W"
    mkdir -p "$W/Dark" "$W/Light" "$W/Any" "$XDG_STATE_HOME/dms" "$XDG_STATE_HOME/oni-blue"
    for n in a b c; do printf 'dark %s' $n > "$W/Dark/$n.webp"; done
    for n in l m; do printf 'light %s' $n > "$W/Light/$n.webp"; done
    printf 'both x' > "$W/Any/x.webp"
    ln -s ../Any/x.webp "$W/Dark/x.webp"; ln -s ../Any/x.webp "$W/Light/x.webp"
    echo x.webp > "$XDG_STATE_HOME/oni-blue/wallpaper-any.seen"
    : > "$FAKE_DMS_LOG"
}
# session MODE DARKPATH LIGHTPATH
session() {
    local now="$2"; [ "$1" = light ] && now="$3"
    jq -n --arg d "$2" --arg l "$3" --arg n "$now" --argjson light "$([ "$1" = light ] && echo true || echo false)" \
        '{isLightMode: $light, perModeWallpaper: true, wallpaperPath: $n, wallpaperPathDark: $d, wallpaperPathLight: $l}' \
        > "$XDG_STATE_HOME/dms/session.json"
}
dms_path() { jq -r ".wallpaperPath$1" "$XDG_STATE_HOME/dms/session.json"; }
never_missing() { ! grep -q MISSING "$FAKE_DMS_LOG"; }
isok() { jq -e .ok "$1" >/dev/null; }
listed() { "$WA" list | jq -e --arg i "$1" '[.pictures[].id] | index($i) != null' >/dev/null; }
not_listed() { ! listed "$1"; }
# wait_gone PATH: the background clean-up removes a bridge (grace 1 s, so a few seconds)
wait_gone() { for _ in $(seq 1 40); do [ -L "$1" ] || return 0; sleep 0.25; done; return 1; }

echo "S1 A Both picture in use now is set to Light only (the ONI-166 toast)"
new_home s1; session dark "$W/Dark/x.webp" "$W/Light/l.webp"
"$WA" look light Any/x.webp > "$H/out.json"
check "command ok" isok "$H/out.json"
check "DMS never held a missing file" never_missing
check "dark wallpaper moved on, to a real file" bash -c "p=\$(jq -r .wallpaperPathDark '$XDG_STATE_HOME/dms/session.json'); [ \"\$p\" != '$W/Dark/x.webp' ] && [ -f \"\$p\" ]"
check "picture is Light now" test -f "$W/Light/x.webp" -a ! -L "$W/Light/x.webp"
check "bridge not listed as a picture" not_listed Dark/x.webp
check "bridge gone after DMS let go" wait_gone "$W/Dark/x.webp"
check "bridge list empty" test ! -e "$XDG_STATE_HOME/oni-blue/wallpaper-bridges.json"

echo "S2 The other mode's picture is paused, then DMS switches to that mode"
new_home s2; session light "$W/Dark/a.webp" "$W/Light/l.webp"
"$WA" pause Dark/a.webp > "$H/out.json"
check "command ok" isok "$H/out.json"
check "paused" test -f "$W/Paused/Dark/a.webp"
check "old path still a real picture for DMS (a bridge)" test -L "$W/Dark/a.webp" -a -f "$W/Dark/a.webp"
check "wish saved for dark" test "$(jq -r .dark "$XDG_STATE_HOME/oni-blue/wallpaper-next.json")" = next
"$ONI_WALLPAPERS_DMS" ipc call theme dark      # what a switch does: DMS loads Dark/a.webp
check "the switch found a real file" never_missing
"$WA" apply-pending > /dev/null                 # what oni-wallpaper-next.path runs next
check "DMS moved on to another dark picture" bash -c "p=\$(jq -r .wallpaperPath '$XDG_STATE_HOME/dms/session.json'); [ \"\$p\" != '$W/Dark/a.webp' ] && [ -f \"\$p\" ]"
check "bridge gone after DMS let go" wait_gone "$W/Dark/a.webp"
check "still paused, not in Dark" not_listed Dark/a.webp
check "DMS never held a missing file" never_missing

echo "S3 The picture in use now goes to the Trash"
new_home s3; session dark "$W/Dark/b.webp" "$W/Light/l.webp"
"$WA" trash Dark/b.webp > "$H/out.json"
check "command ok" isok "$H/out.json"
check "in the Trash" test -f "$XDG_DATA_HOME/Trash/files/b.webp"
check "DMS never held a missing file" never_missing
check "dark wallpaper moved on" bash -c "[ \"\$(jq -r .wallpaperPathDark '$XDG_STATE_HOME/dms/session.json')\" != '$W/Dark/b.webp' ]"
check "bridge gone after DMS let go" wait_gone "$W/Dark/b.webp"

echo "S4 Nothing in use moves: no bridge at all"
new_home s4; session dark "$W/Dark/a.webp" "$W/Light/l.webp"
"$WA" look light Dark/c.webp > /dev/null
check "no bridge list" test ! -e "$XDG_STATE_HOME/oni-blue/wallpaper-bridges.json"
check "DMS kept its wallpaper" test "$(dms_path Dark)" = "$W/Dark/a.webp"
check "DMS never held a missing file" never_missing

echo "S5 The picture in use goes to the Trash, then Undo at once"
new_home s5; session dark "$W/Dark/b.webp" "$W/Light/l.webp"
"$WA" trash Dark/b.webp > "$H/out.json"
jq .undo "$H/out.json" | "$WA" restore > "$H/back.json"
check "undo ok" isok "$H/back.json"
check "back under its own name" test -f "$W/Dark/b.webp" -a ! -L "$W/Dark/b.webp"
check "no copy with a new name" test ! -e "$W/Dark/b (2).webp"
check "listed again" listed Dark/b.webp
check "DMS never held a missing file" never_missing
check "no bridge left" bash -c "sleep 0.1; [ ! -e '$XDG_STATE_HOME/oni-blue/wallpaper-bridges.json' ] || [ \"\$(jq length '$XDG_STATE_HOME/oni-blue/wallpaper-bridges.json')\" = 0 ]"

echo "S6 A Both picture in use goes to Light, then straight back to Both"
new_home s6; session dark "$W/Dark/x.webp" "$W/Light/l.webp"
"$WA" look light Any/x.webp > /dev/null
"$WA" look any Light/x.webp > "$H/out.json"
check "command ok" isok "$H/out.json"
check "kept its name" test -f "$W/Any/x.webp" -a ! -e "$W/Any/x (2).webp"
check "Dark link is ours again" test "$(readlink "$W/Dark/x.webp")" = ../Any/x.webp
check "Light link is ours" test "$(readlink "$W/Light/x.webp")" = ../Any/x.webp
check "listed as Both" listed Any/x.webp
check "DMS never held a missing file" never_missing

echo "S7 A folder in Dark that is a link to photos elsewhere is never moved up"
new_home s7; session dark "$W/Dark/a.webp" "$W/Light/l.webp"
mkdir -p "$H/Photos/Japan"; for n in p q; do printf 'photo %s' $n > "$H/Photos/Japan/$n.webp"; done
ln -s "$H/Photos/Japan" "$W/Dark/Japan"
"$WA" flatten Dark/Japan > "$H/out.json" 2>/dev/null
check "photos stay where they are" test -f "$H/Photos/Japan/p.webp" -a -f "$H/Photos/Japan/q.webp"
check "nothing moved into Dark" test ! -e "$W/Dark/p.webp"

echo "S8 A trashed picture's groups don't pass to a new picture of the same name"
new_home s8; session dark "$W/Dark/a.webp" "$W/Light/l.webp"
"$WA" group-set Summer Dark/b.webp > /dev/null
check "b.webp is in Summer first" jq -e '.pictures["b.webp"].groups == ["Summer"]' "$W/.groups.json"
"$WA" trash Dark/b.webp > /dev/null 2>&1
printf 'new b' > "$H/b.webp"
jq -nc --arg s "$H/b.webp" '{items: [{src: $s, look: "dark"}]}' | "$WA" add - > "$H/out.json" 2>&1
check "new picture added as b.webp" jq -e '.added[0].name == "b.webp"' "$H/out.json"
check "new b.webp is in no group" bash -c "! jq -e '.pictures[\"b.webp\"] // empty | .groups | length > 0' '$W/.groups.json' >/dev/null 2>&1"

echo; echo "passed $pass, failed $fail"; [ "$fail" = 0 ]
