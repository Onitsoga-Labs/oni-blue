#!/usr/bin/env bash
# Offline test of /usr/libexec/oni-blue/dock-pins: a dock pin keeps opening its app when
# the app's entry is renamed or a second copy shares its window class, through a hidden
# alias; your own files and DMS's pins are never changed. App folders, programs and
# session.json are made here. Must end with "failed 0".
#   scripts/test-dock-pins/run.sh [path/to/dock-pins]   (an older copy, to see it fail)
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
DP="${1:-$repo/system_files/usr/libexec/oni-blue/dock-pins}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_DATA_HOME="$tmp/home/.local/share" XDG_STATE_HOME="$tmp/home/.local/state"
export XDG_DATA_DIRS="$tmp/sys" PATH="$tmp/bin:/usr/bin:/bin"
APPS=$XDG_DATA_HOME/applications SYS=$tmp/sys/applications SESSION=$XDG_STATE_HOME/dms/session.json
mkdir -p "$APPS" "$SYS" "$tmp/bin" "${SESSION%/*}"
pass=0 fail=0
check() { local what="$1"; shift; if "$@"; then echo "  PASS $what"; pass=$((pass+1)); else echo "  FAIL $what"; fail=$((fail+1)); fi; }
is() { [ "$1" = "$2" ]; }
has() { grep -F -- "$1" "$2" >/dev/null; }
prog() { printf '#!/bin/sh\n' > "$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
# entry FOLDER ID NAME EXEC [MORE LINES]
entry() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n%s' "$3" "$4" "${5:+$5
}" > "$1/$2.desktop"; }
pins() { printf '{"dockPins": {"DP-1": [%s]}, "barPinnedApps": []}\n' "$(printf '"%s",' "$@" | sed 's/,$//')" > "$SESSION"; }
run() { python3 -I "$DP" --no-wait; }
key() { sed -n "s/^$2=//p" "$APPS/$1.desktop" 2>/dev/null; }

echo "== A pin that works"
prog foo; entry "$SYS" foo-1.0 Foo "foo %U" StartupWMClass=Foo
pins foo-1.0; run
check "gets no alias" test ! -e "$APPS/foo-1.0.desktop"
check "its app is remembered" has '"foo-1.0"' "$XDG_STATE_HOME/oni-blue/dock-pins.json"

echo "== The app's entry renamed (a new version, Gear Lever's keep both)"
rm "$SYS/foo-1.0.desktop"; prog foo2; entry "$APPS" foo-2.0 Foo "foo2 %U" StartupWMClass=Foo
run
check "the pin gets an alias with its own id" is "$(key foo-1.0 X-Oni-Pin-Alias)" true
check "…that opens the new entry" is "$(key foo-1.0 Exec)" "foo2 %U"
check "…hidden from the launcher" is "$(key foo-1.0 NoDisplay)" true
check "…naming what it stands for" is "$(key foo-1.0 X-Oni-Pin-Alias-Of)" foo-2.0
entry "$APPS" foo-url-handler Foo "foo2 --open-url %U" NoDisplay=true; run
check "…never the app's hidden entry for links, even a newer one" is "$(key foo-1.0 Exec)" "foo2 %U"
before=$(stat -c %Y "$APPS/foo-1.0.desktop"); sleep 1; run
check "a second run leaves it as it is" is "$(stat -c %Y "$APPS/foo-1.0.desktop")" "$before"
check "the pins aren't changed" has '"foo-1.0"' "$SESSION"

echo "== Unpinned"
pins; run
check "the alias goes" test ! -e "$APPS/foo-1.0.desktop"
check "the new entry stays" test -e "$APPS/foo-2.0.desktop"

echo "== Two entries with the pin's window class"
prog baz; entry "$SYS" baz-old Baz "baz --old" StartupWMClass=Baz
touch -d '2026-01-01' "$SYS/baz-old.desktop"; entry "$APPS" baz-new Baz "baz --new" StartupWMClass=Baz
pins Baz; run
check "the alias opens the newer one" is "$(key Baz Exec)" "baz --new"

echo "== Your own file at the pin's name"
prog bar; entry "$SYS" bar Bar bar; entry "$APPS" mine Mine nothere
printf '{"mine": {"id": "bar", "name": "Bar", "cls": "", "kind": "other"}}\n' > "$XDG_STATE_HOME/oni-blue/dock-pins.json"
mine=$(cat "$APPS/mine.desktop"); pins Baz mine; run
check "is never touched, even when it doesn't start" is "$(cat "$APPS/mine.desktop")" "$mine"

echo "== Nothing to open"
pins Baz gone; run
check "no file for a pin whose app is gone" test ! -e "$APPS/gone.desktop"

echo "== session.json caught half-written"
printf '{"dockPins": {"DP-1": ["Ba' > "$SESSION"; run
check "every alias stays" test -e "$APPS/Baz.desktop"

echo
echo "passed $pass, failed $fail"
[ "$fail" = 0 ]
