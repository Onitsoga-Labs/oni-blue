#!/usr/bin/env bash
# Offline test of the PIN login (ONI-192) in the OS image, no VM: oni-pin's own rules
# (selftest), then the real PAM files of the login and lock screens with libpam
# (run.py). IMAGE=... picks another image. Must end with "failed 0".
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
IMAGE="${IMAGE:-localhost/oni-blue-dx:dev}"
s="$repo/system_files"
# keyctl needs the kernel's key calls, which podman's default seccomp profile blocks
podman run --rm --pull=never --security-opt seccomp=unconfined \
    -v "$s/usr/libexec/oni-blue/oni-pin:/usr/libexec/oni-blue/oni-pin:ro,z" \
    -v "$s/usr/lib/pam.d/oni-greetd:/usr/lib/pam.d/oni-greetd:ro,z" \
    -v "$s/etc/pam.d/dankshell:/etc/pam.d/dankshell:ro,z" \
    -v "$s/etc/pam.d/sudo:/etc/pam.d/sudo:ro,z" \
    -v "$s/usr/share/oni-blue/i18n:/usr/share/oni-blue/i18n:ro,z" \
    -v "$repo/scripts/test-pin/run.py:/t/run.py:ro,z" \
    "$IMAGE" sh -c 'python3 -I /usr/libexec/oni-blue/oni-pin selftest && python3 -I /t/run.py'
