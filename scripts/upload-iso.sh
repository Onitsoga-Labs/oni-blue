#!/usr/bin/env bash
# Put an installer ISO in the download bucket, then drop builds older than 7 days.
#
#   scripts/upload-iso.sh output/iso/install.iso 45.20261204.123
#   IMAGE=oni-blue ARCH=aarch64 scripts/upload-iso.sh …   (another edition or architecture)
#
# The name is images/<image>-<version>-<arch>.iso. The download page reads the edition and
# architecture from it (web/src/lib/editions.js), so a new one needs no website change.
#
# Needs rclone and R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY (an R2 API
# token, Object Read & Write on the bucket). CI runs it (.github/workflows/iso.yml).
# Everything in the bucket is public.
set -euo pipefail
ISO="${1:?usage: upload-iso.sh <iso> <version>}"
VERSION="${2:?usage: upload-iso.sh <iso> <version>}"
BUCKET="${R2_BUCKET:-oni-blue}"
KEEP_DAYS=7
IMAGE="${IMAGE:-oni-blue-dx}"
# CI's IMAGE is the full reference (ghcr.io/onitsoga-labs/oni-blue-dx@sha256:…): its name
IMAGE="${IMAGE##*/}"; IMAGE="${IMAGE%%[@:]*}"
ARCH="${ARCH:-x86_64}"
[[ "$IMAGE" =~ ^oni-blue(-dx)?(-nvidia(-legacy)?|-asahi)?$ ]] || { echo "Unknown image: '$IMAGE'" >&2; exit 1; }
[[ "$ARCH" == x86_64 || "$ARCH" == aarch64 ]] || { echo "Unknown architecture: '$ARCH'" >&2; exit 1; }
NAME="$IMAGE-$VERSION-$ARCH.iso"
: "${R2_ACCOUNT_ID:?}" "${R2_ACCESS_KEY_ID:?}" "${R2_SECRET_ACCESS_KEY:?}"
[[ "$VERSION" =~ ^[0-9][0-9A-Za-z.]*$ ]] || { echo "Odd version: '$VERSION'" >&2; exit 1; }

# rclone's remote "r2", from the environment only: no key is written to disk
export RCLONE_CONFIG_R2_TYPE=s3 RCLONE_CONFIG_R2_PROVIDER=Cloudflare
export RCLONE_CONFIG_R2_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID"
export RCLONE_CONFIG_R2_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY"
export RCLONE_CONFIG_R2_ENDPOINT="https://$R2_ACCOUNT_ID.r2.cloudflarestorage.com"
export RCLONE_CONFIG_R2_NO_CHECK_BUCKET=true   # a one-bucket token can't list or make buckets

printf '%s  %s\n' "$(sha256sum "$ISO" | cut -d' ' -f1)" "$NAME" > "$ISO.sha256"
# The checksum first, so an ISO is never offered without one
rclone copyto "$ISO.sha256" "r2:$BUCKET/images/$NAME.sha256"
rclone copyto "$ISO" "r2:$BUCKET/images/$NAME" \
  --s3-chunk-size 100M --s3-upload-concurrency 4 --retries 5 --stats 60s --stats-one-line -v

# Keep every build of the last 7 days, many a day included. Only after a good upload, so a
# week of failed builds never leaves the download page empty (an R2 expiry rule would).
# Only this image's own, for this architecture: an image that stopped passing its boot
# test keeps its last installer until it passes again.
rclone delete "r2:$BUCKET/images/" --include "$IMAGE-[0-9]*-$ARCH.iso*" \
  --min-age "${KEEP_DAYS}d" --use-server-modtime -v
echo "In the bucket now:"
rclone lsl "r2:$BUCKET/images/"
