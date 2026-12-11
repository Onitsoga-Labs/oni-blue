#!/usr/bin/env bash
# Offline test of "Update ready" (whats-new ready, oni-update-ready.path): in the built
# image, with fake rpm-ostree and dms commands, this tree's whats-new and translations.
# One notification per staged update, none for the same image with other packages, the
# staged version's own notes, the buttons, a retry when DMS didn't show it, German, and
# the waiting version by number in ujust whats-new and the window's data; at login, what's new
# by version number (an update, a rewritten history, a rollback), and the newest 5 builds; Fedora's updates
# between two versions (security fixes, named packages, the rest counted). ~5 s.
#   scripts/test-whats-new/run.sh [image]     (default localhost/oni-blue-dx:dev)
set -euo pipefail
cd "$(dirname "$0")/../.."
img=${1:-localhost/oni-blue-dx:dev}
s=system_files/usr
podman run --rm --pull=never --user 0 --entrypoint bash \
    -v "$PWD/scripts/test-whats-new:/t:ro,z" \
    -v "$PWD/$s/libexec/oni-blue/whats-new:/usr/libexec/oni-blue/whats-new:ro,z" \
    -v "$PWD/$s/share/oni-blue/i18n/translations:/usr/share/oni-blue/i18n/translations:ro,z" \
    -v "$PWD/$s/share/oni-blue/updates:/usr/share/oni-blue/updates:ro,z" \
    "$img" /t/in-image.sh
