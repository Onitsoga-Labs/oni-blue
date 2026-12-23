#!/usr/bin/env bash
# Checks in the image what opens a link (build.sh runs it): the right app, with the address
# exactly as it was, or the notice that no app opens it. Never a browser by accident.
# By hand: podman run --rm -v ./build_files:/ctx:ro,z localhost/oni-blue-dx:dev bash /ctx/check-links.sh
set -uo pipefail
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
H=$T/home; A=$H/.local/share/applications; mkdir -p "$A" "$H/.local/bin" "$H/.config" "$T/bin"
fail=0
# Everything a link could end in writes its name and what it got to $T/out
fake() { mkdir -p "$(dirname "$1")"; printf '#!/bin/sh\n{ printf "%%s" "${NAME}%s"; for a; do printf " [%%s]" "$a"; done; echo; } >> "%s"\n' "$2" "$T/out" > "$1"; chmod 755 "$1"; }
for b in notify-send firefox epiphany google-chrome xdg-terminal-exec; do fake "$T/bin/$b" "$b"; done
fake "$T/picker" picker; fake "$H/app dir/app" app; fake "$T/plain" plain
entry() { printf '[Desktop Entry]\nType=Application\nName=T\nExec=%s\nMimeType=%s;\n' "$2" "$3" > "$A/$1.desktop"; }
entry quoted '"'"$H/app dir/app"'" --open-url %U' x-scheme-handler/oniquoted
entry env 'env "NAME=a b " "'"$H/app dir/app"'" %u' x-scheme-handler/onienv
entry plain "$T/plain --open %u" x-scheme-handler/oniplain
entry nofield '"'"$H/app dir/app"'" --x' x-scheme-handler/oninofield
entry text "$T/plain %U" text/plain
update-desktop-database "$A"
printf '[Default Applications]\ntext/plain=text.desktop\n' > "$H/.config/mimeapps.list"
opened() {   # what LINK or FILE opened; an app started by GLib can take a moment
    rm -f "$T/out"
    env -i HOME="$H" XDG_DATA_HOME="$H/.local/share" XDG_CONFIG_HOME="$H/.config" XDG_RUNTIME_DIR="$T" LANG=C.UTF-8 \
        XDG_CURRENT_DESKTOP=Hyprland WAYLAND_DISPLAY=wayland-1 ONI_PICKER="$T/picker" \
        PATH="$T/bin:/usr/bin" timeout 30 "${OPEN:-xdg-open}" "$1" >/dev/null 2>&1
    for _ in $(seq 30); do [ -s "$T/out" ] && break; sleep 0.1; done
    sleep 0.2; cat "$T/out" 2>/dev/null
}
ck() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2', want '$3'" >&2; fail=1; fi; }
N='notify-send [--app-name=ONI BLUE] [-i] [oni-blue] [--]'
Q='open?q=a%20b%3A%2F%2Fx.com%3Fs%3D1%26r%3D2&x=$HOME;`id`'
ck "an app whose menu entry has quotes" "$(opened "oniquoted://$Q")" "app [--open-url] [oniquoted://$Q]"
ck "…and one that sets a variable with spaces" "$(opened "onienv://$Q")" "a b app [onienv://$Q]"
ck "…and one without quotes, as before" "$(opened "oniplain://$Q")" "plain [--open] [oniplain://$Q]"
ck "a link no app opens says so" "$(opened "oninone://$Q")" \
   "$N [No app opens this link] [None of your apps opens oninone links. Install the app this link is for, then try again.]"
printf 'x\0y' > "$T/a <b> & c.onixyz"
ck "a file no app opens says so" "$(opened "$T/a <b> & c.onixyz")" \
   "$N [No app opens this file] [None of your apps opens a &lt;b> &amp; c.onixyz. Bazaar, the app store, may have one that does.]"
echo '{}' > "$T/a.json"
ck "JSON opens in what opens text" "$(opened "$T/a.json")" "plain [$T/a.json]"
ck "a quoted menu entry with no place for the link says so too" "$(opened oninofield://x | grep -c 'opens oninofield links')" 1
ck "localhost:3000 is a web address" "$(opened localhost:3000/x)" "picker [http://localhost:3000/x]"
OPEN=x-www-browser
ck "a web address goes to the picker" "$(opened 'HTTPS://example.org/?a=b&c')" "picker [HTTPS://example.org/?a=b&c]"
ck "a file:// address is named without %20" "$(opened 'file:///nowhere/my%20file.x' | grep -c 'opens my file.x\. ')" 1
OPEN=xdg-open
C='claude-cli://open?q=hello%20there'
ck "Claude Code's links, without Claude Code" "$(opened "$C" | grep -c 'opens claude-cli links')" 1
fake "$H/.local/bin/claude" claude
ck "…with it, before it claims them itself" "$(opened "$C")" "claude [--handle-uri] [$C]"
printf '{"a": 1, "disableDeepLinkRegistration": "disable",}' > "$T/s"; mkdir -p "$H/.claude"; mv "$T/s" "$H/.claude/settings.json"
ck "…turned off in its settings" "$(opened "$C" | grep -c 'opens claude-cli links')" 1
rm "$H/.claude/settings.json"
fake "$H/own/claude" own
entry claude-code-url-handler '"'"$H/own/claude"'" --handle-uri %u' x-scheme-handler/claude-cli
ck "…its own entry wins over ours" "$(opened "$C")" "own [--handle-uri] [$C]"
exit $fail
