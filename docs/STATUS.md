# Where things stand

A handoff note for the next session: what
has shipped, what's left of the current
roadmap step, and the open follow-ups,
each with the evidence behind it. Update
it when an item closes or a new one
opens; delete what's done.

Last updated 2026-12-17, roadmap 5
(Plaid Sandbox), parts 1 and 2 merged,
on the phone in 0.5.0.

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
- Roadmap 4 is done. On 2026-12-14 the
  maintainer checked from the phone:
  the function app shows Running,
  `check.sh` passed again, `logs.sh`
  (#7) printed time, route, status and
  ms newest first in Safari's Cloud
  Shell, and charges were under $0.01
  ("Charges seen" in `docs/BACKEND.md`).
- The minute-long waits before staging
  requests (#10): Python's default of one
  request at a time per instance, on a
  one-instance app. `perInstanceConcurrency`
  is now 16; the maintainer applied it on
  2026-12-14, `check.sh` passed with no
  waits, and the deploy after the merge
  answered in about 0.2 s.
- No 0.4.0 build went to TestFlight:
  the app itself didn't change.
  0.5.0 shipped as build 5 (Dec 17);
  `MARKETING_VERSION` is now 0.5.1;
  ship one only when asked.

## Now: roadmap 5, Plaid Sandbox

Part 1 (#12, `docs/BACKEND.md`,
"Plaid Sandbox"): the backend's Plaid
routes, Key Vault for the keys and each
bank's access token, and the Safari
setup page (`site/link.html`). Tested
with Plaid and Key Vault faked; nothing
has reached Plaid yet.

- To close part 1: the maintainer makes
  a Plaid account, registers the setup
  page as a redirect URI, runs
  `setup.sh` then `plaid.sh`, and links,
  cancels, reconnects and removes a
  Sandbox bank from the iPhone. An OAuth
  test bank (Platypus OAuth Bank) checks
  Safari's return. The first try
  stopped at "Couldn't reach the app":
  Azure answered the page's CORS
  preflight itself (#15 sends none).
  Then linking, cancelling,
  reconnecting and removing all worked
  from the iPhone (Dec 17).
- TestFlight 0.5.0 (build 5, tag
  `v0.5.0-build5`): the Bank screen
  refreshed and showed the Sandbox
  bank's checking, savings, CD, money
  market and card, but no transactions,
  and no investment or loan accounts.
  Plaid's sync lists only accounts with
  transactions in that page, so the
  backend now reads every account from
  `/accounts/get` (0.5.1), and the app
  says when Plaid is still getting the
  transactions. The transactions had
  come (48, Sep 20 to Dec 9, checked
  with `/api/sync` in Cloud Shell) but
  were hidden: Recent activity and the
  widget show the three newest, and the
  sample ones were dated Dec 11. So
  0.5.1 drops sample data: the empty
  overview opens the Bank screen, and
  tests and screenshots store
  Sandbox-style `/api/sync` replies
  (`SeedData`). An account the bank's
  list leaves out is closed
  (`Account.isClosed`, added to
  `SchemaV3` in place): kept with its
  transactions, out of the totals. The
  0.5.0 build on the phone needs a
  delete and reinstall first: its
  samples and store aren't cleared.
- Part 2 (#14;
  `docs/BACKEND.md`, "The app"): the
  Bank screen (app token in the
  Keychain, bound to the backend
  address it was saved for; refresh
  now), a refresh each time the app
  opens, one at a time (`Refresher`,
  `Syncing`), and `SchemaV3` (`Bank`,
  accounts' source IDs). A bank's run of
  pages is stored with its last cursor
  in one save, never in part; pending
  to posted, removals, restarts, a
  token changed mid-refresh, a bank
  that wants
  its sign-in again (flagged on the
  overview and the Bank screen) and a
  backend that's down (the saved data
  stays) are unit tested with fake
  replies. The widget follows the
  synced entries through `FeedSync`.
- To close part 2: after part 1's
  checks, a TestFlight build with the
  Sandbox bank's transactions on the
  overview and the widget, a refresh
  with the backend stopped, and Test
  reconnecting on the setup page
  flagging the bank in the app.

## Open follow-ups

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
