#!/usr/bin/env bash
# One-time: make the image signing key (docs/RELEASES.md -> Signing). Owner only.
# Needs podman and gh (logged in, admin on the repo). Run it on the host.
set -euo pipefail
cd "$(dirname "$0")/.."
PUB=system_files/etc/pki/containers/oni-blue.pub
OUT=output/signing
[ -s "$PUB" ] && { echo "A key already ships ($PUB). Changing keys: docs/RELEASES.md."; exit 1; }
mkdir -p -m 0700 "$OUT"
[ -e "$OUT/cosign.key" ] && { echo "$OUT/cosign.key exists already. Move it away first."; exit 1; }
pw="$(head -c 32 /dev/urandom | base64 | tr -d '/+=' | head -c 32)"
podman run --rm --user 0 -e COSIGN_PASSWORD="$pw" -v "$PWD/$OUT:/out:z" -w /out \
    ghcr.io/sigstore/cosign/cosign:v3.1.6 generate-key-pair
gh secret set SIGNING_SECRET < "$OUT/cosign.key"
printf '%s' "$pw" | gh secret set SIGNING_PASSWORD
printf '%s\n' "$pw" > "$OUT/cosign.password"; chmod 600 "$OUT"/cosign.*
install -D -m 0644 "$OUT/cosign.pub" "$PUB"
echo "Done. Commit $PUB."
echo "Move $OUT/cosign.key and cosign.password to a password manager, then delete them."
