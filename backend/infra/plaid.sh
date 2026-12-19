#!/usr/bin/env bash
# From Cloud Shell, after setup.sh: stores
# which Plaid environment to use (sandbox
# or production), with its client ID and
# secret, as one secret (plaid-config) in
# the app's Key Vault, then
# restarts the app so it reads them. The
# secret isn't shown, and is kept nowhere
# else. Run it again to change any of
# them. Banks linked in one environment
# are left out while the app uses the
# other.
#   backend/infra/plaid.sh
set -euo pipefail
dir=$(dirname "$0")
# shellcheck source=backend/infra/common.sh
. "$dir/common.sh"

vault=$(output vault)
ask="Plaid environment"
ask="$ask (sandbox or production): "
read -r -p "$ask" env
case "$env" in
  sandbox | production) ;;
  *)
    echo "Type sandbox or production." >&2
    exit 1
    ;;
esac
read -r -p "Plaid client ID: " cid
read -r -s -p "Plaid $env secret: " \
  secret
echo
if [ -z "$cid" ] || [ -z "$secret" ]; then
  echo "Both are needed." >&2
  exit 1
fi

# The secret goes through private files,
# never a command's arguments. All three
# go in one secret, so the app never sees
# one environment with another's keys.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
(umask 077
  printf %s "$secret" > "$work/secret"
  jq -n --arg env "$env" \
    --arg cid "$cid" \
    --rawfile secret "$work/secret" \
    '{env: $env, client_id: $cid,
      secret: $secret}' \
    > "$work/config")

# Right after setup.sh, Azure can take a
# few minutes to let you in: "Forbidden"
# means wait, then run this again.
az keyvault secret set \
  --vault-name "$vault" \
  -n plaid-config \
  --file "$work/config" -o none

az functionapp restart -g "$group" \
  -n "$(output appName)" -o none
echo "Stored $env keys; the app restarted."
