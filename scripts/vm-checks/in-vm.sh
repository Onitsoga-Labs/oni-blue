#!/bin/bash
# Test VM only. Runs inside the VM as root (scripts/vm-checks/run.sh starts it): each
# check in turn, with a time limit, while oni is logged in to the desktop. Each check
# writes check-<name>.txt next to itself; this adds one summary, summary.txt.
O=/mnt/oniout
S=$O/vm-checks-summary.txt
: > "$S.part"
for _ in $(seq 1 90); do   # the desktop must be up (DMS running for oni)
    systemctl --user -M oni@ -q is-active dms.service 2>/dev/null && break
    sleep 2
done
# GDM 51 started its login screen after the automatic login and took the screen. greetd
# shouldn't; until a VM run proves it, bring oni's desktop to the front, or Hyprland
# draws nothing and grim waits forever.
loginctl activate "$(loginctl show-user oni -p Display --value)" 2>/dev/null; sleep 2
for name in $(cat $O/vm-checks-list); do
    f=$O/check-$name.sh
    [ -f "$f" ] || { echo "$name	MISSING" >> "$S.part"; continue; }
    t0=$(date +%s)
    rm -f "$O/check-$name.txt"   # from inside too: after the host's rm, 9p can hold a stale entry
    # A check that needs longer says so in its second line: "# vm-timeout: SECONDS"
    lim=$(sed -n '2s/^# vm-timeout: *\([0-9][0-9]*\).*/\1/p' "$f")
    timeout "${lim:-600}" bash "$f" > "$O/check-$name.run.txt" 2>&1; rc=$?
    r=$O/check-$name.txt
    [ -s "$r" ] || r=$O/check-$name.run.txt   # the check couldn't write its file: its output landed here
    p=$(grep -c '^PASS' "$r" 2>/dev/null); fl=$(grep -c '^FAIL' "$r" 2>/dev/null)
    [ $rc = 124 ] && fl="$fl+timeout"
    # a check that stopped early (a syntax error, the OOM killer) has fewer PASS lines, not FAIL ones
    [ $rc != 0 ] && [ $rc != 124 ] && fl="$fl+rc$rc"
    printf '%s\tpass %s\tfail %s\t%ss\n' "$name" "${p:-0}" "${fl:-0}" "$(( $(date +%s) - t0 ))" >> "$S.part"
done
{ cat "$S.part"; echo; echo "-- failures"; for name in $(cat $O/vm-checks-list); do
    r=$O/check-$name.txt; [ -s "$r" ] || r=$O/check-$name.run.txt
    grep '^FAIL' "$r" 2>/dev/null | sed "s/^/$name: /"; done; echo DONE; } > "$S"
rm -f "$S.part"; sync
