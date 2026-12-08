#!/usr/bin/env bash
# Oni Blue's release notes, from git: the subject line of every commit that changes the
# system (system_files/, build_files/, Containerfile, and nvidia/ for the NVIDIA images),
# grouped by the build that shipped it, newest first. scripts/build.sh and CI write them
# into the image before it builds; on a PC, What's new shows the builds since the version
# you had (whats-new, docs/RELEASES.md → Release notes).
#   scripts/release-notes.sh          writes system_files/usr/share/oni-blue/release-notes.json
#   scripts/release-notes.sh -        prints it instead
# IMAGE_VERSION is this build's version. With GITHUB_TOKEN (CI), the earlier builds come
# from GitHub's record of build.yml runs whose tags moved (publish's "Point" step passed); one whose commit isn't
# in this history (rewritten since) drops out. Notes older than the oldest build found, or
# all of them without the token, go one group per day.
# A subject is the note, so write it for the person using the PC. Commits about the build,
# the test VM, CI or the installer start with "Build:", "Test VM:", "CI:", "README:" or
# "Installer:" and stay out (installed PCs never see them). Merges and "WIP" stay out too.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=system_files/usr/share/oni-blue/release-notes.json
# Groups kept: a month of nightlies for a PC that was away; the oldest drop off
MAXB=30
skip='^(Build|Test VM|CI|README|Installer|Docs)( [^:]*)?:|^WIP|^Merge '
V=${IMAGE_VERSION:-}
FV=$(sed -n 's/^ARG FEDORA_VERSION=//p' Containerfile)

notes() {  # git log arguments: those commits' notes as JSON, newest first
    git log --no-merges -n 2000 --date=short --format='%h%x1f%ad%x1f%s' "$@" \
        -- system_files build_files Containerfile nvidia \
      | awk -F '\x1f' -v skip="$skip" '$3 !~ skip' \
      | jq -R -s -c 'split("\n") | map(select(length > 0) | split("\u001f")
          | {id: .[0], date: .[1], text: .[2]})'
}

published() {  # "version|commit" of each earlier published build, newest first
    [ -n "${GITHUB_TOKEN:-}" ] && [ -n "${GITHUB_REPOSITORY:-}" ] || return 0
    api() { curl -fsS --retry 3 --max-time 30 -H "Authorization: Bearer $GITHUB_TOKEN" \
        -H 'Accept: application/vnd.github+json' "https://api.github.com/repos/$GITHUB_REPOSITORY/$1"; }
    local runs id num sha created jobs day fv
    if ! runs=$(api 'actions/workflows/build.yml/runs?branch=main&per_page=100'); then
        echo "release-notes: GitHub's list of builds didn't load; older notes go by day" >&2
        return 0
    fi
    jq -r --argjson me "${GITHUB_RUN_NUMBER:-0}" \
        '.workflow_runs[] | select(.run_number != $me) | "\(.id) \(.run_number) \(.head_sha) \(.created_at)"' <<<"$runs" |
    while read -r id num sha created; do
        git merge-base --is-ancestor "$sha" HEAD 2>/dev/null || continue
        jobs=$(api "actions/runs/$id/jobs?per_page=100") \
            || { echo "release-notes: build $num's jobs didn't load; its notes join the next build's" >&2; continue; }
        # Published once its tags moved ("Point ..." passed), even if a later check failed
        jq -e 'any(.jobs[]; .name == "publish" and (.conclusion == "success"
            or any(.steps[]?; (.name | startswith("Point ")) and .conclusion == "success")))' <<<"$jobs" >/dev/null || continue
        # The day in its version: the day the run was created (image.yml's Version step; older
        # builds took their job's clock, which matched this for every run up to 102)
        day=$(cut -c1-10 <<<"$created" | tr -d -)
        [ -n "$day" ] || continue
        fv=$(git show "$sha:Containerfile" | sed -n 's/^ARG FEDORA_VERSION=//p')
        echo "$fv.$day.$num|$sha"
    done
}

# This build, then the published ones: each build's notes are the commits since the one before
mapfile -t tops < <(echo "$V|HEAD"; published | head -n "$MAXB")
groups=()
for ((i = 0; i + 1 < ${#tops[@]}; i++)); do
    n=$(notes "${tops[i+1]#*|}..${tops[i]#*|}")
    [ "$n" = '[]' ] || groups+=("$(jq -c -n --arg v "${tops[i]%%|*}" --argjson n "$n" '{version: $v, notes: $n}')")
done
# From the oldest build found down: one group per day. With no earlier build found, the
# newest day stands for this build.
first=false; [ "${#tops[@]}" = 1 ] && [ -n "$V" ] && first=true
# Only the newest $MAXB days: all of them would pass jq's argument limit below (128 KiB,
# about 1,100 notes) and stop every build.
days=$(notes "${tops[-1]#*|}" | jq -c --arg fv "$FV" --arg v "$V" --argjson first "$first" --argjson max "$MAXB" '
    reduce .[] as $n ([]; if length > 0 and .[-1].day == $n.date then .[-1].notes += [$n]
                          else . + [{day: $n.date, notes: [$n]}] end)
    | map({version: ($fv + "." + (.day | gsub("-"; ""))), day, notes})
    | if $first and length > 0 then .[0] |= {version: $v, notes} else . end
    | .[:$max]')
json=$(printf '%s\n' "${groups[@]}" | jq -s -c --argjson days "$days" --argjson max "$MAXB" '
    (. + $days)[:$max] as $b | {version: 2, builds: $b, notes: [$b[].notes[]]}')
if [ "${1:-}" = - ]; then echo "$json"; else echo "$json" > "$OUT"; fi
