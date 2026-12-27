#!/usr/bin/env bash
# Checks the deployed Static Web App
# serves what a Universal Link needs:
# the association file at its fixed
# address, as JSON, with no redirect,
# naming the app; and the page Plaid
# returns to.
#   check.sh <url>
# GitHub runs it after each deploy; it
# works from Cloud Shell too. A fresh
# deploy takes a moment to show, so it
# tries for up to two minutes.
# Tests shorten the tries and the pause.
set -euo pipefail
base=${1:?usage: check.sh <url>}
file=/.well-known/apple-app-site-association
app=com.gastly92.lessmoney
tries=${CHECK_TRIES:-12}
pause=${CHECK_PAUSE:-10}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Sets $code and $kind to the status and
# content type; the body goes to $work.
# Follows no redirect, as Apple doesn't.
code=
kind=
fetch() {
  local out
  out=$(curl -s -m 30 -o "$work/body" \
    -w '%{http_code} %{content_type}' \
    "$base$1") || out="000 "
  code=${out%% *}
  kind=${out#* }
}

# Prints what's wrong, or nothing.
problem() {
  local id
  fetch "$file"
  if [ "$code" != 200 ]; then
    echo "the file: $code, not 200"
    return
  fi
  case $kind in
    application/json*) ;;
    *)
      echo "the file: $kind, not JSON"
      return ;;
  esac
  id=$(jq -r \
    '.applinks.details[0].appIDs[0]' \
    "$work/body" 2> /dev/null || true)
  # A team ID, then the bundle ID: never
  # the placeholder in links/aasa.json.
  if ! grep -Eqx "[A-Z0-9]{10}\.$app" \
    <<< "$id"; then
    echo "the file: not this app's ID"
    return
  fi
  fetch /oauth/
  if [ "$code" != 200 ]; then
    echo "the page: $code, not 200"
  fi
}

n=0
while :; do
  wrong=$(problem)
  [ -n "$wrong" ] || break
  n=$((n + 1))
  if [ "$n" -ge "$tries" ]; then
    echo "FAIL $wrong."
    exit 1
  fi
  echo "Waiting ($wrong)..." >&2
  sleep "$pause"
done
echo "ok   the file and the page"
