# Shared by the staging scripts, which
# source it. Names only: nothing secret.
# token_file is exported only because
# ShellCheck can't see the scripts use it.
# shellcheck shell=bash

group=rg-lessmoney-staging
deployment=lessmoney
# Cloud Shell keeps $HOME between sessions.
keep=~/.lessmoney
export token_file=$keep/staging-token

# An output of the last setup.sh run.
output() {
  az deployment group show \
    -g "$group" -n "$deployment" \
    --query "properties.outputs.$1.value" \
    -o tsv
}
