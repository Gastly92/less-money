#!/usr/bin/env bash
# Checks the deployed Function refuses
# requests without the right token, and
# that nothing it sends may be cached.
#   probe.sh <url>
# With TOKEN_FILE set, also checks that
# file's token gets the fake data.
# GitHub runs it after each deploy (no
# token); check.sh runs it with one.
set -euo pipefail
url=${1:?usage: probe.sh <url>}/api/accounts
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0

# Prints the status; headers and body go to
# $work. A cold start or a restart after a
# deploy answers 000, 404 or 5xx for a
# while, so wait out only those, up to 3
# minutes.
fetch() {
  local code tries=0
  while :; do
    code=$(curl -s -m 60 \
      -D "$work/head" -o "$work/body" \
      -w '%{http_code}' "$@" "$url" \
      || true)
    case $code in
      000|404|5??) ;;
      *) break ;;
    esac
    tries=$((tries + 1))
    [ "$tries" -lt 12 ] || break
    echo "Got $code; waiting for the" \
      "app..." >&2
    sleep 15
  done
  echo "$code"
}

expect() {
  local name=$1 want=$2 code
  shift 2
  code=$(fetch "$@")
  if [ "$code" != "$want" ]; then
    echo "FAIL $name: $code, not $want."
    failed=1
  elif ! grep -qi \
    '^cache-control: no-store' \
    "$work/head"; then
    echo "FAIL $name: cacheable."
    failed=1
  else
    echo "ok   $name: $code"
  fi
}

expect "no token" 401
printf 'Authorization: Bearer %s' \
  "not-the-token" > "$work/bad"
expect "wrong token" 401 -H "@$work/bad"

if [ -n "${TOKEN_FILE:-}" ]; then
  (umask 077
    printf 'Authorization: Bearer %s' \
      "$(tr -d '\n' < "$TOKEN_FILE")" \
      > "$work/good")
  expect "right token" 200 \
    -H "@$work/good"
  if ! grep -q '"fake": true' \
    "$work/body"; then
    echo "FAIL right token: not fake data."
    failed=1
  fi
fi

exit "$failed"
