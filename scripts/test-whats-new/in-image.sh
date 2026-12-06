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

top=$(jq -r '.notes[0].id' /usr/share/oni-blue/release-notes.json)
# The staged version's notes: two new ones on top of the booted version's notes
mkdir -p /ostree/deploy/default/deploy/c1.0/usr/share/oni-blue
jq '.notes = [{"id": "n2", "date": "2026-12-06", "text": "Second new note"},
              {"id": "n1", "date": "2026-12-06", "text": "First new note"}] + .notes' \
    /usr/share/oni-blue/release-notes.json > /ostree/deploy/default/deploy/c1.0/usr/share/oni-blue/release-notes.json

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

echo "passed $pass, failed $fail"
