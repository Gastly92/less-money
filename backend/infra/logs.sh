#!/usr/bin/env bash
# The staging Function's last day of
# requests, newest first: time, route,
# status and duration only, no URLs,
# headers, IPs or bodies. Run it in
# Safari's Cloud Shell: the Azure app's
# can't get a token for logs.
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
# Narrow enough for a phone: UTC time,
# route, status, milliseconds.
az monitor log-analytics query -w "$id" \
  -o table --query "[].{Time: Time, \
Route: Route, Status: Status, Ms: Ms}" \
  --analytics-query "
AppRequests
| where TimeGenerated > ago(1d)
| order by TimeGenerated desc
| take $count
| project
    Time = format_datetime(
      TimeGenerated, 'MM-dd HH:mm:ss'),
    Route = Name, Status = ResultCode,
    Ms = round(DurationMs)"
