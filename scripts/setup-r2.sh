#!/usr/bin/env bash
# One-time: give GitHub the keys it uploads ISOs with (docs/WEBSITE.md). Owner only.
#
# First make the key in the Cloudflare dashboard (Onitsoga Labs account):
#   R2 object storage -> Manage API tokens -> Create API token
#   Permission: Object Read & Write. Only the bucket: oni-blue.
# Save the Access Key ID and the Secret Access Key in your password vault (Cloudflare
# shows the secret once), then run this and paste them. Nothing is written to disk.
# Needs gh (logged in, admin on the repo).
set -euo pipefail
cd "$(dirname "$0")/.."
read -rsp 'R2 Access Key ID: ' id; echo
read -rsp 'R2 Secret Access Key: ' secret; echo
[ -n "$id" ] && [ -n "$secret" ] || { echo "Both are needed." >&2; exit 1; }
if ! gh variable get R2_ACCOUNT_ID >/dev/null 2>&1; then
  read -rp 'Cloudflare account ID: ' account
  gh variable set R2_ACCOUNT_ID --body "$account"
fi
printf '%s' "$id" | gh secret set R2_ACCESS_KEY_ID
printf '%s' "$secret" | gh secret set R2_SECRET_ACCESS_KEY
echo "Done. The next build on main uploads its ISO."
