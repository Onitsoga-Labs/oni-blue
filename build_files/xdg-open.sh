#!/usr/bin/env bash
# xdg-open cuts an app's Exec= line at every space and keeps its quotes, so it can't start
# "/home/me/.local/bin/claude" --handle-uri %u: it skips the app and opens a browser instead
# (owner, 2026-12-23). Claude Code, Factory, OpenClaw and GitHub Copilot write theirs with
# quotes, Zed's needs them. GLib reads those lines right, so they go through `gio launch`;
# lines without quotes start as before, and so do those without a place for the address (%u),
# which GLib would leave out. docs/MAINTAINING.md -> App links.
set -euo pipefail
F=${1:-/usr/bin/xdg-open}
L='        command="$(get_key "${file}" "Exec" | first_word)"'
[ "$(grep -cxF "$L" "$F")" = 1 ] || { echo "FAIL: xdg-open changed, look at search_desktop_file again" >&2; exit 1; }
python3 - "$F" "$L" <<'PY'
import sys
f, line = sys.argv[1:]
s = open(f).read()
new = '''        # ONI BLUE: a quoted Exec goes through GLib, which can read it (build_files/xdg-open.sh)
        if get_key "${file}" "Exec" | grep '"' | grep -q '%[fFuU]' && gio launch "$file" "${target:-$target_uri}"; then
            exit_success
        fi
'''
open(f, 'w').write(s.replace(line + '\n', new + line + '\n'))
PY
sh -n "$F"
