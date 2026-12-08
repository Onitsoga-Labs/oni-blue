#!/bin/bash
# Runs as oni, from check-pancake.sh (scripts/vm-checks): pancakeslicer-cli as the image ships it.
set -u
D=$(cd "$(dirname "$0")" && pwd)
pass=0 fail=0; ok() { echo "PASS $*"; pass=$((pass+1)); }; bad() { echo "FAIL $*"; fail=$((fail+1)); }
mounts() { findmnt -rn -o TARGET | grep -c '/\.mount_'; }
cd /tmp

[ "$(command -v pancakeslicer-cli)" = /usr/libexec/oni-blue/bin/pancakeslicer-cli ] \
    && ok "pancakeslicer-cli is on PATH" || bad "PATH has $(command -v pancakeslicer-cli)"

# No app: the message says where to get it. A look-alike in Downloads is never run.
e=$(mktemp -d); mkdir -p "$e/Downloads"
printf '#!/bin/sh\ntouch %s/ran\n' "$e" > "$e/Downloads/PancakeSlicer-1.0.AppImage"; chmod +x "$e/Downloads/PancakeSlicer-1.0.AppImage"
out=$(HOME=$e pancakeslicer-cli --help 2>&1); rc=$?
[ $rc = 127 ] && echo "$out" | grep -q 'Gear Lever' && ok "no AppImage: says where to get it (rc 127)" || bad "no-AppImage message rc=$rc: $out"
[ ! -e "$e/ran" ] && ok "an AppImage in ~/Downloads is never run" || bad "ran a file from ~/Downloads"
mkdir -p "$e/AppImages"; printf '#!/bin/sh\ntouch %s/ran2\n' "$e" > "$e/AppImages/pancakeslicer.appimage"
out=$(HOME=$e pancakeslicer-cli --help 2>&1); rc=$?
[ $rc = 126 ] && [ ! -e "$e/ran2" ] && echo "$out" | grep -q 'chmod +x' && ok "a file that isn't executable isn't made executable (rc 126)" || bad "not-executable rc=$rc: $out"
rm -rf "$e"

command -v setpriv >/dev/null && ok "setpriv is here" || bad "setpriv missing"
pancakeslicer-cli --help > /tmp/pc1.log 2>&1
grep -q -- '-listen' /tmp/pc1.log && ok "--help runs PancakeSlicer's own CLI" || { bad "--help"; tail -5 /tmp/pc1.log; }
sleep 1; [ "$(mounts)" = 0 ] && ok "the AppImage is unmounted after the run" || bad "mount left: $(findmnt -rn -o TARGET | grep '/\.mount_')"

timeout 120 python3 "$D/mcp-list.py" pancakeslicer-cli mcp --local > /tmp/pc2.log 2>&1; rc=$?
cut -c1-400 /tmp/pc2.log
grep -q '^tools: [1-9]' /tmp/pc2.log && ok "MCP server (--local): initialize and tools/list" || { bad "MCP --local rc=$rc"; tail -5 /tmp/mcp-err.log; }
sleep 1; [ "$(mounts)" = 0 ] && ok "unmounted after the MCP session" || bad "mount left after MCP"

rm -f /tmp/pancake-cube.gcode
timeout 300 python3 "$D/mcp-slice.py" pancakeslicer-cli mcp --local > /tmp/pc3.log 2>&1; rc=$?
cut -c1-400 /tmp/pc3.log
[ -s /tmp/pancake-cube.gcode ] && grep -q '^G1 ' /tmp/pancake-cube.gcode \
    && ok "MCP slice of a cube downloads G-code ($(stat -c %s /tmp/pancake-cube.gcode) bytes)" || { bad "MCP slice rc=$rc"; tail -5 /tmp/mcp-err2.log; }
sleep 1; [ "$(mounts)" = 0 ] && ok "unmounted after the slice" || bad "mount left after the slice"

# Killed hard: pdeathsig still ends the mount
(sleep 600 | pancakeslicer-cli mcp --local >/dev/null 2>&1) &
for _ in $(seq 20); do pid=$(pgrep -u "$(id -u)" -f 'orca-webapp-server mcp' | head -n 1); [ -n "$pid" ] && break; sleep 0.5; done
[ "$(mounts)" -ge 1 ] && ok "mounted while the MCP server runs" || bad "no mount while running (pid ${pid:-none})"
kill -9 "$pid" 2>/dev/null; sleep 2
[ "$(mounts)" = 0 ] && ok "unmounted after kill -9 of the server" || bad "mount left after kill -9: $(findmnt -rn -o TARGET | grep '/\.mount_')"
pkill -u "$(id -u)" -f 'sleep 600' 2>/dev/null
echo "RESULT $pass passed, $fail failed"
