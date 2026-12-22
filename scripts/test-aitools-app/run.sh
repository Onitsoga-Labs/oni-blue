#!/usr/bin/env bash
# AI Tools window: each state loads with no QML error. No VM: a stand-in ai-tools (bin/)
# and offscreen Quickshell. Pictures in $OUT (default: a temp folder) to look at. Must end
# with "failed 0".
#   scripts/test-aitools-app/run.sh [OUT]
# Run it in the dev image, which has python3 and DMS's icon font (docs/MAINTAINING.md →
# AI tools has the podman line).
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
app="$repo/system_files/usr/share/oni-blue/ai-tools-app/shell.qml"
out="${1:-$(mktemp -d)}"; mkdir -p "$out"
unset WAYLAND_DISPLAY
export QT_QPA_PLATFORM=offscreen ONI_AI_TOOLS_CMD="$here/bin/ai-tools" ONI_AI_COMMUNITY="$here/community" LANG="${LANG:-en_US.UTF-8}"
pass=0 fail=0
# name, then the settings for that picture
shot() {
    local name=$1; shift
    local png="$out/$name.png"; rm -f "$png"
    local log; log="$(env "$@" ONI_AI_SHOT="$png" timeout 40 qs -n -p "$app" 2>&1)"
    if [ -s "$png" ] && ! grep -qiE "error|unavailable|not a type|undefined" <<<"$log"; then
        echo "  PASS $name"; pass=$((pass+1))
    else
        echo "  FAIL $name"; grep -iE "error|unavailable|undefined" <<<"$log" | head -8; fail=$((fail+1))
    fi
}
shot 1-start          FAKE_INSTALLED=
shot 2-search-chat    ONI_AI_SEARCH=chatgpt FAKE_INSTALLED=codex
shot 3-installed      ONI_AI_FILTER=installed FAKE_INSTALLED=claude-code,claude-desktop,ollama ONI_AI_PICK=claude-code
shot 4-installing     ONI_AI_PICK=codex ONI_AI_DO=install:chatgpt FAKE_HOLD=20 ONI_AI_SHOT_DELAY=3000
shot 5-failed         ONI_AI_PICK=goose ONI_AI_DO=install:goose FAKE_FAIL=1 FAKE_STEP=0.05 ONI_AI_SHOT_DELAY=3000
shot 6-done           ONI_AI_PICK=amp ONI_AI_DO=install:amp FAKE_STEP=0.05 ONI_AI_SHOT_DELAY=3000
shot 7-no-match       ONI_AI_SEARCH=zzz
shot 8-local          ONI_AI_PICK=ollama
shot 9-german         LANG=de_DE.UTF-8 LC_ALL=de_DE.UTF-8 ONI_AI_PICK=claude-code FAKE_INSTALLED=claude-code
shot 10-arabic        LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 ONI_AI_PICK=claude-code FAKE_INSTALLED=claude-code
shot 11-assistant     ONI_AI_PICK=grok-bot
shot 12-three-forms   ONI_AI_PICK=antigravity-cli FAKE_INSTALLED=antigravity-cli,antigravity-ide
shot 13-search-ide    ONI_AI_SEARCH=ide FAKE_INSTALLED=antigravity-ide
shot 14-old-name      ONI_AI_SEARCH=windsurf
shot 15-runs-here     ONI_AI_PICK=zeroclaw FAKE_INSTALLED=zeroclaw
shot 16-editor-only   ONI_AI_PICK=zed
shot 17-app-first     ONI_AI_PICK=hermes FAKE_INSTALLED=
shot 18-how-details   ONI_AI_PICK=claude-code ONI_AI_HOW=1
shot 19-managers      ONI_AI_SEARCH=herder
shot 20-emdash-how    ONI_AI_PICK=emdash ONI_AI_HOW=1
shot 21-german-how    LANG=de_DE.UTF-8 LC_ALL=de_DE.UTF-8 ONI_AI_PICK=ollama ONI_AI_HOW=1
shot 22-updating      ONI_AI_PICK=claude-code FAKE_INSTALLED=claude-code,claude-desktop ONI_AI_DO=update:claude-desktop FAKE_HOLD=20 ONI_AI_SHOT_DELAY=3000
shot 23-update-all-de LANG=de_DE.UTF-8 LC_ALL=de_DE.UTF-8 ONI_AI_FILTER=installed FAKE_INSTALLED=claude-code,claude-desktop,ollama,codex ONI_AI_PICK=codex ONI_AI_DO=update:all FAKE_STEP=0.05 ONI_AI_SHOT_DELAY=4000
shot 24-nubobot       ONI_AI_PICK=nubobot
shot 25-community     ONI_AI_PICK=demo-tool ONI_AI_HOW=1 ONI_AI_SEARCH=community
shot 26-community-de  LANG=de_DE.UTF-8 LC_ALL=de_DE.UTF-8 ONI_AI_PICK=demo-tool FAKE_INSTALLED=demo-tool
shot 27-community-ar  LANG=ar_EG.UTF-8 LC_ALL=ar_EG.UTF-8 ONI_AI_PICK=demo-tool
echo "Pictures: $out"
echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
