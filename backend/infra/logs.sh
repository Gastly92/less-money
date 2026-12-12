#!/usr/bin/env bash
# From Cloud Shell: the staging Function's
# last day of requests, newest first. Only
# the route, status and time: no URLs,
# headers, IPs or bodies.
#   logs.sh [count]   (default 20)
set -euo pipefail
dir=$(dirname "$0")
# shellcheck source=backend/infra/common.sh
. "$dir/common.sh"

count=${1:-20}
# The query command is an az extension;
# install it without asking.
export AZURE_EXTENSION_USE_DYNAMIC_INSTALL=\
yes_without_prompt
export AZURE_EXTENSION_DYNAMIC_INSTALL_\
ALLOW_PREVIEW=true
id=$(az monitor log-analytics workspace \
  show -g "$group" -n "$(output workspace)" \
  --query customerId -o tsv)
az monitor log-analytics query -w "$id" \
  -o table --analytics-query "
AppRequests
| where TimeGenerated > ago(1d)
| project TimeGenerated, Name,
    ResultCode, DurationMs
| order by TimeGenerated desc
| take $count"
