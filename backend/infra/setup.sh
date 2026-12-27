#!/usr/bin/env bash
# Creates or updates Less Money's staging
# backend (main.bicep) in its own resource
# group. Run in Azure Cloud Shell (Bash):
#   backend/infra/setup.sh <region> <email>
# <email> gets the budget alerts. Safe to
# run again: it keeps the token and the
# budget it made the first time.
# Prints the one value GitHub needs.
set -euo pipefail
dir=$(dirname "$0")
# shellcheck source=backend/infra/common.sh
. "$dir/common.sh"

region=${1:?usage: setup.sh <region> <email>}
email=${2:?usage: setup.sh <region> <email>}

flex=$(az functionapp \
  list-flexconsumption-locations \
  --query "[].name" -o tsv)
if ! grep -qx "$region" <<< "$flex"; then
  echo "No Flex Consumption in $region." \
    "Pick one of:" >&2
  tr '\n' ' ' <<< "$flex" >&2
  echo >&2
  exit 1
fi

# Static Web Apps exist in fewer regions.
# Use this one if it has them, or else
# the first that does: the Free plan
# serves its files worldwide either way.
static=$(az provider show -n Microsoft.Web \
  --query "resourceTypes[?resourceType==\
'staticSites'].locations[]" -o tsv \
  | tr -d ' ' | tr '[:upper:]' '[:lower:]')
links_region=$region
if ! grep -qx "$region" <<< "$static"; then
  links_region=$(head -n 1 <<< "$static")
  echo "No Static Web Apps in $region:" \
    "using $links_region for that one."
fi
if [ -z "$links_region" ]; then
  echo "Found no region for Static Web" \
    "Apps." >&2
  exit 1
fi

echo "Registering resource providers..."
for ns in Microsoft.Web Microsoft.Storage \
  Microsoft.OperationalInsights \
  Microsoft.Insights \
  Microsoft.ManagedIdentity \
  Microsoft.KeyVault \
  Microsoft.Consumption; do
  az provider register -n "$ns" --wait
done

az group create -n "$group" \
  -l "$region" -o none

# The app's token: made here, kept only in
# Cloud Shell, never printed. Azure gets
# its SHA-256.
if [ ! -s "$token_file" ]; then
  (umask 077
    mkdir -p "$keep"
    openssl rand -hex 32 > "$token_file")
fi
hash=$(tr -d '\n' < "$token_file" \
  | sha256sum | cut -d' ' -f1)

# A budget's start date can't move, so
# make it only once.
budget="$(az group show -n "$group" \
  --query id -o tsv)/providers/\
Microsoft.Consumption/budgets/\
lessmoney-monthly"
create=true
if az rest --method get \
  --url "$budget?api-version=2023-05-01" \
  -o none 2> /dev/null; then
  create=false
fi

# Who's signed in to Cloud Shell: may set
# the Plaid keys in Key Vault (plaid.sh).
admin=$(az ad signed-in-user show \
  --query id -o tsv)

echo "Deploying (a few minutes)..."
az deployment group create \
  -g "$group" -n "$deployment" \
  -f "$dir/main.bicep" \
  -p tokenHash="$hash" \
    alertEmail="$email" \
    createBudget="$create" \
    adminId="$admin" \
    linksLocation="$links_region" \
  -o none

echo
echo "Done. GitHub's AZURE_STAGING value:"
az deployment group show \
  -g "$group" -n "$deployment" \
  --query properties.outputs.github.value \
  -o json | tr -d ' \n'
echo
echo "The Universal Link's address:"
output linksUrl
