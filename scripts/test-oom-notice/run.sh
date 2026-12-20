#!/usr/bin/env bash
# Offline test of /usr/libexec/oni-blue/oom-notice and oom-notice-app: a unit named in
# systemd's out-of-memory lines becomes one notice naming its app, in the person's language
# (German here). Slices and units that are no app are skipped, a burst gives one notice per
# app, the same app isn't named again within 10 minutes, a unit still running reads "Part
# of", and the button opens DMS's System Monitor. journalctl, systemctl, gdbus, notify-send
# and dms are stand-ins. About 10 seconds; must end with "failed 0".
#   scripts/test-oom-notice/run.sh
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
sf=$repo/system_files; i18n=$sf/usr/share/oni-blue/i18n
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_DATA_HOME="$tmp/home/.local/share" XDG_STATE_HOME="$tmp/home/.local/state"
export XDG_DATA_DIRS="$tmp/sys" PATH="$tmp/bin:/usr/bin:/bin" LANG=de_DE.UTF-8 LC_ALL= LC_MESSAGES= LANGUAGE=
mkdir -p "$XDG_DATA_HOME/applications" "$tmp/sys/applications" "$tmp/bin" "$tmp/lib"
pass=0 fail=0
check() { local what="$1"; shift; if "$@"; then echo "  PASS $what"; pass=$((pass+1)); else echo "  FAIL $what"; fail=$((fail+1)); fi; }
has() { grep -F -- "$1" "$2" >/dev/null; }
count() { grep -cF -- "$1" "$2"; }

# The helpers, pointed at the repo's translations and at each other
sed "s|/usr/share/oni-blue/i18n|$i18n|" "$sf/usr/libexec/oni-blue/oom-notice-app" > "$tmp/lib/oom-notice-app"
sed "s|/usr/share/oni-blue/i18n|$i18n|; s|/usr/libexec/oni-blue/oom-notice-app|$tmp/lib/oom-notice-app|" \
    "$sf/usr/libexec/oni-blue/oom-notice" > "$tmp/lib/oom-notice"
chmod +x "$tmp/lib/"*

# Stand-ins. journalctl plays $tmp/journal ("SLEEP n" waits), notify-send logs each notice
# as one line and clicks the button of the Chromium one
cat > "$tmp/bin/journalctl" <<EOF
#!/bin/bash
printf '%s\n' "\$*" > "$tmp/journalctl.args"
while IFS= read -r l; do case "\$l" in "SLEEP "*) sleep "\${l#SLEEP }" ;; *) printf '%s\n' "\$l" ;; esac; done < "$tmp/journal"
EOF
cat > "$tmp/bin/systemctl" <<EOF
#!/bin/bash
[ "\$*" = "--user is-active --quiet \$4" ] && grep -qxF -- "\$4" "$tmp/active"
EOF
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/gdbus"
cat > "$tmp/bin/notify-send" <<EOF
#!/bin/bash
(IFS='|'; printf '%s\n' "\$*") >> "$tmp/notices"
case "\$*" in *Chromium*) echo default ;; esac
EOF
printf '#!/bin/sh\necho "$*" >> %s/dms\n' "$tmp" > "$tmp/bin/dms"
chmod +x "$tmp/bin/"*

entry() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nIcon=%s\n%s' "$3" "$4" "$5" "${6:+$6
}" > "$1/$2.desktop"; }
entry "$tmp/sys/applications" org.example.Editor Editor editor editor-icon 'Name[de]=Bearbeiter'
entry "$tmp/sys/applications" com.example.Chat Chat chat chat-icon 'Name[de]=Plaudern'
entry "$tmp/sys/applications" foo 'Foo Tool' footool foo-icon 'StartupWMClass=org.example.Foo'
entry "$XDG_DATA_HOME/applications" grok-bot 'Grok Bot' grok grok-bot
entry "$tmp/sys/applications" rnd 'R&D <Lab>' rnd rnd-icon
entry "$tmp/sys/applications" game 'Some Game' 'sh -c "cd /opt/game && ./run"' game-icon
for p in editor chat footool grok rnd; do printf '#!/bin/sh\n' > "$tmp/bin/$p"; chmod +x "$tmp/bin/$p"; done   # GLib skips entries whose program is missing

cat > "$tmp/journal" <<'EOF'
app-dms-org.example.Editor-mxqttkx4xarb.scope
app.slice
app-dms-org.example.Editor-mxqttkx4xarb.scope
SLEEP 4
app-Hyprland-org.example.Editor@0a1b2c3d.service
app-flatpak-com.example.Chat-344824970.scope
run-p3359092-i3369465.service
dms.service
app-graphical.slice
SLEEP 4
app-org.example.Foo-12345.scope
app-grok\x2dbot-1176601.scope
app-org.chromium.Chromium-4242.scope
app-Hyprland-rnd-0a1b2c3d.scope
app-Hyprland-sh@0a1b2c3d.service
EOF
printf '%s\n' app-flatpak-com.example.Chat-344824970.scope app-Hyprland-rnd-0a1b2c3d.scope > "$tmp/active"
: > "$tmp/notices"

