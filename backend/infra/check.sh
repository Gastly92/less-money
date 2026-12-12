#!/usr/bin/env bash
# From Cloud Shell: checks the staging
# Function refuses requests without the
# token setup.sh made, and serves fake data
# with it. Prints no token or data.
set -euo pipefail
dir=$(dirname "$0")
# shellcheck source=backend/infra/common.sh
. "$dir/common.sh"

TOKEN_FILE=$token_file \
  "$dir/probe.sh" "$(output url)"
