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

# The Claude app's terminal is a Flatpak sandbox with no gh: use the PC's own
if ! command -v gh >/dev/null && command -v flatpak-spawn >/dev/null; then
  gh() { flatpak-spawn --host sh -c 'cd "$0" && exec gh "$@"' "$PWD" "$@"; }
fi
# Before asking for any key: can we reach the repository's settings at all?
gh secret list >/dev/null || { echo "gh can't reach the repository from this terminal (installed and logged in?)." >&2; exit 1; }

# Typing is hidden, so say at once whether a paste arrived whole: ask <variable> <name> <length>
ask() {
  local value
  while :; do
    read -rsp "$2 (paste, then Enter; nothing shows): " value; echo
    value="${value//[[:space:]]/}"
    [ "${#value}" = "$3" ] && break
    echo "  Got ${#value} characters, but it has $3. Paste again (Ctrl+Shift+V), or stop with Ctrl+C."
  done
  echo "  Got it."
  printf -v "$1" '%s' "$value"
}
ask id 'R2 Access Key ID' 32
ask secret 'R2 Secret Access Key' 64
if ! gh variable get R2_ACCOUNT_ID >/dev/null 2>&1; then
  read -rp 'Cloudflare account ID: ' account
  gh variable set R2_ACCOUNT_ID --body "$account"
fi
printf '%s' "$id" | gh secret set R2_ACCESS_KEY_ID
printf '%s' "$secret" | gh secret set R2_SECRET_ACCESS_KEY
echo "Done. The next build on main uploads its ISO."
