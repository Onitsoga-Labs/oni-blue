#!/usr/bin/env bash
# Build the image into YOUR podman storage (rootless: no password needed), then repack
# it into package-sized layers the way CI publishes it (scripts/rechunk.sh, ~3 min).
# ONI_RECHUNK=0 skips the repack for a quicker build.
set -euo pipefail
cd "$(dirname "$0")/.."
podman build -t localhost/oni-blue-dx:dev .
[ "${ONI_RECHUNK:-1}" = 0 ] || scripts/rechunk.sh
