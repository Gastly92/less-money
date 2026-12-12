#!/usr/bin/env bash
# From Cloud Shell: deletes everything
# setup.sh made (the whole resource group,
# with its budget and deploy identity) and
# the token. Asks first.
set -euo pipefail
dir=$(dirname "$0")
# shellcheck source=backend/infra/common.sh
. "$dir/common.sh"

read -r -p "Delete $group and the token? \
Type yes: " answer
[ "$answer" = yes ] || exit 1
az group delete -n "$group" --yes
rm -f "$token_file"
echo "Deleted. Remove the AZURE_STAGING" \
  "variable in GitHub too."
