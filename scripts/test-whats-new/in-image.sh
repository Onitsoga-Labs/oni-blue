#!/usr/bin/env bash
# Runs inside the image (scripts/test-whats-new/run.sh). Fakes: rpm-ostree prints
# $T/status.json; dms logs each call and prints an id and $T/answer, or fails with
# $T/fail. One run of whats-new ready per case.
set -u
T=$(mktemp -d); export T HOME=$T/home XDG_STATE_HOME= XDG_CACHE_HOME= LC_ALL=C.UTF-8
mkdir -p "$T/bin" "$HOME"
cat > "$T/bin/rpm-ostree" <<'F'
#!/bin/sh
cat "$T/status.json"
F
cat > "$T/bin/dms" <<'F'
#!/usr/bin/python3
import json, os, sys
T = os.environ["T"]
with open(f"{T}/calls", "a") as f:
    f.write(json.dumps(sys.argv[1:], ensure_ascii=False) + "\n")
if os.path.exists(f"{T}/fail"):
    sys.exit(1)
if sys.argv[1] == "notify":
    print(7)
    print(open(f"{T}/answer").read().strip() if os.path.exists(f"{T}/answer") else "")
F
chmod +x "$T/bin/"*
export PATH="$T/bin:$PATH"
pass=0 fail=0
ok() { if eval "$2"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; fail=$((fail+1)); fi; }
notifies() { grep -c '^\["notify"' "$T/calls" 2>/dev/null || true; }
status() {  # booted digest, staged digest (or none), staged checksum
    if [ "$2" = none ]; then staged=""; else
        staged=", {\"staged\": true, \"booted\": false, \"osname\": \"default\", \"serial\": 0, \"checksum\": \"$3\", \"version\": \"45.20261206.1\", \"container-image-reference-digest\": \"$2\"}"; fi
    echo "{\"deployments\": [{\"booted\": true, \"checksum\": \"b00\", \"version\": \"45.20261205.1\", \"container-image-reference-digest\": \"$1\"}$staged]}" > "$T/status.json"
}
run() { : > "$T/calls"; /usr/libexec/oni-blue/whats-new ready; }

# The running version's notes: five builds and one day of older notes. The staged
# version's file adds its own build on top
N() { printf '{"id":"%s","date":"%s","text":"%s"}' "$1" "$2" "$3"; }
B() { printf '{"version":"%s","notes":[%s]}' "$1" "$2"; }
base="$(B 45.20261205.1 "$(N a5 2026-12-05 'Note of build 5')"),$(B 45.20261204.1 "$(N a4 2026-12-04 'Note of build 4')"),$(B 45.20261203.1 "$(N a3 2026-12-03 'Note of build 3')"),$(B 45.20261202.1 "$(N a2 2026-12-02 'Note of build 2')"),{\"version\":\"45.20261201\",\"day\":\"2026-12-01\",\"notes\":[$(N a1 2026-12-01 'Note of a day')]},$(B 45.20261130.1 "$(N a0 2026-11-30 'Note of an old build')")"
echo "{\"version\":2,\"builds\":[$base]}" | jq '.notes = [.builds[].notes[]]' > /usr/share/oni-blue/release-notes.json
mkdir -p /ostree/deploy/default/deploy/c1.0/usr/share/oni-blue
echo "{\"version\":2,\"builds\":[$(B 45.20261206.1 "$(N n2 2026-12-06 'Second new note'),$(N n1 2026-12-06 'First new note')"),$base]}" \
    | jq '.notes = [.builds[].notes[]]' > /ostree/deploy/default/deploy/c1.0/usr/share/oni-blue/release-notes.json

status sha256:a none; run
ok "nothing staged: no notification" '[ "$(notifies)" = 0 ]'

status sha256:a sha256:a c1; run
ok "same image, other packages: no notification" '[ "$(notifies)" = 0 ]'

status sha256:a sha256:b c1; run
ok "an update staged: one notification" '[ "$(notifies)" = 1 ]'
n=$(grep '^\["notify"' "$T/calls")
ok "  it says to restart" 'jq -e ".[-2] == \"Update ready: restart to finish\"" <<<"$n" >/dev/null'
ok "  with the staged version's new notes first, newest first" 'jq -e ".[-1] | split(\"\n\")[:2] == [\"• Second new note\", \"• First new note\"]" <<<"$n" >/dev/null'
ok "  then the version" 'jq -e ".[-1] | split(\"\n\")[-1] == \"ONI BLUE 45.20261206.1 installs the next time you restart.\"" <<<"$n" >/dev/null'
ok "  What's new and Restart buttons" 'jq -e "index(\"show=What’s new\") and index(\"restart=Restart…\")" <<<"$n" >/dev/null'
ok "  remembered" 'jq -e ".checksum == \"c1\"" "$HOME/.local/state/oni-blue/update-ready.json" >/dev/null'

run
ok "same update again: no notification" '[ "$(notifies)" = 0 ]'

