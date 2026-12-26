# Where things stand

A handoff note for the next session: what
has shipped, what's left of the current
roadmap step, and the open follow-ups,
each with the evidence behind it. Update
it when an item closes or a new one
opens; delete what's done.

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
  the app itself didn't change. 0.5.0
  shipped as build 5 (Dec 17), 0.5.1 as
  build 6 (Dec 18, tag `v0.5.1-build6`),
  0.6.0 as build 7 (Dec 19, tag
  `v0.6.0-build7`); ship one only when
  asked.
- Roadmap 5, Plaid Sandbox end to end:
  the backend's Plaid routes, Key Vault
  and the Safari setup page
  (`site/link.html`; #12, #15), and the
  app's Bank screen and refresh (#14,
  #17). `docs/BACKEND.md`, "Plaid
  Sandbox", has how it works.
- On 2026-12-17 the maintainer linked,
  cancelled, reconnected and removed a
  Sandbox bank on the setup page from
  the iPhone. The first try stopped at
  "Couldn't reach the app": Azure
  answered the page's CORS preflight
  itself, so the page now sends none
  (#15).
- 0.5.0 showed only the accounts with
  transactions, and hid Plaid's
  transactions behind newer sample ones.
  0.5.1 (#17) reads every account from
  `/accounts/get`, says when Plaid is
  still getting a new bank's
  transactions, and drops sample data:
  the empty overview opens the Bank
  screen, and tests and screenshots use
  Sandbox-style `/api/sync` replies
  (`SeedData`). An account the bank no
  longer lists is closed
  (`Account.isClosed`, added to
  `SchemaV3` in place, with a delete and
  reinstall of 0.5.0): kept with its
  transactions, out of the totals.
- On 2026-12-18 the maintainer checked
  0.5.1 (build 6) on the phone:
  - All 16 Sandbox accounts show,
    401(k), IRA and loans included, and
    the totals add up.
  - Plaid's transactions show in Recent
    activity and in the widget.
  - Test reconnecting on the setup page
    flags the bank on the overview and
    the Bank screen, balances stay, and
    reconnecting clears the flag.
  - Removing the bank gives the empty
    overview. The widget's empty state
    wasn't looked at.
  - With the staging app stopped, a
    refresh shows "Couldn't refresh.
    Showing what's saved." on the
    overview and the Bank screen; Last
    refreshed, balances and transactions
    stay. After a restart the app's next
    refresh cleared it.
  - Azure's stored telemetry over 7 days
    held no query string, Plaid token,
    app token, client IP or Plaid ID
    (`docs/BACKEND.md`, "Checking the
    logs for secrets", has the queries
    and the result).
- In Sandbox a CD deposit and a Gusto
  payroll credit showed as money out.
  Likely Plaid's test data: real signs
  in roadmap 6 were right for a purchase
  and a refund, but that doesn't explain
  those two entries. Not confirmed until
  their original Plaid amounts are
  checked against the signs shown.

## Roadmap 6, the live pilot

Started on 2026-12-18; the checks it
could run passed on 2026-12-19. The rest
wait on later steps, as the maintainer
decided. Less Money stays a personal app
until a plan to launch it for others.

- Plaid's Trial plan covers it: free,
  real banks for new US or Canada teams
  made on or after 2026-04-15, with
  identity verification and Plaid's
  Master Services Agreement, usually
  approved automatically. Transactions
  and Balance are in it, and American
  Express and Citi are among its OAuth
  banks with no extra registration.
  10 bank links for good; Remove frees
  none. Upgrading is one-way and bills
  per linked bank monthly
  (`docs/BACKEND.md`, "Real banks").
- 0.6.0 (#20, build 7) lets the backend
  use Plaid's production environment
  beside Sandbox, keeps each
  environment's banks apart, hides Test
  reconnecting on real banks, and labels
  accounts "Plaid". `plaid-config` in
  Key Vault reads `production`.
- On 2026-12-19 the maintainer linked
  one Citi credit card on the setup page
  (1 of the 10 links used). Citi lists
  the access as "Plaid Trial", not Less
  Money: on the Trial, OAuth banks see
  Plaid's shared registration.
- Passed on the phone, 2026-12-19:
  - The card shows under Credit cards,
    labelled Plaid, with Citi's current
    balance as a positive amount owed;
    Owed and Net follow. Neither Citi's
    current balance nor the app's counts
    pending charges, and they still
    matched after new pending ones.
  - Signs: purchases show as money out,
    a refund as money in. That covers
    those two directions only; why
    Sandbox showed a CD deposit and a
    payroll credit as money out is still
    likely, not confirmed, Plaid's test
    data (above).
  - Pending charges show, marked
    Pending, refunds included; nothing in
    Citi's app was missing.
  - The widget shows the same newest
    three as the app and redraws with
    each refresh ("Updated" matches the
    card's "As of").
  - Timing of a normal purchase: Citi
    showed it within about an hour;
    Less Money and the widget only after
    Plaid fetched it, 7½ to 12 hours
    later. Every refresh in between
    reached Plaid (its Logs show each
    `/transactions/sync` and
    `/accounts/get` answered 200), and
    Plaid's Item Debugger showed the
    Item Healthy with no update since an
    hour after the link. The delay is
    Plaid's schedule, not the app's.
  - Telemetry after the first live
    link: no confirmed secret match in
    7 days of stored telemetry. Every
    count was 0 except 15 "37-char" rows,
    whose matches the second query
    classed by shape only: 8 known .NET
    frames, 17 name-shaped, none
    unverified. Shape alone doesn't
    prove what the value was or that
    nothing sensitive was logged
    (`docs/BACKEND.md`, "Checking the
    logs for secrets").
- Deferred by the maintainer:
  - Pending to posted (each charge shows
    once when it posts): the overview
    shows only the 3 newest, so it waits
    for the transactions screen
    (`docs/ROADMAP.md`, 9).
  - Amex and any further links: after
    the transactions screen too, to keep
    the checks uncluttered.
  - Remove revoking access: only with a
    plan to launch for other users
    (`docs/ROADMAP.md`, 11). A test needs
    a fresh link, as Remove frees none.

## Next: roadmap 7, widget refresh

The maintainer asked on 2026-12-19 for
the widget to refresh itself through the
day and on demand from a button on the
widget: the main reasons for the app
(`docs/ROADMAP.md`, 7). Today it shows
only what the app last saved, and
nothing refreshes it while the app stays
closed. The pilot found Plaid's own
schedule the main delay (above), so the
step also asks whether the Trial's
Transactions Refresh can make Plaid
check the bank on demand. The same
refresh action was also planned for
Shortcuts, Siri and Control Center; the
maintainer dropped those on 2026-12-25
(part 4 below).

Plaid's dashboard marks Transactions
Refresh as part of the Trial
(2026-12-20). The step is built in three
parts:

1. Refresh now asks Plaid to fetch from
   the banks, then syncs again over the
   next minute (0.6.1, `POST
   /api/refresh`, #25): on staging and
   TestFlight build 8. On the phone
   (2026-12-20) Plaid's log showed the
   refresh request and the syncs after
   it, and the note showed. Later that
   day new purchases showed after
   Refresh now, within its wait, but
   not after only opening the app,
   though Last refreshed moved: so
   0.6.4 (#28, merged) asks the banks on
   every refresh (opening the app and
   the widget's button too), and picks
   up the syncs still due when it's
   reopened soon after asking.
   0.6.2 (#26, merged, no TestFlight
   build of its own) makes the button
   answer at once: it says the banks
   are being asked from the tap, syncs
   without waiting for Plaid's answer
   (about 4 s on the phone), and keeps
   the note if the app is left and
   reopened.
2. A refresh button on the widget
   (0.6.3, #27, merged; on the phone
   with 0.6.4, TestFlight build 9,
   2026-12-21: the maintainer tried it
   and it works): it refreshes and redraws
   the widget with the app closed
   (since 0.6.4 asking the banks too).
   iOS runs it in the app's process
   (`RefreshIntent`, a
   `LiveActivityIntent`), so the token
   and the store stay the app's alone.
   The widget's Updated time is when a
   refresh last got every bank up to
   date, whoever saves the feed. After
   a failed refresh it keeps the rows
   and says "Couldn't refresh"
   ("Getting transactions" while Plaid
   prepares a new bank), also with no
   transactions. To
   prove on the phone, with the app
   suspended and with it force-quit:
   the button changes the widget's
   Updated time without opening the
   app; with the backend
   stopped it says "Couldn't refresh"
   and keeps the rows. If iOS doesn't
   run it with the app force-quit, the
   fallback is a sync in the widget's
   own process (`docs/ROADMAP.md`,
   "Where the sync runs").
3. Refreshing through the day. Put off
   on 2026-12-21: the maintainer wants a
   bigger widget and more transactions
   first. 0.7.0 (one PR at
   the maintainer's wish, to save Mac
   runner time) adds the large widget,
   with ten transactions where the
   medium one shows three, and the
   Transactions screen (roadmap 9):
   every transaction, newest first, by
   account and period, opened from the
   overview's Recent activity. It
   merged as #29; the maintainer saw
   the large widget and the screen on
   TestFlight build 10 on 2026-12-21.
   0.7.1 (#31, TestFlight build 11,
   uploaded 2026-12-22 without its tag:
   the tag's push was refused, as the
   template's `docs/CI-IMPROVEMENTS.md`
   describes) adds to the screen a
   search by name, custom dates and a
   range of amounts; the maintainer
   tried the filters there on
   2026-12-22 and found them useful.
   0.7.2 (#34, TestFlight build 12)
   makes the large widget show as many
   transactions as fit, up to sixteen,
   where ten left about a quarter of
   it empty at the standard text size.
   It also shows the custom dates as
   rows that open a calendar
   (`DateRow`): from 2026-12-23 iOS
   drew the system date picker's button
   a pixel off the picture recorded the
   day before, on the same runner
   image, Xcode and iOS, which failed
   `transactionsRange-large`. The
   maintainer saw the large widget
   fill its space on build 12 on
   2026-12-23.
   Still open: on the phone, picking a
   custom date from its row, the
   pending-to-posted check and the
   Amex link (roadmap 9).
   Then this, approved on 2026-12-24
   and built as 0.7.3 (#43, TestFlight
   build 13, tag `v0.7.3-build13`):
   - The app asks iOS to wake it in
     the background
     (`BGAppRefreshTask`, `Wake`) and
     runs the refresh the widget's
     button runs: ask the banks, sync,
     redraw the widget.
   - At least 2 hours on from each time
     the app opens or leaves and from
     each wake, so about 12 a day at
     most and likely fewer. Each one
     asks Plaid for fresh data, which
     the Trial includes and paid plans
     bill per request, so wakes are
     asked for only with the widget on
     and a token saved (not in the
     proposal; say if it should wake
     with the widget off too).
   - No exact times: iOS picks them by
     battery and how often the app is
     used. It stops when the app is
     swiped away, until it's next
     opened, and while Background App
     Refresh is off in Settings. Exact
     times aren't offered: part 4,
     which had them, was dropped.
   - iOS gives a wake about 30 seconds.
     When it says time is up, the
     wake's task is cancelled and its
     refresh stops with it, requests
     included (a `timed` refresh): what
     comes back anyway is dropped and
     it records no result, so the feed
     keeps its rows and the time a
     refresh last got everything, shows
     no "Couldn't refresh", and the
     next wake or refresh catches up
     (`WakeTests`, `WakeCutTests`).
   - CI can't run a wake: the simulator
     refuses to schedule one, and only
     iOS calls the task. The one line
     only iOS runs is the call in
     `LessMoneyApp`; a test checks
     `Info.plist` names the task.
   - To prove on the phone: leave the
     app in the background (not swiped
     away) for a day, with the widget
     on, and note the widget's Updated
     times. Then with Background App
     Refresh off in Settings: opening
     the app and the widget's button
     still refresh.
   - On 2026-12-25 the maintainer's
     widget said "Out of date": build
     13 had installed but hadn't been
     opened, and wakes are asked for
     only from the app. Opening it
     refreshed the widget; the
     day-long check is under way.
   - 0.7.4 (#45, TestFlight build 14,
     tag `v0.7.4-build14`): the overview
     says at its top what a refresh
     under way is doing ("Asking your
     banks…", then "Asked your
     banks…"), as the Bank screen
     does, so the app isn't left
     before it ends (the maintainer
     asked on 2026-12-25). When the
     banks answer with nothing newly
     asked, it says "Refreshing
     transactions…" until the first
     sync ends (`AskPhase.refreshing`).
     Also in 0.7.4: the widget's
     "Pending" is never cut off; a
     long name gives way instead (at
     large text both were cut:
     "Corner… Pendi…").
4. Dropped by the maintainer on
   2026-12-25: Shortcuts, Siri and
   Control Center. They use none of
   them; the widget's button is all
   they need. The locked-phone rules
   needed no decision either
   (`docs/ROADMAP.md`, 7, "Locked
   phone"): a locked phone's widget
   buttons are inactive, and a wake
   works after first unlock.

5. The widget refreshing itself (0.7.5).
   On 2026-12-25 the widget went from
   9:35 AM to past 3:48 PM Pacific with
   no update: Background App Refresh
   was on and Low Power Mode off, but
   the app had been swiped away, and
   iOS gives a swiped-away app no wakes
   until it's opened again. The
   maintainer wants refreshes without
   the app in the app switcher, at
   times iOS picks, keeping the
   widget's button. So the widget
   extension now fetches for itself
   when iOS reloads it
   (`docs/ROADMAP.md`, 7, "The widget
   refreshing itself";
   `docs/BACKEND.md`, "The app"): `POST
   /api/recent`, then `POST
   /api/refresh`, at most every two
   hours, with the token read from the
   Keychain in the App Group's access
   group.
   - Proven on the phone on 2026-12-26
     (0.7.5, TestFlight build 15, tag
     `v0.7.5-build15`): opened once at
     2:10 AM Pacific and swiped away,
     the widget said Updated 4:10 AM,
     two hours on to the minute. So
     the copied token reads from the
     widget, the deployed `recent`
     answers and ten seconds was
     enough.
   - Not known yet: how regular iOS
     keeps the reloads over a whole
     day.
   - Each fetch asks the banks, which
     paid Plaid plans bill per request
     (the Trial doesn't). Wakes and the
     widget share one pace, so
     together at most 12 a day per
     bank; refreshes the user starts
     come on top.
   - The background wakes (part 3) now
     do nothing the widget doesn't:
     proposed to the maintainer to
     remove them (`Wake`, the
     `BGAppRefreshTask` in
     `Info.plist`); not yet agreed.
     `Wake.plan` drops iOS's refusal to
     schedule without recording it.
6. Opening the app no longer asks the
   banks (0.7.6). The maintainer found
   a refresh on every open or return
   too much, and the "Asked your
   banks… can take a minute to show"
   note looked stuck (it stayed for
   the minute of follow-up syncs). Now
   opening or returning only syncs
   what Plaid has, saying nothing;
   pulling down on the overview asks
   the banks, as Refresh now and the
   widget's button do; and the note
   goes once the banks answered and
   the first sync ended. To check on
   the phone: the pull down (a UI test
   drags it, but the feel isn't
   tested).

What's left of roadmap 7 is a day of
the widget's reloads, whether to keep
the wakes, and whether the widget's
button works after a swipe-away.

## After that: roadmap 8, linking in the app

The maintainer wants linking, reconnecting
and removing banks done in the app, with
Plaid's iOS SDK, and the setup page
retired (`docs/ROADMAP.md`, 8). It needs a
domain for the Universal Link that Plaid's
OAuth return uses; the maintainer prefers
Azure, and the choice between the
backend's own address and Static Web Apps
is still open. Keep the setup page and
its tests until that ships.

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
