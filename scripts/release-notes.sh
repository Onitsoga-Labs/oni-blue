#!/usr/bin/env bash
# Oni Blue's release notes, from git: the subject line of every commit that changes the
# system (system_files/, build_files/, Containerfile, and nvidia/ for the NVIDIA images),
# newest first. scripts/build.sh and
# CI write them into the image before it builds; on a PC, the What's new window shows the
# ones since the last version you had (whats-new, docs/RELEASES.md → Release notes).
#   scripts/release-notes.sh          writes system_files/usr/share/oni-blue/release-notes.json
#   scripts/release-notes.sh -        prints it instead
# A subject is the note, so write it for the person using the PC. Commits about the build,
# the test VM, CI or the installer start with "Build:", "Test VM:", "CI:", "README:" or
# "Installer:" and stay out (installed PCs never see them). Merges and "WIP" stay out too.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=system_files/usr/share/oni-blue/release-notes.json
# Enough for a PC that missed a few months of updates; the oldest drop off
MAX=300
skip='^(Build|Test VM|CI|README|Installer|Docs)( [^:]*)?:|^WIP|^Merge '

notes="$(git log --no-merges -n 2000 --date=short --format='%h%x1f%ad%x1f%s' \
    -- system_files build_files Containerfile nvidia \
  | awk -F '\x1f' -v skip="$skip" '$3 !~ skip' | head -n "$MAX" \
  | jq -R -s -c 'split("\n") | map(select(length > 0) | split("\u001f")
      | {id: .[0], date: .[1], text: .[2]})')"
json="$(jq -n -c --argjson notes "$notes" '{version: 1, notes: $notes}')"
if [ "${1:-}" = - ]; then echo "$json"; else echo "$json" > "$OUT"; fi
