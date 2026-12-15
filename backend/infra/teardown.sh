#!/usr/bin/env bash
# From Cloud Shell: deletes everything
# setup.sh made (the whole resource group,
# with its budget, deploy identity and Key
# Vault, Plaid keys and Item tokens
# included) and the token. Asks first.
set -euo pipefail
dir=$(dirname "$0")
# shellcheck source=backend/infra/common.sh
. "$dir/common.sh"

read -r -p "Delete $group and the token? \
Type yes: " answer
[ "$answer" = yes ] || exit 1
# Key Vault keeps a deleted vault for 7
# days, which would block a new setup.sh:
# purge it after the group goes.
vault=$(output vault 2> /dev/null || true)
az group delete -n "$group" --yes
if [ -n "$vault" ]; then
  az keyvault purge -n "$vault"
fi
rm -f "$token_file"
echo "Deleted. Remove the AZURE_STAGING" \
  "variable in GitHub too."