status sha256:a sha256:c c2; echo restart > "$T/answer"; run
ok "a newer update: one more notification" '[ "$(notifies)" = 1 ]'
ok "  its notes aren't on disk: no list" 'jq -e ".[-1] | split(\"\n\") | length == 1" <<<"$(grep "^\[\"notify\"" "$T/calls")" >/dev/null'
ok "  Restart… opens DMS's power menu" 'grep -qx "\[\"ipc\", \"call\", \"powermenu\", \"open\"\]" "$T/calls"'

status sha256:a sha256:d c3; touch "$T/fail"; run; rm "$T/fail"
ok "DMS didn't show it: not remembered" 'jq -e ".checksum != \"c3\"" "$HOME/.local/state/oni-blue/update-ready.json" >/dev/null 2>&1 || [ ! -e "$HOME/.local/state/oni-blue/update-ready.json" ]'
rm -f "$T/answer"; run
ok "  so the next run shows it" '[ "$(notifies)" = 1 ]'

status sha256:a sha256:e c4; LC_ALL=de_DE.UTF-8 run
ok "German" 'grep -q "Update bereit: zum Abschließen neu starten" "$T/calls"'

# ujust whats-new and the window: the running version, and the one that waits by number
status sha256:a sha256:b c1; p=$(/usr/libexec/oni-blue/whats-new print)
ok "print: the running version first" '[ "$(head -n 1 <<<"$p")" = "ONI BLUE 45.20261205.1" ]'
ok "  the waiting version by number" 'grep -qx "  ONI BLUE 45.20261206.1 installs the next time you restart." <<<"$p"'
ok "  then its new notes" 'grep -A2 "installs the next time" <<<"$p" | grep -q "Second new note"'
status sha256:a sha256:c c2; p=$(/usr/libexec/oni-blue/whats-new print)
ok "  a waiting version with no notes on disk still shows" 'grep -q "ONI BLUE 45.20261206.1 installs" <<<"$p"'
status sha256:a sha256:a c1; p=$(/usr/libexec/oni-blue/whats-new print)
ok "  same image, other packages: nothing waits" '! grep -q "Waiting for a restart" <<<"$p"'
status sha256:a none; p=$(/usr/libexec/oni-blue/whats-new print)
ok "  nothing staged: nothing waits" '! grep -q "Waiting for a restart" <<<"$p"'
status sha256:a sha256:b c1; /usr/libexec/oni-blue/whats-new show >/dev/null
ok "window data: the waiting version and its notes" 'jq -e ".staged.version == \"45.20261206.1\" and (.staged.notes | length) == 2" "$HOME/.cache/oni-blue/whats-new.json" >/dev/null'
status sha256:a sha256:a c1; /usr/libexec/oni-blue/whats-new show >/dev/null
ok "  same image: none" 'jq -e ".staged == null" "$HOME/.cache/oni-blue/whats-new.json" >/dev/null'

# whats-new login: what's new goes by version number, never by commit
login() { : > "$T/calls"; /usr/libexec/oni-blue/whats-new login; }
st="$HOME/.local/state/oni-blue/whats-new.json"
status sha256:a none; rm -f "$st"; login
ok "login, first time: no notification" '[ "$(notifies)" = 0 ]'
ok "  remembers the version" 'jq -e ".version == \"45.20261205.1\"" "$st" >/dev/null'
login
ok "  same version again: none" '[ "$(notifies)" = 0 ]'
echo '{"version": "45.20261203.1"}' > "$st"; login
n=$(grep '^\["notify"' "$T/calls")
ok "an update past two builds: one notification" '[ "$(notifies)" = 1 ]'
ok "  their notes, newest first" 'jq -e ".[-1] | split(\"\n\") == [\"• Note of build 5\", \"• Note of build 4\"]" <<<"$n" >/dev/null'
echo '{"seen": "gone1234", "since": "gone1234", "version": "45.20261204.1"}' > "$st"; login
n=$(grep '^\["notify"' "$T/calls")
ok "an id that's no longer there (rewritten history): only the newer builds" 'jq -e ".[-1] == \"• Note of build 5\"" <<<"$n" >/dev/null'
echo '{"version": "45.20261206.1"}' > "$st"; login
ok "a rollback: no notification" '[ "$(notifies)" = 0 ]'
ok "  and the newer version stays" 'jq -e ".version == \"45.20261206.1\"" "$st" >/dev/null'
echo '{"version": "not a version"}' > "$st"; login
ok "a version it can't read: no notification" '[ "$(notifies)" = 0 ]'

# The window: the newest 5 builds, a day's notes by its date
status sha256:a none; /usr/libexec/oni-blue/whats-new show >/dev/null
w="$HOME/.cache/oni-blue/whats-new.json"
ok "window: 5 builds" 'jq -e "(.builds | length) == 5 and .builds[0].version == \"45.20261205.1\"" "$w" >/dev/null'
ok "  the 5th is a day of older notes" 'jq -e ".builds[4].day == \"2026-12-01\"" "$w" >/dev/null'
ok "  the 6th isn't there" '! grep -q "Note of an old build" "$w"'
p=$(/usr/libexec/oni-blue/whats-new print)
ok "print: each build by number" 'grep -qx "ONI BLUE 45.20261204.1" <<<"$p"'
ok "  a day by its date" 'grep -qx "2026-12-01" <<<"$p"'

echo "passed $pass, failed $fail"
