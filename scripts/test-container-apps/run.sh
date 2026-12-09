#!/usr/bin/env bash
# Offline test of /usr/libexec/oni-blue/container-apps: apps in toolbox and distrobox
# containers get launcher entries; the same app in two containers gets one entry each, and
# removing one container (or the app in it) takes only that container's entry. Containers
# are folders here; bin/podman stands in for podman. Must end with "failed 0".
#   scripts/test-container-apps/run.sh [path/to/container-apps]   (an older copy, to see it fail)
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
CA="${1:-$repo/system_files/usr/libexec/oni-blue/container-apps}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
export PATH="$here/bin:/usr/bin:/bin" XDG_DATA_HOME= XDG_STATE_HOME=
pass=0 fail=0
check() { local what="$1"; shift; if "$@"; then echo "  PASS $what"; pass=$((pass+1)); else echo "  FAIL $what"; fail=$((fail+1)); fi; }

# new_home NAME: an empty home and no containers
new_home() {
    export HOME="$tmp/$1" FAKE_BOXES="$tmp/$1-boxes"
    APPS=$HOME/.local/share/applications ICONS=$HOME/.local/share/oni-blue/container-apps/icons
    STATE=$HOME/.local/state/oni-blue/container-apps.json
    mkdir -p "$APPS" "$FAKE_BOXES"; : > "$FAKE_BOXES/list"; boxes
}
# What the fake podman lists: every container in $FAKE_BOXES/list ("name kind")
boxes() {
    python3 -I - "$FAKE_BOXES" <<'Y'
import json, sys
d = sys.argv[1]
rows = [l.split() for l in open(d + "/list") if l.strip()]
json.dump([{"Id": "id-" + n, "Names": [n], "Labels": {"com.github.containers.toolbox": "true"}
            if k == "toolbox" else {"manager": "distrobox"}} for n, k in rows], open(d + "/ps.json", "w"))
open(d + "/inspect.txt", "w").write("".join(f"id-{n} {d}/{n}\n" for n, k in rows))
Y
}
box() { mkdir -p "$FAKE_BOXES/$1/usr/share/applications" "$FAKE_BOXES/$1/usr/share/icons/hicolor/scalable/apps"
        echo "$1 ${2:-toolbox}" >> "$FAKE_BOXES/list"; boxes; }
rmbox() { sed -i "/^$1 /d" "$FAKE_BOXES/list"; boxes; rm -rf "${FAKE_BOXES:?}/$1"; }
# app BOX ID [LINE]: installs an app in the container; its app folder's time moves on
t=1700000000
bump() { t=$((t + 1)); touch -d "@$t" "$FAKE_BOXES/$1/usr/share/applications"; }
app() {
    printf '[Desktop Entry]\nType=Application\nName=App %s\nExec=%s %%F\nIcon=%s\n%s\n' "$2" "$2" "$2" "${3:-}" \
        > "$FAKE_BOXES/$1/usr/share/applications/$2.desktop"
    printf '<svg/>' > "$FAKE_BOXES/$1/usr/share/icons/hicolor/scalable/apps/$2.svg"
    bump "$1"
}
unapp() { rm -f "$FAKE_BOXES/$1/usr/share/applications/$2.desktop"; bump "$1"; }
run() { python3 -I "$CA" 2> "$tmp/err" || { echo "  container-apps failed:"; cat "$tmp/err"; }; }
owner() { sed -n 's/^X-Oni-Container=//p' "$APPS/$1" 2>/dev/null; }
is() { [ "$1" = "$2" ]; }
other() { [ "$1" = a ] && echo b || echo a; }

echo "== The same app in two toolboxes: one entry each"
new_home h1; box a; box b; app a oni-test-code; app b oni-test-code; run
p=$(owner oni-test-code.desktop); q=$(other "$p")
check "oni-test-code.desktop is one container's ($p)" test "$p" = a -o "$p" = b
check "the other's is $q-oni-test-code.desktop" is "$(owner "$q-oni-test-code.desktop")" "$q"
check "…named for its container" grep -sqx "Name=App oni-test-code ($q)" "$APPS/$q-oni-test-code.desktop"
check "…matched to its window by class" grep -sqx "StartupWMClass=oni-test-code" "$APPS/$q-oni-test-code.desktop"
check "each starts in its own container" grep -sqx "Exec=toolbox run -c $q oni-test-code %F" "$APPS/$q-oni-test-code.desktop"
check "…the plain one too" grep -sqx "Exec=toolbox run -c $p oni-test-code %F" "$APPS/oni-test-code.desktop"
check "each has its own icon" grep -sqx "Icon=$ICONS/$q/oni-test-code.svg" "$APPS/$q-oni-test-code.desktop"

echo "== Nothing changed: nothing written"
touch -d @1600000000 "$STATE"; : > "$FAKE_BOXES/udd.log"; run
check "the state file is left alone" is "$(stat -c %Y "$STATE")" 1600000000
check "no desktop database run" test ! -s "$FAKE_BOXES/udd.log"
check "no .tmp file left" test ! -e "$STATE.tmp"

