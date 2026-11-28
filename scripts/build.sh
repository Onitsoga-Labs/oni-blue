#!/usr/bin/env bash
# Build the image into ROOT podman storage (bootc-image-builder needs it there).
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/lib.sh
"${SUDO[@]}" podman build -t localhost/oni-blue-dx:dev .
