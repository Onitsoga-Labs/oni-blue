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

# Fedora's updates (packages.json, oni_updates.py): the version before is on disk (the
# rollback deployment, r1) or saved at the last login; the waiting one is c1
pk() {  # file, packages as name=evr..., then -- and advisories as id|severity|name=evr|cve,cve
    local f=$1; shift; local p="{}" a="[]"
    while [ $# -gt 0 ] && [ "$1" != -- ]; do p=$(jq -c --arg k "${1%%=*}" --arg v "${1#*=}" '.[$k] = $v' <<<"$p"); shift; done
    [ "${1:-}" = -- ] && shift
    if [ "${1:-}" = null ]; then a=null; else
        for x in "$@"; do IFS="|" read -r id sev fix cves <<<"$x"
            a=$(jq -c --arg id "$id" --arg s "$sev" --arg n "${fix%%=*}" --arg v "${fix#*=}" --arg c "$cves" \
                '. + [{id: $id, severity: $s, day: "2026-12-05", fixes: {($n): $v}, cves: ($c | split(",") | map(select(. != "")))}]' <<<"$a")
        done; fi
    mkdir -p "$(dirname "$f")"; jq -n --argjson p "$p" --argjson a "$a" '{version: 1, packages: $p, security: $a}' > "$f"
}
R=/ostree/deploy/default/deploy/r1.0/usr/share/oni-blue/packages.json
C=/ostree/deploy/default/deploy/c1.0/usr/share/oni-blue/packages.json
old_pk="kernel=7.3.7-300.fc45 openssl=1:3.5.3-1.fc45 glibc=2.42-5.fc45 mesa=26.2.8-1.fc45 curl=8.15.0-1.fc45 foo=1.0-1 bar=2.0-1 zlib=1.3-1"
new_pk="kernel=7.3.8-300.fc45 openssl=1:3.5.4-1.fc45 glibc=2.42-5.fc45 mesa=26.2.8-1.fc45 curl=8.15.0-2.fc45 foo=1.1-1 bar=1.9-1 newpkg=1.0-1"
adv="A1|important|openssl=1:3.5.4-1.fc45|CVE-2026-0001,CVE-2026-0002 A2|moderate|openssl=1:3.5.3-2.fc45|CVE-2026-0003 A3|low|openssl=1:3.5.3-1.fc45| A4|moderate|curl=8.15.0-2.fc45| A5|critical|glibc=2.42-5.fc45| A6|important|bar=1.9-1| A7|important|kernel=7.3.9-300.fc45|CVE-2026-0007"
# shellcheck disable=SC2086
pk "$R" $old_pk -- "A3|low|openssl=1:3.5.3-1.fc45|"
pk /usr/share/oni-blue/packages.json $new_pk -- $adv
pk "$C" ${new_pk/kernel=7.3.8-300.fc45/kernel=7.3.9-300.fc45} -- $adv
withrb() {  # status with the rollback deployment r1 (45.20261204.1) after the booted one
    jq '.deployments |= (map(select(.booted)) + [{"booted": false, "osname": "default", "serial": 0, "checksum": "r1", "version": "45.20261204.1"}] + map(select(.booted | not)))' \
        "$T/status.json" > "$T/s2" && mv "$T/s2" "$T/status.json"
}
saved="$HOME/.local/state/oni-blue/packages.json"
status sha256:a none; withrb; rm -f "$saved" "$HOME/.local/state/oni-blue/updates.json"
echo '{"version": "45.20261204.1"}' > "$st"; login
n=$(grep '^\["notify"' "$T/calls")
ok "updates at login: security fixes first, worst first" 'jq -e ".[-1] | split(\"\n\")[0] == \"Security fixes: openssl, curl\"" <<<"$n" >/dev/null'
ok "  then the notes" 'jq -e ".[-1] | split(\"\n\")[1] == \"• Note of build 5\"" <<<"$n" >/dev/null'
ok "  the packages saved for next time" 'jq -e ".version == \"45.20261205.1\" and .packages.kernel == \"7.3.8-300.fc45\"" "$saved" >/dev/null'
/usr/libexec/oni-blue/whats-new show >/dev/null
u=$(jq -c '.updates' "$w")
ok "window: one group, this version's, since the version before" 'jq -e "length == 1 and .[0].title == \"System updates in this version\" and .[0].hint == \"Fedora’s updates since ONI BLUE 45.20261204.1.\"" <<<"$u" >/dev/null'
ok "  openssl: 2 fixes this update brought, the worst severity, their CVEs" 'jq -e ".[0].notes[0].text == \"openssl: 2 security fixes (important) · CVE-2026-0001, CVE-2026-0002, CVE-2026-0003\"" <<<"$u" >/dev/null'
ok "  curl: a fix in a release bump" 'jq -e ".[0].notes[1].text == \"curl: a security fix (moderate)\"" <<<"$u" >/dev/null'
ok "  no fix the PC already had, nor for unchanged, downgraded or not-yet packages" '! grep -qE "glibc|bar|CVE-2026-0007" <<<"$u"'
ok "  the kernel by name, with versions" 'jq -e ".[0].notes[2].text == \"Linux kernel 7.3.7 → 7.3.8\"" <<<"$u" >/dev/null'
ok "  packages one fix covers share a line" 'python3 -I -c "
import sys; sys.path.insert(0, \"/usr/share/oni-blue/updates\"); import oni_updates as u
o = {\"packages\": {\"cups\": \"2.5-1\", \"cups-filters\": \"2.0-1\"}, \"security\": None}
n = {\"packages\": {\"cups\": \"2.5-2\", \"cups-filters\": \"2.0-2\"}, \"security\": [{\"id\": \"X\", \"severity\": \"moderate\", \"fixes\": {\"cups\": \"2.5-2\", \"cups-filters\": \"2.0-2\"}, \"cups\": []}]}
r = u.render(u.changes(o, n), lambda s, *a: u.re.sub(r\"%(\\d)\", lambda m: str(a[int(m.group(1)) - 1]), s))
sys.exit(r[0][\"text\"] != \"cups, cups-filters: a security fix (moderate)\" or len(r) != 1)
"'
ok "  the rest counted (foo and newpkg; not mesa, unchanged)" 'jq -e ".[0].notes[3].text == \"2 other packages updated\" and (.[0].notes | length) == 4" <<<"$u" >/dev/null'
p=$(/usr/libexec/oni-blue/whats-new print)
ok "print: the same group" 'grep -qx "System updates in this version" <<<"$p" && grep -qx "  Linux kernel 7.3.7 → 7.3.8" <<<"$p"'
p=$(LC_ALL=de_DE.UTF-8 /usr/libexec/oni-blue/whats-new print)
ok "  German" 'grep -qx "Systemupdates in dieser Version" <<<"$p" && grep -q "openssl: 2 Sicherheitskorrekturen (wichtig)" <<<"$p" && grep -q "Linux-Kernel 7.3.7 → 7.3.8" <<<"$p"'

# The waiting update: its own fixes, over the running version
status sha256:a sha256:b c1; withrb; rm -f "$HOME/.local/state/oni-blue/update-ready.json"; run
n=$(grep '^\["notify"' "$T/calls")
ok "update ready: its security fix first" 'jq -e ".[-1] | split(\"\n\")[0] == \"Security fixes: Linux kernel\"" <<<"$n" >/dev/null'
/usr/libexec/oni-blue/whats-new show >/dev/null
u=$(jq -c '.updates' "$w")
ok "window: the waiting update's group first" 'jq -e "length == 2 and .[0].title == \"Also in this update\" and .[0].notes[0].text == \"Linux kernel: a security fix (important) · CVE-2026-0007\" and .[0].notes[1].text == \"Linux kernel 7.3.8 → 7.3.9\"" <<<"$u" >/dev/null'
ok "  only the kernel changed: nothing counted" 'jq -e ".[0].notes | length == 2" <<<"$u" >/dev/null'

# A day with no notes: a security fix still says so, other updates don't
cp /usr/share/oni-blue/release-notes.json "$T/notes.bak"; echo '{"version":2,"builds":[],"notes":[]}' > /usr/share/oni-blue/release-notes.json
status sha256:a none; withrb; rm -f "$saved"; echo '{"version": "45.20261204.1"}' > "$st"; login
n=$(grep '^\["notify"' "$T/calls")
ok "no notes, security fixes: a notification with just them" '[ "$(notifies)" = 1 ] && jq -e ".[-1] == \"Security fixes: openssl, curl\"" <<<"$n" >/dev/null'
pk /usr/share/oni-blue/packages.json $new_pk -- "A3|low|openssl=1:3.5.3-1.fc45|"
rm -f "$saved"; echo '{"version": "45.20261204.1"}' > "$st"; login
ok "no notes, no security fixes: no notification" '[ "$(notifies)" = 0 ]'
cp "$T/notes.bak" /usr/share/oni-blue/release-notes.json
pk /usr/share/oni-blue/packages.json $new_pk -- $adv

# The packages saved at the last login win over the rollback: an update not logged in to counts
pk "$saved" kernel=7.3.6-300.fc45 mesa=26.2.8-1.fc45 openssl=1:3.5.4-1.fc45 curl=8.15.0-2.fc45 foo=1.1-1 newpkg=1.0-1 bar=2.0-1 -- null
jq '.version = "45.20261203.1"' "$saved" > "$T/s3" && mv "$T/s3" "$saved"
echo '{"version": "45.20261203.1"}' > "$st"; login
/usr/libexec/oni-blue/whats-new show >/dev/null
u=$(jq -c '.updates' "$w")
ok "saved packages: since that version" 'jq -e ".[0].hint == \"Fedora’s updates since ONI BLUE 45.20261203.1.\"" <<<"$u" >/dev/null'
ok "  the kernel from the saved version, openssl and curl already had" 'jq -e ".[0].notes[0].text == \"Linux kernel 7.3.6 → 7.3.8\"" <<<"$u" >/dev/null && ! grep -q "openssl" <<<"$u"'
ok "  glibc, new to that list, counts as added" 'jq -e ".[0].notes[-1].text == \"1 other package updated\"" <<<"$u" >/dev/null'

# Fedora's list missing from the new image: the packages still, and it says so
pk /usr/share/oni-blue/packages.json $new_pk -- null
rm -f "$saved" "$HOME/.local/state/oni-blue/updates.json"; echo '{"version": "45.20261204.1"}' > "$st"; login
/usr/libexec/oni-blue/whats-new show >/dev/null
u=$(jq -c '.updates' "$w")
ok "no security list: updates still shown, and why no fixes" 'jq -e ".[0].notes[0].text == \"Linux kernel 7.3.7 → 7.3.8\" and (.[0].hint | endswith(\"weren’t listed for this version.\"))" <<<"$u" >/dev/null'
# An image from before packages.json: nothing breaks, no group
rm -f /usr/share/oni-blue/packages.json "$saved" "$HOME/.local/state/oni-blue/updates.json"; login
/usr/libexec/oni-blue/whats-new show >/dev/null
ok "no packages.json: no group" 'jq -e ".updates == []" "$w" >/dev/null'

echo "passed $pass, failed $fail"
[ "$fail" = 0 ]