# Menu names need PyGObject (GioUnix, or Gio on older GLib); without it the id stands in
gi=0; python3 -I -c 'import gi; gi.require_version("Gio", "2.0"); from gi.repository import Gio; Gio.AppInfo.get_all' 2>/dev/null && gi=1
name() { if [ $gi = 1 ]; then echo "$1"; else echo "$2"; fi; }
[ $gi = 1 ] || echo "  (no PyGObject here: names fall back to the app's id)"

echo "== Three bursts of out-of-memory lines"
timeout 60 bash "$tmp/lib/oom-notice"; rc=$?
sleep 1   # the button's job runs in the background
check "it ends when the journal does" test "$rc" = 0
check "follows only your journal, from now, for the two kinds of close" \
    has "--user -f -n0 -q -o cat --output-fields=USER_UNIT MESSAGE_ID=fe6faa94e7774663a0da52717891d8ef MESSAGE_ID=d989611b15e44c9dbf31e3c81256e4ed" "$tmp/journalctl.args"
check "one notice per app: slices, run-p… and dms.service say nothing" test "$(wc -l < "$tmp/notices")" = 7
check "a whole app, by its id, in German" \
    has "$(name Bearbeiter Editor) wurde geschlossen, um Speicher freizugeben|Der Arbeitsspeicher war voll, daher wurde die App geschlossen" "$tmp/notices"
check "…named once in a burst and not again within 10 minutes" \
    test "$(count "$(name Bearbeiter Editor) wurde" "$tmp/notices")" = 1
check "…with its icon, ONI BLUE's name and the System Monitor button" \
    has "--app-name=ONI BLUE|-i|$(name editor-icon utilities-system-monitor)|-u|normal|-A|default=Systemmonitor|--|" "$tmp/notices"
check "still running: part of the app (Flatpak)" \
    has "Ein Teil von $(name Plaudern Chat) wurde geschlossen, um Speicher freizugeben|$(name Plaudern Chat) ist noch geöffnet" "$tmp/notices"
check "an app's own scope, by its window class" has "$(name 'Foo Tool' Foo) wurde geschlossen" "$tmp/notices"
check "an escaped dash in the id (grok\\x2dbot)" has "$(name 'Grok Bot' grok-bot) wurde geschlossen" "$tmp/notices"
check "no menu entry: the id's last part, a generic icon" \
    has "-i|utilities-system-monitor|-u|normal|-A|default=Systemmonitor|--|Chromium wurde geschlossen" "$tmp/notices"
check "the body is escaped as the notification spec asks (DMS decodes it again), the title not" \
    has "Ein Teil von $(name 'R&D <Lab>' rnd) wurde geschlossen, um Speicher freizugeben|$(name 'R&amp;D &lt;Lab&gt;' rnd) ist noch geöffnet" "$tmp/notices"
check "the button opens DMS's System Monitor" test "$(cat "$tmp/dms" 2>/dev/null)" = "ipc call processlist open"
check "a command run through sh is named sh, not an app that starts with sh -c" \
    eval 'has "sh wurde geschlossen" "$tmp/notices" && ! has "Some Game" "$tmp/notices"'

echo "== Helium's scope carries Chromium's id: its process name comes first"
mkdir -p "$tmp/sys2/applications" "$tmp/empty"
entry "$tmp/sys2/applications" org.chromium.Chromium Chromium chromium chromium
entry "$tmp/sys2/applications" helium Helium helium helium
for p in chromium helium; do printf '#!/bin/sh\n' > "$tmp/bin/$p"; chmod +x "$tmp/bin/$p"; done
if [ $gi = 1 ]; then
    got=$(XDG_DATA_DIRS="$tmp/sys2" XDG_DATA_HOME="$tmp/empty" python3 -I - "$tmp/lib/oom-notice-app" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader('oom_notice_app', sys.argv[1])
m = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(m)
lookup = m.gio()
print(m.find(lookup, 'org.chromium.Chromium', 'helium').get_id(), m.find(lookup, 'org.chromium.Chromium', None).get_id())
PY
)
    check "Helium while its process is there, Chromium's entry once it's gone" test "$got" = "helium.desktop org.chromium.Chromium.desktop"
fi

echo "== Every string it shows is in every language"
missing=$(python3 -I - "$sf/usr/libexec/oni-blue/oom-notice" "$i18n/translations" <<'PY'
import glob, json, re, sys
keys = re.findall(r'\bT "((?:[^"\\]|\\.)*)"', open(sys.argv[1], encoding='utf-8').read())
assert len(keys) == 5, keys
for f in sorted(glob.glob(sys.argv[2] + '/*.json')):
    d = json.load(open(f, encoding='utf-8'))
    for k in keys:
        if not (d.get(k) or {}).get(k):
            print(f, k)
PY
)
check "oni-tr keys in all translation files" test -z "$missing"
[ -z "$missing" ] || echo "$missing"

echo "passed $pass, failed $fail"
[ "$fail" = 0 ]
