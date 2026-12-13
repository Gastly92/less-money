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

Some requests to the staging app hang for
about 60 s before they reach the code;
the retry 15 s later answers at once. It
happened between each of `check.sh`'s
three requests, from this container, and
in the deploy's probe.

- Evidence: `logs.sh` on 2026-12-12 shows
  the requests that arrived running in
  4–7 ms warm and 330–440 ms cold
  (17:50:20, 17:51:36, 17:52:51 UTC). The
  timed-out ones never appear, so the
  wait is in Azure's front end or
  instance start, not in our code.
- Guess, untested: Flex Consumption's
  allocation with `maximumInstanceCount:
  1` (`main.bicep`).
- Next: time requests with `curl -w
  '%{time_total}'`, try a second
  instance or the HTTP concurrency
  setting, and see whether the waits go.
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
One option, the maintainer's call: a
GitHub workflow that queries the logs
with a separate read-only identity
(Log Analytics Reader only), so the logs
show in a run on the phone and an agent
can read them without signing in to
Azure. Agents never sign in to Azure.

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