echo "== toolbox rm of the one with the plain name"
rmbox "$p"; run
check "its entry goes" test ! -e "$APPS/oni-test-code.desktop"
check "the other container's entry stays" is "$(owner "$q-oni-test-code.desktop")" "$q"
check "its icons go" is "$(ls -A "$ICONS/$p" 2>/dev/null)" ""
check "--list shows only the other" is "$(python3 -I "$CA" --list)" "$q	$q-oni-test-code.desktop"
rmbox "$q"; run
check "the last one removed: no entries left" is "$(ls -A "$APPS" | grep -v '^\.' | tr '\n' ' ')" ""

echo "== toolbox rm of the one with the container's name in front"
new_home h2; box a; box b; app a oni-test-code; app b oni-test-code; run
p=$(owner oni-test-code.desktop); q=$(other "$p")
rmbox "$q"; run
check "its entry goes" test ! -e "$APPS/$q-oni-test-code.desktop"
check "the plain one stays" is "$(owner oni-test-code.desktop)" "$p"

echo "== The app removed inside one container"
new_home h3; box a; box b; app a oni-test-code; app b oni-test-code; run
p=$(owner oni-test-code.desktop); q=$(other "$p")
unapp "$p" oni-test-code; run
check "that container's entry goes" test ! -e "$APPS/oni-test-code.desktop"
check "the other's stays" is "$(owner "$q-oni-test-code.desktop")" "$q"
unapp "$q" oni-test-code; run
check "…until it's removed there too" test ! -e "$APPS/$q-oni-test-code.desktop"

echo "== Left by the version before this fix: both listed the same entry, the last writer's"
new_home h4; box a; box b; app a oni-test-code; app b oni-test-code
printf '[Desktop Entry]\nType=Application\nName=App oni-test-code\nExec=toolbox run -c b oni-test-code %%F\nX-Oni-Container=b\n' \
    > "$APPS/oni-test-code.desktop"
mkdir -p "$(dirname "$STATE")"
printf '{"seen": {"a": "id-a:%s", "b": "id-b:%s"}, "exported": {"a": ["oni-test-code.desktop"], "b": ["oni-test-code.desktop"]}}' \
    "$(stat -c %Y "$FAKE_BOXES/a/usr/share/applications")" "$(stat -c %Y "$FAKE_BOXES/b/usr/share/applications")" > "$STATE"
run
check "a gets an entry of its own" is "$(owner a-oni-test-code.desktop)" a
check "b keeps the plain one" is "$(owner oni-test-code.desktop)" b
rmbox b; run
check "after toolbox rm b, a's app is still in the launcher" is "$(owner a-oni-test-code.desktop)" a

echo "== Your own files"
new_home h5; box a
printf '[Desktop Entry]\nType=Application\nName=Mine\nExec=mine\n' > "$APPS/oni-test-own.desktop"
mine=$(cat "$APPS/oni-test-own.desktop")
app a oni-test-own; run
check "an app with the name of your own file gets a-oni-test-own.desktop" is "$(owner a-oni-test-own.desktop)" a
check "your file is untouched" is "$(cat "$APPS/oni-test-own.desktop")" "$mine"
rmbox a; run
check "…and still there after toolbox rm" is "$(cat "$APPS/oni-test-own.desktop")" "$mine"
check "the container's copy is gone" test ! -e "$APPS/a-oni-test-own.desktop"
new_home h5b; box a
printf '[Desktop Entry]\nType=Application\nName=Mine\nExec=mine\n' > "$APPS/oni-test-own.desktop"
printf '[Desktop Entry]\nType=Application\nName=Exported\nExec=distrobox-enter -n a -- oni-test-own\n' > "$APPS/a-oni-test-own.desktop"
exported=$(cat "$APPS/a-oni-test-own.desktop")
app a oni-test-own; run
check "your own a-oni-test-own.desktop (distrobox-export's name) is untouched" is "$(cat "$APPS/a-oni-test-own.desktop")" "$exported"
rmbox a; run
check "…and still there after toolbox rm" is "$(cat "$APPS/a-oni-test-own.desktop")" "$exported"

echo "== Distrobox, and entries that never show"
new_home h6; box arch distrobox
app arch oni-test-app; app arch oni-test-term Terminal=true; app arch oni-test-hidden NoDisplay=true; run
check "starts through distrobox-enter" grep -sqx "Exec=distrobox-enter -n arch -- oni-test-app %F" "$APPS/oni-test-app.desktop"
check "no entry for a terminal app" test ! -e "$APPS/oni-test-term.desktop"
check "no entry for a hidden one" test ! -e "$APPS/oni-test-hidden.desktop"
rm "$APPS/oni-test-app.desktop"; run
check "a copy deleted by hand comes back while the app is there" is "$(owner oni-test-app.desktop)" arch

echo
echo "passed $pass, failed $fail"
[ "$fail" = 0 ]
