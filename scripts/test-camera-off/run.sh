#!/usr/bin/env bash
# Offline test of Camera off (Privacy controls, oniPrivacy; card ONI-209): in the built
# image, PipeWire and WirePlumber run with two fake cameras, a fake screen share and fake
# apps. Camera off must move every camera app to the black picture (the image's own
# oni-camera-off.service script and WirePlumber hook), leave the screen share alone, give
# a new app black, survive a camera unplugged and plugged back in, and move every app back
# to its own camera at its own size when it's on again. Nothing may stop. ~20 s.
#   scripts/test-camera-off/run.sh [image]     (default localhost/oni-blue-dx:dev)
set -euo pipefail
cd "$(dirname "$0")/../.."
img=${1:-localhost/oni-blue-dx:dev}
podman run --rm --pull=never -v "$PWD/scripts/test-camera-off:/t:ro,z" --entrypoint dbus-run-session "$img" -- bash /t/in-image.sh
