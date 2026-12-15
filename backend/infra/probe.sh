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

# Sets $code to the status and $took to
# the seconds it took; headers and
# body go to $work. A cold start or a
# restart after a deploy answers 000, 404
# or 5xx for a while, so wait out only
# those, up to 3 minutes. Once the app has
# answered, a wait is a stall: counted,
# and fails the run (docs/STATUS.md). Each
# wait says how far the request got, to
# show where it stalled.
# Tests shorten the 60 s limit per try
# and the 15 s pause between tries.
limit=${PROBE_LIMIT:-60}
pause=${PROBE_PAUSE:-15}
code=
took=
answered=0
stalls=0
fetch() {
  local out rc tries=0
  while :; do
    rc=0
    out=$(curl -s -m "$limit" \
      -D "$work/head" -o "$work/body" \
      -w "$timings" "$@" "$url") \
      || rc=$?
    code=${out%% *}
    # A transfer that failed after the
    # status arrived (curl timed out on the
    # body) is no answer, whatever the code.
    [ "$rc" = 0 ] || code=000
    case $code in
      000|404|5??) ;;
      *) break ;;
    esac
    [ "$answered" = 0 ] \
      || [ "$tries" -gt 0 ] \
      || stalls=$((stalls + 1))
    tries=$((tries + 1))
    [ "$tries" -lt 12 ] || break
    echo "Got ${out%% *}, curl exit $rc" \
      "(seconds to: ${out#* });" \
      "waiting for the app..." >&2
    sleep "$pause"
  done
  answered=1
  took=$(printf '%.2f' "${out##* }")
}

# Seconds to connect, finish TLS, get the
# first byte, and in all; 0 for a step
# that never happened.
timings='%{http_code} connect'
timings+=' %{time_connect}, TLS'
timings+=' %{time_appconnect}, first'
timings+=' byte %{time_starttransfer},'
timings+=' all %{time_total}'

expect() {
  local name=$1 want=$2
  shift 2
  fetch "$@"
  if [ "$code" != "$want" ]; then
    echo "FAIL $name: $code, not $want."
    failed=1
  elif ! grep -qi \
    '^cache-control: no-store' \
    "$work/head"; then
    echo "FAIL $name: cacheable."
    failed=1
  else
    echo "ok   $name: $code in $took s"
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

if [ "$stalls" -gt 0 ]; then
  echo "FAIL $stalls request(s) stalled" \
    "after the app had answered."
  failed=1
fi

exit "$failed"
