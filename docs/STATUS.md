# Where things stand

A handoff note for the next session: what
has shipped, what's left of the current
roadmap step, and the open follow-ups,
each with the evidence behind it. Update
it when an item closes or a new one
opens; delete what's done.

Last updated 2026-12-13, after PR #7.

## Shipped

- Roadmap 1–3: TestFlight 0.3.0 (build 4,
  tag `v0.3.0-build4`) has the overview
  and the widget. The maintainer checked
  all six widget steps on the phone.
- Roadmap 4, the staging backend (#6,
  #7; `docs/BACKEND.md`): deployed from
  `main` over OIDC. Resource group
  `rg-lessmoney-staging` in `westus2`,
  app `func-lessmoney-4hqp4zo4rt5xo`.
  The maintainer ran `setup.sh` from the
  phone; `check.sh` passed (no token and
  a wrong token get 401, the right token
  gets the fake data), and `logs.sh`
  showed the requests.
- `MARKETING_VERSION` is 0.4.0 (bumped in
  #6). No 0.4.0 build has gone to
  TestFlight: the app itself didn't
  change, so ship one only when asked.

## Roadmap 4: what's left

Two acceptance items need the maintainer:

1. Status on the phone: in the Azure app,
   Resource groups, then
   `rg-lessmoney-staging`, then the
   function app: it should say Running.
   Deploys also show at the repo's
   Deployments page.
2. Charges: a day or two after setup,
   Cost Management for the resource
   group in the Azure app. Record what it
   shows under "Charges seen" in
   `docs/BACKEND.md`.

Also check that the new `logs.sh` columns
(time, route, status, ms; #7) print as
intended. Nobody has run that version:
run it in Safari's Cloud Shell.

Then mark roadmap 4 done.

## Open follow-ups

### Minute-long waits before requests

Some requests to the staging app time out
after 60 s with no response; the retry
15 s later answers at once. It
happened between each of `check.sh`'s
three requests, from this container, and
in the deploy's probe.

- Observed: `logs.sh` on 2026-12-12
  shows the requests that got answers
  running in 4–7 ms warm and 330–440 ms
  cold (17:50:20, 17:51:36, 17:52:51
  UTC). The timed-out requests have no
  `AppRequests` row.
- Cause unknown. A missing row doesn't
  say where a request stalled: before
  Azure, in Azure before the code, or
  with its telemetry lost (request
  sampling is already off in
  `host.json`).
- Next: compare DNS, connect, TLS and
  time-to-first-byte timings (`curl -w`
  with `time_namelookup`,
  `time_connect`, `time_appconnect`,
  `time_starttransfer`) from more than
  one client, such as Cloud Shell, CI and
  this container. Only then try changes
  such as instance count or HTTP
  concurrency (`main.bicep`).
- Fix before roadmap 5: the phone will
  call this backend, and `probe.sh`'s
  retries only hide the wait.

### Template: order-aware launch retry

`run-tests.sh` reruns a shard when the
app never launched
(`launch-stall.py`, ios-template #47).
The template's AGENTS.md says "before any
UI test passed", but the script refuses
once any UI test passed anywhere in the
log, even after the stalled one.

- Evidence: run 49007099460 attempt 3
  (PR #7). The shard's first UI test,
  `OverviewTests.testSampleAccounts`,
  failed with "does not have a process
  ID" after 417 s. The three UI tests
  after it passed, so no retry.
- Fix: count only UI tests that passed
  before the first stalled test. Add that
  log as a case in `test_stall.py`.
- The maintainer is open to it riding
  along in ios-template v2.3.0 (with #49
  and #50); ask before opening it. Apps
  get it from the release's pin bump.

### Fewer app launches in UI tests

CI's macOS runners stalled on four runs
in two days: on #6, a hung terminate
(a7f61b0), and on d3e8367 a launch with
no process ID and a unit bundle that
stopped; on #7, a hung terminate, then
black posters plus launches with no
process ID, then a launch that never
came. Each launch on a 3-core runner
costs 10–15 s and is a chance to stall.

- Fix (template AGENTS.md, "What slows
  CI"): show screens within one launch,
  as Novarena does (`App.show`,
  `-screenJumps`), resetting what each
  screen depends on.
- `LocalizationTests` launches the app
  once per `ScreenID` and is the biggest
  win. Propose it as its own PR.

### Logs from the Azure app

`logs.sh` works only in Safari's Cloud
Shell (`docs/BACKEND.md`, phone notes).
Agents never sign in to Azure.

Keep request-level rows out of GitHub
Actions: this repo is public, and anyone
can download its workflow logs. A
read-only identity limits what a
workflow can query, not who reads the
output. Request-level rows stay behind
authenticated, private access (Cloud
Shell, the portal). A public workflow,
if still useful, may show only a
sanitized aggregate or pass/fail (say,
"N requests, M errors, last 24 h"),
above all before live financial sync.
The maintainer decides.

## Lessons from the first deploy

- Check every role ID against Microsoft's
  built-in roles docs: a wrong Website
  Contributor ID failed setup with
  `RoleDefinitionDoesNotExist`.
- GitHub's OIDC subject names the repo
  by ID, not `owner/name`
  (`AADSTS700213` until the federated
  credential matched):

  ```
  repo:Gastly92@262681076/less-money@1491552998:environment:staging
  ```
- `Azure/functions-action` with
  `respect-funcignore` deletes what
  `.funcignore` lists from the folder it
  uploads, in place. Package into a
  separate folder.
- Agents can't create GitHub
  environments or read their settings
  (the API proxy answers 403): the
  maintainer creates them.
- Walking the maintainer through Azure
  from the phone: Cloud Shell drops when
  they switch apps, so give each step
  whole, and make scripts safe to run
  again.
