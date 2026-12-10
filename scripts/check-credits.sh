#!/usr/bin/env bash
# Every upstream project Oni Blue ships or builds from must be credited in README.md.
# Finds them in the build files and shipped files: GitHub projects, Fedora COPRs and
# base container images. Fails with a list of what's missing. Runs in CI.
#   scripts/check-credits.sh
set -euo pipefail
cd "$(dirname "$0")/.."
README=README.md
missing=()

# GitHub projects (raw.githubusercontent.com counts as its repo; github.com/features/… and
# docs.github.com/en/… are GitHub's own pages, not projects)
while read -r ref; do
  grep -qiF "$ref" "$README" || missing+=("https://$ref")
done < <(grep -rhoE "(raw\.githubusercontent\.com|github\.com)/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+" \
           build_files Containerfile system_files nvidia \
         | sed -E 's#^raw\.githubusercontent\.com#github.com#; s/\.git$//; s/\.(glsl|md|tar\.gz)$//' \
         | grep -viE "github\.com/(Onitsoga-Labs|sponsors|user-attachments|features|en)/" | sort -u)

# Fedora COPRs
while read -r copr; do
  grep -qF "copr.fedorainfracloud.org/coprs/$copr" "$README" || missing+=("COPR $copr")
done < <(sed -n '/^COPRS=(/,/^)/p' build_files/build-packages.sh | grep -oE '^\s+[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+' | tr -d ' ')

# Base images
while read -r img; do
  grep -qF "$img" "$README" || missing+=("image $img")
done < <(grep -hoE '(FROM|--from=)[ ]*[a-z0-9.-]+\.[a-z]+/[A-Za-z0-9_./-]+' Containerfile nvidia/Containerfile \
         | sed -E 's/^(FROM|--from=)[ ]*//' | sort -u)

if ((${#missing[@]})); then
  echo "Not credited in README.md (add them to ## Credits):" >&2
  printf '  %s\n' "${missing[@]}" >&2
  exit 1
fi
echo "Credits: every upstream is credited."
