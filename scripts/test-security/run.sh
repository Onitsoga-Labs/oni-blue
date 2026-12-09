#!/usr/bin/env bash
# Security app: every page loads with no QML error, for the main account, a second admin,
# a standard account and the main account on a disk that isn't encrypted (plain). No VM:
# stand-in helpers (bin/), offscreen Quickshell. Pictures
# in $OUT (default: a temp folder) to look at. Must end with "failed 0".
#   scripts/test-security/run.sh [OUT]
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
app="$repo/system_files/usr/share/oni-blue/security-app/shell.qml"
out="${1:-$(mktemp -d)}"; mkdir -p "$out"
export PATH="$here/bin:$PATH" QT_QPA_PLATFORM=offscreen USER=ada LANG="${LANG:-en_US.UTF-8}" \
       ONI_PIN_CMD="$here/bin/oni-pin" ONI_AUTH_CMD="$here/bin/oni-auth" ONI_DMS_CMD="$here/bin/dms" \
       ONI_FIREWALL_CMD="$here/bin/firewall" ONI_PASSWORDS_CMD="$here/bin/passwords" ONI_GREETD_CONFIG="$here/greetd.toml"
pass=0 fail=0
for role in main other standard plain; do
    for page in password pin finger autologin passwords accounts firewall; do
        png="$out/$role-$page.png"; rm -f "$png"
        log="$(FAKE_ROLE=$role ONI_SECURITY_PAGE=$page ONI_SECURITY_SHOT="$png" timeout 30 qs -n -p "$app" 2>&1)"
        if [ -s "$png" ] && ! grep -qiE "error|unavailable|not a type|undefined" <<<"$log"; then
            echo "  PASS $role $page"; pass=$((pass+1))
        else
            echo "  FAIL $role $page"; grep -iE "error|warn|unavailable|undefined" <<<"$log" | head -5; fail=$((fail+1))
        fi
    done
done
echo "Pictures: $out"
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
