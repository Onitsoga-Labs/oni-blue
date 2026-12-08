#!/usr/bin/env bash
# Build the image into YOUR podman storage (rootless: no password needed), then repack
# it into package-sized layers the way CI publishes it (scripts/rechunk.sh, ~3 min).
# ONI_RECHUNK=0 skips the repack for a quicker build.
set -euo pipefail
cd "$(dirname "$0")/.."
# Every language (.claude/rules/i18n.md), no apostrophe inside a quoted admin block
# (scripts/check-quotes.py) and no build check set -e ignores (check-build-checks.py),
# before a long build. No python3 on the host (NixOS): the last build has one, else a
# Fedora container gets it
check="python3 scripts/check-translations.py && python3 scripts/check-quotes.py && python3 scripts/check-build-checks.py"
if command -v python3 >/dev/null; then sh -c "$check"
elif podman image exists localhost/oni-blue-dx:dev; then podman run --rm -v "$PWD:/w:ro,z" -w /w localhost/oni-blue-dx:dev sh -c "$check"
else podman run --rm -v "$PWD:/w:ro,z" -w /w registry.fedoraproject.org/fedora:45 sh -c "dnf -yq install python3 >/dev/null && $check"; fi
# A version of our own like CI's (with Silverblue's, two builds look the same to
# rpm-ostree and DMS), and the release notes from git into the image (What's new after an
# update). Without CI's token the earlier notes go by day.
FV="$(sed -n 's/^ARG FEDORA_VERSION=//p' Containerfile)"
V="$FV.$(date -u +%Y%m%d).dev$(date -u +%H%M)"
IMAGE_VERSION="$V" scripts/release-notes.sh
podman build --jobs=0 --label "org.opencontainers.image.version=$V" --build-arg "IMAGE_VERSION=$V" \
    -t localhost/oni-blue-dx:dev .
# The PIN login must never lock anyone out (real PAM files, libpam, ~2 min). Skipped when
# nothing it tests changed since it last passed: its files, what run.sh mounts, and the
# image's packages and PAM config.
key="$( { cat scripts/test-pin/* system_files/usr/libexec/oni-blue/oni-pin system_files/usr/lib/pam.d/oni-greetd \
    system_files/etc/pam.d/dankshell system_files/etc/pam.d/sudo; find system_files/usr/share/oni-blue/i18n -type f | sort | xargs cat
  podman run --rm --pull=never localhost/oni-blue-dx:dev sh -c 'rpm -qa | sort; cat /etc/pam.d/* /usr/lib/pam.d/* 2>/dev/null'
} | sha256sum | cut -d' ' -f1)"
if [ "$(cat output/.test-pin-passed 2>/dev/null)" = "$key" ]; then echo "PIN test: nothing it tests changed since it passed, skipped"
else
  pin="$(scripts/test-pin/run.sh 2>&1 | tail -n 3 || true)"; echo "$pin"; grep -q "failed 0$" <<<"$pin"
  mkdir -p output && echo "$key" > output/.test-pin-passed
fi
# Camera off must move apps to black and back without stopping them (~20 s). Skipped
# like the PIN test when nothing it tests changed since it passed.
key="$( { cat scripts/test-camera-off/* system_files/usr/libexec/oni-blue/camera-black \
    system_files/usr/share/wireplumber/scripts/oni/* system_files/usr/share/wireplumber/wireplumber.conf.d/60-oni-camera-off.conf
  podman run --rm --pull=never localhost/oni-blue-dx:dev rpm -q pipewire wireplumber pipewire-gstreamer gstreamer1-plugins-base
} | sha256sum | cut -d' ' -f1)"
if [ "$(cat output/.test-camera-off-passed 2>/dev/null)" = "$key" ]; then echo "Camera off test: nothing it tests changed since it passed, skipped"
else
  cam="$(scripts/test-camera-off/run.sh 2>&1 | grep -E '^(PASS|FAIL|passed)' || true)"; echo "$cam"; grep -q "failed 0$" <<<"$cam"
  mkdir -p output && echo "$key" > output/.test-camera-off-passed
fi
[ "${ONI_RECHUNK:-1}" = 0 ] || scripts/rechunk.sh
