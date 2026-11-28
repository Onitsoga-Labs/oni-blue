#!/usr/bin/env bash
# Build the image into YOUR podman storage (rootless: no password needed).
set -euo pipefail
cd "$(dirname "$0")/.."
podman build -t localhost/oni-blue-dx:dev .
