#!/usr/bin/env bash
# Build the image into YOUR podman storage (rootless: no password needed), then repack
# it into package-sized layers the way CI publishes it (scripts/rechunk.sh, ~3 min).
# ONI_RECHUNK=0 skips the repack for a quicker build.
set -euo pipefail
cd "$(dirname "$0")/.."
# Every language, before a long build (.claude/rules/i18n.md). No python3 on the host
# (NixOS): the last build has one, else a Fedora container gets it
check=(python3 scripts/check-translations.py)
if command -v python3 >/dev/null; then "${check[@]}"
elif podman image exists localhost/oni-blue-dx:dev; then podman run --rm -v "$PWD:/w:ro,z" -w /w localhost/oni-blue-dx:dev "${check[@]}"
else podman run --rm -v "$PWD:/w:ro,z" -w /w registry.fedoraproject.org/fedora:45 sh -c "dnf -yq install python3 >/dev/null && ${check[*]}"; fi
podman build -t localhost/oni-blue-dx:dev .
# The PIN login must never lock anyone out (real PAM files, libpam, ~2 min)
pin="$(scripts/test-pin/run.sh 2>&1 | tail -n 3 || true)"; echo "$pin"; grep -q "failed 0$" <<<"$pin"
[ "${ONI_RECHUNK:-1}" = 0 ] || scripts/rechunk.sh
