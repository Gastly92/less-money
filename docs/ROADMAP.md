# Less Money: roadmap

Proposed order, not commitments. Read the
[design plan](PLAN.md) before taking a PR.
Take one row at a time, start from current
main, and hand off a verified result before
starting the next. The first release target
is an internal TestFlight build, not an App
Store launch.

| PR | Change | Depends on | Done when |
| --- | --- | --- | --- |
| 1 | Bootstrap SwiftUI, CI, and TestFlight | This docs PR | The maintainer can open the starter build on iPhone. |
| 2 | Local model and overview | 1 | All four account types render from fake data. |
| 3 | Recent-transactions widget | 2 and a released ios-template widget CI update | The Home Screen widget works with fake data on iPhone. |
| 4 | Prove an authenticated Azure deploy | 1; can run after 3 | GitHub deploys a fake-data endpoint; phone maintenance and costs are verified. |
| 5 | Plaid Sandbox end to end | 3, 4 | Safari links a fake card and the widget updates from its synced data. |
| 6 | Private Amex/Citi pilot | 5 and maintainer approval | One real connection works first; both cards and freshness are then evaluated. |
| 7 | Widget refresh | 6 | The widget refreshes through the day with the app closed, and from a button on the widget. |
| 8 | Bank connections in the app (scrapped) | 5; after 7 | Linking, reconnecting and removing a bank all happen in the app, and the Safari setup page is retired. |
| 9 | Transactions screen and filters | 2; 6 informs fixes | Newest-first transactions can be searched or filtered without changing the widget. |
| 10 | Manual balances and CSV import (scrapped) | 2, 9 | An offline user can use both overview and transactions. |
| 11 | Self-hosting and release documentation (scrapped) | 6–10 as applicable | Another person can reproduce a fake-data build and understand what live setup requires. |
| 12 | Overview summary by kind, with Net cash | 9 | Each kind is one row with its sum, opening to its accounts, and Net cash shows. |
| 13 | Categories and longer history | 12 | Each stored transaction has Plaid's category, and new links ask for two years. |
| 14 | Spending screen | 13 | Money in, money out and the difference show by week, month, quarter and year. |
| 15 | Recurring and upcoming | 14 | Repeating charges and pay found in the history show with their next expected date. |

PRs 1–6 get the phone-only flow, overview and
widget into use. PR 7 keeps the widget
fresh with the app closed and refreshes it
from the widget. PR 8 moves bank linking
from Safari into the app. PR 9 builds the
full history UI. Do not put off the
maintainer's iPhone checks until release.

On 2026-12-28 the maintainer scrapped PRs
8, 10 and 11 (each section below says
why). The same day the maintainer
described what comes next, PRs 12–15
below: the views of Rocket Money the
maintainer uses most, built here. What
the maintainer decided for them is in
[STATUS.md](STATUS.md), "Next".

## 1. Bootstrap from ios-template

Follow
[Into an existing repo (for Claude)](https://github.com/Gastly92/ios-template/blob/main/docs/NEW-APP.md#into-an-existing-repo-for-claude). On the bootstrap branch, copy in the
template with `git archive` and commit that
import unchanged, preserving these planning
docs. Run
`.github/scripts/setup-app.sh LessMoney`
(confirm the product and bundle identifiers
with the maintainer), then follow
[Setting up a new repo (for Claude)](https://github.com/Gastly92/ios-template/blob/main/docs/NEW-APP.md#setting-up-a-new-repo-for-claude)
from step 3. Keep the generated callers
pinned to the template release and use its
scripts from `.ci`; do not hand-copy or fork
the shared workflows. Make generic CI fixes
upstream and take the release here by bumping
the pin.

Keep starter tests green and verify an
internal TestFlight build on the maintainer's
iPhone. Record the signing and deployment
steps they actually used. The maintainer
handles account enrollment, signing access,
and agreements. No backend, syncing, or live
account connection. In PR 2 follow
[Replacing the sample (for Claude)](https://github.com/Gastly92/ios-template/blob/main/docs/NEW-APP.md#replacing-the-sample-for-claude)
to add the first real screen while preserving
the template's test pipeline.

## 2. Local overview with fixtures

Introduce provider-neutral account and
transaction models, a local store, and
fixture data. Support checking, savings,
credit-card debt, and investment balances
without requiring an institution link. Use
decimal amount handling and explicit
currency; avoid counting credit liabilities
as assets or computing a net total across
currencies without a conversion policy. Show
source and as-of time, with empty and stale
states. Test totals, missing balances,
liabilities, multiple currencies, and
newest-first tie ordering. Snapshot every new
screen under the template's conventions. No
cloud storage or full transaction list yet.

## 3. First Home Screen widget

**Upstream prerequisite:** Before taking this
PR, propose and land an opt-in widget change
in `ios-template`, then wait for a release.
The current upload workflow signs and checks
the main app only; its coverage script
selects only the app target. The template
change must sign and verify the widget's
`.appex` and the host app with matching App
Group entitlements, and make the extension's
coverage policy explicit. Prefer gating the
extension target; if the widget is only a
thin adapter over shared, tested code,
document and verify that policy rather than
silently dropping coverage. Exercise the
export checks on a sample widget and verify
an app without widgets still follows the
existing path. Adopt the released pin here
before implementing the widget. This roadmap
does not authorize template code or a
release.

Add a WidgetKit target and App Group to app
and widget signing and verify both
entitlements in an actual TestFlight install.
The app writes a narrow cached snapshot; the
widget shows the latest few transactions from
fixtures and a last-sync label. Include
disabled, empty, stale, and hidden-detail
states, with a tap opening the app. No
network client or provider token in the
widget. Test that snapshot generation limits
fields and rows and doesn't drop the last
good data on failure. On iPhone, add the
widget, change fixtures in the app, and
verify it updates and respects the privacy
controls.

## 4. Prove Azure hosting and deploy controls

Add a small `backend/` Function with a
fake-data route, plus a reproducible staging
setup and GitHub Actions deploy workflow.
Keep build/test on PRs, deploy only through
the intended protected branch/environment.
Use a scoped GitHub OIDC deployment identity
and a separate runtime identity; no
long-lived Azure deploy key. Put the
resources in an isolated resource group,
choose Flex Consumption without always-ready
instances, and document the storage, logging,
budget alert, and teardown. The maintainer
runs the reviewed one-time setup in iPhone
Azure Cloud Shell.

Acceptance: deploy from GitHub, verify
anonymous and invalid requests are rejected,
fetch only fake data with the intended
credentials, and find status and sanitized
logs on iPhone. Record any step that required
unsupported mobile UI, any charges that
appeared, and how to tear it down. If the
phone-only workflow is blocked, pause and
resolve that before implementing live sync.
No real accounts or tokens.

Status: done. Deployed in #6 and #7;
the maintainer checked status, logs and
charges from the phone on 2026-12-14
([BACKEND.md](BACKEND.md), "What it
costs").

## 5. Plaid Sandbox end to end

Put private browser linking behind
authentication, exchange Link tokens on the
server, and wire an incremental Transactions
feed to the app. Use separate Sandbox
settings and secrets. Verify the iPhone
Safari return flow rather than assuming it
works; include a cancelled/failed link and a
reconnect path. Verify app launch and manual
refresh, then widget refresh from the local
cache. Keep the rest of the app usable when
the service is down.

Tests: fixtures for additions, modifications,
deletions, duplicate pages, pending-to-posted
replacement, failed sync and restart. Treat
provider IDs as source-specific keys and
persist updates before advancing the cursor.
Verify only intended fields reach the widget;
no tokens, account identifiers, or
real-looking fixture payloads in logs. No
automatic schedule, public service, or live
Trial Items in this PR. Before it ships,
inspect the request telemetry Azure stores
(full URLs, client details), or redact it
on the way in, so no token, OAuth return
parameter or account identifier is kept.

Status: done. Part 1, the backend and
the Safari setup page (#12, #15), and
part 2, the app (#14, #17). The
maintainer checked TestFlight 0.5.1
on the phone on 2026-12-18,
including a refresh with the backend
stopped, and the request telemetry
held no token, query string, client IP
or Plaid ID (results in
[STATUS.md](STATUS.md); how to run the
telemetry check again in
[BACKEND.md](BACKEND.md#checking-the-logs-for-secrets)).

## 6. Personal live-data pilot

Recheck Plaid eligibility, Azure costs, and
the proposed token handling before the
maintainer connects a card. Add only the
read-only product needed for the pilot.
Maintainer authorizes the institution in
Safari; no passwords, MFA codes, statements,
or tokens in agent chat. Link one target card
first, then the other of Amex and Citi if the
first works. Reuse Items when reconnecting
rather than repeatedly creating them. Store
live Plaid secrets and tokens in Key Vault,
limit access to the runtime identity, and
ensure production values are absent from
previews, CI, and test logs.

Verify the overview shows a supported card
balance with correct sign, the widget shows
the recent feed, and disconnect clears the
local cache and revokes access. Compare the
timestamp of a normal purchase with issuer
availability, Plaid availability, and widget
display separately. Note support for pending
charges, gaps, delays, and any costs without
recording actual merchants or amounts in the
PR. Accept with known limitations, adjust the
design, or fall back to manual/import or a
recent-alerts widget. No app-wide promise of
live checking, savings, or investment support
yet.

Also check here what Sandbox couldn't
settle: in Sandbox, a CD deposit and a
payroll credit (Gusto) showed as money out.
That is thought to be Plaid's test data, not
the app's sign handling (`lessmoney/feed.py`
makes money out negative), but it was not
confirmed. Compare the signs of a real
purchase, payment and refund. Run the
telemetry check
([BACKEND.md](BACKEND.md#checking-the-logs-for-secrets))
again after the first live link.

Status: one Citi card linked on
2026-12-19. Balance and sign, a
purchase and a refund's signs, pending
charges, the widget and timing passed;
the telemetry check found no confirmed
secret match (shape classes only). The
Sandbox CD deposit and payroll credit
signs stay likely Plaid's test data, not
confirmed, and set aside by the
maintainer on 2026-12-28. Plaid's
schedule, not the app, made a purchase
take 7½ to 12 hours to show
([STATUS.md](STATUS.md)). Deferred by the
maintainer: pending to posted and
further links (Amex) until step 9, and
Remove until a plan to launch for other
users (step 11). Less Money stays a
personal app until then. Amex and Wells
Fargo were linked on 2026-12-28, when the
maintainer also reported that no charge
had shown twice on posting.

## 7. Widget refresh

The maintainer asked for this on
2026-12-19: the widget refreshing itself
through the day, and on demand from the
widget, are the main reasons for the app.
It comes right after the live pilot,
whose timing checks inform the approach,
and before linking moves into the app.

Until then the widget shows only what
the app last saved: the app syncs when
it opens or comes back and on Refresh
now, then redraws the widget. Nothing
refreshes it while the app stays closed.

**Asking the bank (part 1, 0.6.1).**
The pilot found Plaid's own schedule the
delay, so a refresh that only syncs
fetches nothing newer. Refresh now on
the Bank screen first asks Plaid to
fetch each bank's newest transactions
(`POST /api/refresh`, Plaid's
`/transactions/refresh`) while it syncs,
and syncs again 5, 15, 30 and 60 seconds
after Plaid's answer, since Plaid
fetches after it answers. The backend
asks a bank at most once in five
minutes. If a bank
couldn't be asked, the screen says so
even when the sync worked. At first the
refresh the app runs when it opens only
synced; since 0.6.4 it asks the banks
too, like the widget's button: on the
phone (2026-12-20) new purchases showed
after Refresh now but not after opening
the app, though Last refreshed moved.
Since 0.7.6 opening only syncs again,
without a word on screen, and a pull
down on the overview asks the banks:
with the widget fetching for itself,
the maintainer found asking on every
open too much (2026-12-26).
The widget button and the timed
refresh below build on this call. To
prove on the
phone: a card purchase the issuer
shows as pending appears within minutes
of Refresh now, not hours.

**Through the day.** Best-effort refresh
at a preferred interval: background app
refresh (`BGAppRefreshTask`), the
widget's own timeline asking iOS to
reload it and syncing then, or both. iOS
picks the times within a daily budget,
so no exact schedule is promised. Choose
the interval and the approach from the
pilot's timings (issuer, Plaid, widget).

Part 3 (0.7.3) built it with background
app refresh alone (`BGAppRefreshTask`):
the app asked iOS for a wake at least
two hours on and ran what the widget's
button runs. iOS gives a swiped-away
app no wakes, so part 4 below replaced
it, and 0.7.7 removed the wakes.

**On demand.** A refresh button on the
widget (an App Intent, iOS 17+) that
syncs and redraws it without opening the
app: WidgetKit reloads the widget once
the intent's `perform()` returns, and
`.invalidatableContent()` dims what will
change while it runs. iOS has no
built-in refresh gesture for widgets;
the button is the refresh.

Part 2 (0.6.3) builds it:
`RefreshIntent` is a
`LiveActivityIntent`, which iOS runs in
the app's process, starting the app in
the background if need be, so nothing
is shared with the widget's process
([Adding interactivity to widgets](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities)).
The app syncs (`WidgetRefresh`), saves
the feed itself, since no screen is up
to do it, and reloads the widget. At
first it only synced; since 0.6.4 it
asks the banks too and syncs twice more
(5 and 15 seconds on), saving the feed
each time. The feed is
dated when a refresh last got every
bank up to date, whoever saves it (the
widget's button or the open app,
`FeedSync`), so only a finished refresh
makes it newer. One that fails keeps
the rows and marks it "Couldn't
refresh"; one that finds Plaid still
getting a bank's transactions marks it
"Getting transactions". With no token
to read, the feed stays as it is. Still
to prove on the phone, with the app
suspended and with it force-quit.

**The widget refreshing itself (part 4,
0.7.5).** Background wakes turned out
not to be enough: on 2026-12-25 the
widget went six hours without one, with
Background App Refresh on, because the
app had been swiped away, and iOS wakes
no app after that until it's opened
again. The maintainer wants the widget
to refresh without the app in the app
switcher, at times iOS picks. So the
widget extension fetches for itself
each time iOS reloads its timeline,
which doesn't depend on the app
(`FeedFetch`): it asks the backend for
the newest transactions (`POST
/api/recent`), keeps them in its own
file beside the app's feed, then asks
the banks (`POST /api/refresh`) so the
next reload has their newest. It asks
iOS for a reload two hours on; iOS
decides when, within the widget's daily
budget. It reads the token from the
Keychain, in the App Group's access
group (below), and leaves the app's
store, cursors and feed alone, so there
is nothing to migrate and no second
sync to keep in step. The app's feed
still decides whether the widget shows
anything and whether details show:
what the widget fetched is used only
when newer and fetched under the same
setting and for the same saved token,
and a reload after such a change draws
at once without the network. A fetch
that ends after one is dropped, and
the app drops the widget's rows itself
as it saves one. Fetches are at least
two hours apart. The widget's button
still refreshes in the app, also after
the app is swiped away. It works on the
phone (2026-12-26), so 0.7.7 removed
the background wakes.

**Dropped: the same intent elsewhere.**
A "Refresh Less Money" action in
Shortcuts and Siri, and a Control Center
and Lock Screen control, were planned
here. The maintainer dropped them on
2026-12-25: they use none of them, and
the widget's own button is all they
need. With them goes the timed
Shortcuts automation, so refreshes
through the day are the widget's own,
at times iOS picks.

**Locked phone.** Nothing here needs a
decision of its own; Apple's
documentation settles what's left. On a
locked phone a widget's buttons are
inactive until the person unlocks it,
so the refresh button never runs
unattended there. The widget's own
fetch can come while the phone is
locked: the token is kept after first
unlock, this device only, so it works
then. Before first unlock after a
restart the token can't be read: the
fetch does nothing and the last feed
stays.
[Widget interactivity](https://developer.apple.com/documentation/WidgetKit/Adding-interactivity-to-widgets-and-Live-Activities)
·
[Keychain accessibility](https://developer.apple.com/documentation/security/ksecattraccessibleafterfirstunlockthisdeviceonly)

**Where the sync runs.** What follows
was written before part 4, which took
its fallback in a narrower form: the
extension fetches rows for the widget
alone, never the store's sync, and the
Keychain record is shared through the
App Group's name, which works as an
access group without an entitlement of
its own. Until then the widget
extension read only the feed file
in the App Group
(`group.com.gastly92.lessmoney`). The
token and the backend address it was
saved for are one Keychain record in the
app's own access group, after first
unlock, this device only (`Tokens`,
`Pairing`), and only the app opens the
store (`AppStore`). Prefer a sync the
app runs itself, if it can run without
bringing the app to the foreground. A
widget button's App Intent runs in the
extension by default, so prove the
chosen no-open path on the iPhone, with
the app suspended and with it
force-quit, before relying on it. If the
extension must sync, share that Keychain
record through a Keychain access group
(an entitlement, with its signing
setup), keeping the token and address
paired and device-only. Never put the
token in the App Group's container, the
feed file or shared settings. Check
where SwiftData keeps the store too: if
it has to move, that is a migration that
must not lose data. Keep one sync at a
time across app and widget, and store
each bank's pages with its cursor in one
save, as `Syncing` does now.
[Keychain access groups](https://developer.apple.com/documentation/Security/sharing-access-to-keychain-items-among-a-collection-of-apps)
·
[Widget interactivity](https://developer.apple.com/documentation/WidgetKit/Adding-interactivity-to-widgets-and-Live-Activities)

**What it shows.** When the data was
last refreshed, and the last good feed
on a failed refresh, marked stale, never
a false empty state.

**Tests.** Unit tests for when to sync
and what's stored, and snapshots of the
refresh button and a failed refresh. On
the phone: the widget updates with the
app closed; after the button, the Home
Screen widget's last-refreshed time
changes, not just the action finishing;
before first unlock, the last feed stays
and nothing claims success; with the
backend stopped the last feed stays;
with Background App Refresh off, opening
the app and the button still work. Note
how fresh the widget stays over a normal
day. The pilot found Plaid's own delay
the limit (step 6): refreshing more
often only fetches what Plaid has.
Plaid's dashboard marks Transactions
Refresh as part of the Trial (seen
2026-12-20), while its billing page
bills `/transactions/refresh` per
request on paid plans: check the price
before leaving the Trial, and before a
timed refresh calls it many times a
day. A scheduled Function or a Plaid
webhook ([PLAN](PLAN.md)) stays a
separate decision, with its cost and
the retention and cursor design first.
No widget push infrastructure unless
measured behavior warrants it.

## 8. Bank connections in the app

Status: scrapped by the maintainer on
2026-12-28, after putting it off on
2026-12-27; linking stays on the Safari
setup page ([STATUS.md](STATUS.md),
"Decided", has why; the Static Web App
for the Universal Link was built and
taken out again within #55). Revisit
only if a way to launch the app comes
up, which the maintainer expects only
without Plaid. What follows is the plan
as it stood.

Move linking, reconnecting and removing a
bank from the Safari setup page
(`site/link.html`) into the app's Bank
screen, with Plaid's iOS SDK (LinkKit).
The maintainer asked for this on
2026-12-18. It comes after the live pilot,
so the pilot runs on the setup page that
step 5 proved, and after widget refresh
(step 7). Until this ships, keep the
setup page and its tests as they are.

**The app.** The Bank screen gets Link a
bank, Reconnect (Link's update mode, for a
bank flagged as wanting its sign-in) and
Remove, and Plaid's Sandbox Test
reconnecting (`items/reset`) somewhere
only Sandbox banks show it. The app calls
the routes the setup page uses today
(`link/token`, `{"item": id}` for update
mode, `link/exchange`, `items`,
`items/remove`) with its token in the
`Authorization` header, as `sync` does,
then refreshes. Access tokens still never
leave the server. Link's success has two
paths, as in `site/link.js`: only a new
bank calls `link/exchange`. A reconnect
calls nothing but the refresh, since
update mode keeps the Item and its access
token
([update mode](https://plaid.com/docs/link/update-mode/#using-update-mode)).
Keep one LinkKit success callback from
exchanging a reconnected bank's token as
if it were new. Wrap LinkKit behind a
small protocol so tests fake it (the
coverage rule in AGENTS.md), and list
what only the SDK's own screens draw in
`.github/unpictured.txt`. Add the Swift
package to `project.yml`, pinned exact,
and check Dependabot covers it. Update
`PrivacyInfo.xcprivacy` and
`site/privacy.html` for Plaid Link
running inside the app, and check the
SDK's own privacy manifest. Bump to 0.7.0.

**The backend.** `link/token` puts
`LINK_REDIRECT` (the setup page) in each
Link token. The app needs its own redirect
URI, so add a second setting the app's
request picks, keeping both while the
setup page lives. Sandbox stays fixed in
`lessmoney/plaid.py` unless step 6 has
changed that.

**The redirect URI.** Plaid's OAuth guide
says an iOS app needs an https redirect
URI, usually a blank page, with no query
parameters, added to the dashboard's
Allowed redirect URIs and passed as
`redirect_uri` to `/link/token/create`. It
must be a Universal Link for app-to-app
sign-in (in the US, Chase and Chime at the
time of writing), which needs LinkKit
5.1.0 or later to test in Sandbox.
[Plaid OAuth guide](https://plaid.com/docs/link/oauth/)

A Universal Link needs its domain to serve
`/.well-known/apple-app-site-association`
over https, with a valid certificate and no
redirects, and the app's
`com.apple.developer.associated-domains`
entitlement to name the domain
(`applinks:<domain>`). Apple's CDN fetches
the file, so it must be public.
[Supporting associated domains](https://developer.apple.com/documentation/xcode/supporting-associated-domains)
GitHub Pages can't serve it here: the
project page lives at
`gastly92.github.io/less-money/`, and the
file has to sit at the domain's root.

**Which domain: decide with the
maintainer.** They prefer Azure. Neither
option has been tried; confirm each point
against the linked docs first.

- **The backend's own address**
  (`func-lessmoney-….azurewebsites.net`).
  Every route sits under `/api/` today;
  `routePrefix` set to `""` in
  `host.json` removes that prefix
  ([HTTP trigger docs](https://learn.microsoft.com/azure/azure-functions/functions-bindings-http-webhook)),
  so each route then spells out `api/`,
  plus a route serving the file as JSON.
  Untried: whether a route can start with
  `.well-known` on Flex Consumption. The
  catch: Application Insights stores full
  URLs. If the Universal Link ever opens in
  Safari instead of the app, Plaid's
  `oauth_state_id` lands in Azure's logs,
  which step 5 kept out by putting the
  return on GitHub Pages. This needs the
  query string kept out of telemetry, and
  the telemetry check run again.
- **Azure Static Web Apps, Free plan.**
  A new resource in `main.bicep`, deployed
  from GitHub, with its own
  `….azurestaticapps.net` address. The
  plans page calls Free "for personal
  projects", with no SLA, 2 custom domains
  and free certificates
  ([plans](https://learn.microsoft.com/azure/static-web-apps/plans));
  check the price and quotas before
  creating it. Serve the file with a route
  header `Content-Type: application/json`
  in `staticwebapp.config.json`
  ([configuration](https://learn.microsoft.com/azure/static-web-apps/configuration)),
  and check that the `.well-known` folder
  deploys (the docs don't say) with
  `curl -I` on the deployed file. Its
  requests stay out of the Function's
  Application Insights.

Outside Azure, the maintainer's own
github.io user site or a custom domain
would also work.

**Setup the maintainer does.** Enable
Associated Domains on the App ID in the
Apple Developer site. Add the entitlement
to `LessMoney/LessMoney.entitlements`,
which `testflight.yml` already names, so
the shared workflow signs it in and
`entitlements.sh` checks it; run it with
`upload` off first. Add the new redirect
URI to Plaid's Allowed redirect URIs.

Tests: linking stores nothing until
`link/exchange` succeeds and the refresh
after it stores the bank; leaving Link
stores nothing; a reconnect makes no
`link/exchange` call, keeps the same bank
and Item, and clears the flag; Remove
takes the bank, its accounts and
transactions off the phone; with the
backend unreachable, linking and removing
say so and what's saved stays. Snapshot
each new Bank screen state.

On the phone, repeat step 5's checks from
the app: link a Sandbox bank (`user_good`,
`pass_good`), an OAuth test bank (Platypus
OAuth Bank) that returns to the app,
cancel, Test reconnecting and reconnect,
Remove, and a refresh with the backend
stopped ([BACKEND.md](BACKEND.md#day-to-day),
"Stop and start"). Then run the telemetry
check
([BACKEND.md](BACKEND.md#checking-the-logs-for-secrets))
again.

Once that passes, retire the setup page:
delete `site/link.html` and its tests, the
CORS answer and body token
(`LINK_ORIGIN`), `LINK_REDIRECT`, and its
entry in Plaid's Allowed redirect URIs,
and update `docs/BACKEND.md`. No live
institutions beyond what step 6 approved.

## 9. Full transactions screen

0.7.0 builds the screen with account and
period filters (`TransactionsView`,
`Ledger`). 0.7.1 adds a search by name,
custom dates and a range of amounts
(`Ledger.Filter`). Of the phone checks
below, by 2026-12-28: the custom dates
filter correctly, though their calendar
sheet came up cut off; no charge showed
twice on posting; a stale pending row
and a changed posted amount stay
unverified ([STATUS.md](STATUS.md),
"Checked on the phone" and "Open
follow-ups").

Make the existing model browsable, sorted
newest first by default. Add account and date
filters, then text search if straightforward;
keep pending/posted labels and stale/error
states. Ensure filtering doesn't accidentally
alter the widget feed. Add unit tests for
sorting, filters and updates plus screen
snapshots. Confirm the display on iPhone with
synthetic data and preserve the cache when
offline. No spending reports or budget system
in this PR.

On the phone, with the live card: when
pending charges post, each shows once and
no longer pending, including one whose
posted amount differs from the pending
one (a fuel hold). Plaid lists known
Citibank Online issues here (pending and
posted duplicates, stale pending, a
changed posted amount missing): a
duplicate may be Citi's data, so check
Plaid's Item Debugger before blaming the
app. The pilot deferred this check, and
the next bank links, to this step: Amex
and Wells Fargo, linked on 2026-12-28.
The maintainer reported that day that
over a few days no charge had shown
twice; a stale pending row and a posted
amount that differs weren't looked for
and stay unverified.

Ideas from the maintainer's first try of
the filters (2026-12-22), written
down, not planned:

- The filters are useful; how they look
  and feel can improve later.
- Filters for the widget: let it list
  only the transactions the user cares
  about (say one account, a name or a
  range of amounts) rather than just the
  newest ones. To settle if it's built:
  where the filter is set (the widget's
  settings in the app, or the widget's
  own edit screen through an App Intent
  configuration), whether each widget
  can have its own, and how the feed
  stays narrow, since the app would
  filter before saving it
  (`WidgetFeed`).

## 10. Offline and coverage gaps

Status: scrapped by the maintainer on
2026-12-28: manual balances and CSV
import weren't the maintainer's idea.
Nothing was built. What follows is the
plan as it stood.

Let users enter balances with as-of dates and
import a statement CSV via Files. Show a
preview and report skipped or duplicate rows
before updating the store. Document supported
input shapes and test import with synthetic
statements, refunds, masked account labels,
duplicate imports, and different date and
currency formats. Manual investment balances
are enough initially; propose a separate
provider test for brokerage holdings,
transaction history, and permission
boundaries before promising automatic
investment data. Reassess checking and
savings coverage separately as well.

## 11. Self-hosting and distribution

Status: scrapped by the maintainer on
2026-12-28, as the app can't be launched
for others for now
([STATUS.md](STATUS.md), "Decided").
Nothing was written, and the Remove
test below goes with it. What follows
is the plan as it stood.

Write an iPhone-first setup guide: fork,
fake-data TestFlight build, own Plaid team,
Azure resources and OIDC, secrets, first
link, reset/revoke, monitoring and teardown.
Explain what can cost money, 90-day
TestFlight expiry, and what differs for
another developer installing their own build.
Include only fake data and placeholder
settings. Decide with the maintainer whether
and under which license to publish the
repository; no visibility change in an
implementation PR without approval. If
considering a public App Store release,
separate it from the self-hosted beta and
confirm name availability, privacy
disclosures, provider terms, and App Review
requirements. Do not launch a shared backend
or assume a Trial account is a public
service.

Before launching for anyone else, test
Remove on a real bank: the app's
removal ends the Item at Plaid, its data
leaves the phone, and the bank's list of
connected apps drops it (on the Trial,
listed as "Plaid Trial"). It needs a
fresh link, since Remove frees no Trial
slot; the pilot deferred it to here.

## 12. Overview summary

Status: built in 0.8.0 (`Overview`,
`SumRow`), with the calendar sheet's
fix. Neither is checked on the phone yet
([STATUS.md](STATUS.md), "Next").

Asked for by the maintainer on
2026-12-28, as the view to put front and
center: Rocket Money's dashboard card,
which shows one row per kind of account
with its sum and opens to the accounts.
Take the idea, not the look: build it
from system lists, disclosure rows,
SF Symbols and text styles.

- At the top of the overview, one row per
  `AccountKind` that has open accounts:
  the kind, the sum of its balances, and
  a control that opens to its accounts
  (today's `AccountRow`, with as-of and
  out-of-date marks as now). Closed by
  default.
- Blocks, in this order: Checking, Credit
  cards and **Net cash**; Savings and
  Investments; Loans; Other accounts.
  Loans already are a kind
  (`AccountKind.loan`) and get their own
  block.
- Net cash is checking minus what's owed
  on credit cards: plain subtraction,
  with a short note saying so. It shows
  when the user has either kind.
- Keep today's rules: sums are per
  currency and never added across
  currencies (a row shows one amount per
  currency), an account with no balance
  is left out and counted in the note,
  closed accounts show nowhere.
- The sums and Net cash are worked out in
  `Overview` (`Models/`) and unit tested;
  the view only draws them.
- The summary replaces today's Held,
  Owed and Net totals and the account
  sections under each kind (decided,
  D1).
- A `ScreenID` for the closed and the
  opened state, so both get snapshots;
  record the images again
  (`record-snapshots`), and update the
  App Store shots and captions that show
  the overview.
- No backend or stored-model change.
- Bundled, as the maintainer chose: the
  calendar sheet's fix
  ([STATUS.md](STATUS.md), "Open
  follow-ups"). Check both on the phone.
- Version 0.8.0.

Possible later, not planned: a Net cash
widget (the maintainer's idea).

## 13. Categories and longer history

Status: built in 0.8.1; how it works is
in [BACKEND.md](BACKEND.md),
"Categories". Not run against real banks
yet ([STATUS.md](STATUS.md), "Next").

Groundwork for 14 and 15, in the backend
and the store. The maintainer agreed to
sending categories to the phone (D2).

Why: money in and money out can't be
told from signs alone. A card payment is
money out of checking and money in on
the card, and a transfer to savings
leaves one account and enters another;
counted as they are, both inflate
spending and income. Plaid labels each
transaction with a category
(`personal_finance_category`: a primary
such as `INCOME`, `TRANSFER_IN` or
`LOAN_PAYMENTS`, and a detailed one such
as `LOAN_PAYMENTS_CREDIT_CARD_PAYMENT`),
which the backend drops today on purpose
(`lessmoney/feed.py`).

- Backend: `sync` adds the primary and
  detailed category to each transaction.
  `recent` (the widget's rows) stays as
  it is. Read Plaid's reference first for
  which taxonomy version the app gets and
  pin it in the request.
- Backend: ask for 730 days of history on
  a new link (`DAYS`, 90 today). Plaid
  applies it only when Transactions is
  first added to an Item, so the three
  banks linked keep their 90 days, which
  the maintainer accepted (D4).
- App: `Entry` stores the two categories.
  That is a new schema version with a
  migration stage and a test that a
  0.8.0 store opens (`Models/Schema.swift`
  has the steps), not an edit in place.
- App: transactions stored before this
  have no category. Read the history once
  more (from an empty cursor) only to
  fill them in: that pass never adds or
  deletes a row.
- Say what is sent and stored where:
  `docs/BACKEND.md`, the privacy page and
  manifest if they change.
- Version 0.8.1. Nothing new on screen.

## 14. Spending screen

Done (0.9.0). The maintainer's second
view (2026-12-28): money in and money
out for a week, month, quarter or year, after
Rocket Money's Spending tab. Without its
budget part: no budgets are planned
([PLAN.md](PLAN.md), scope).

- A period control (Week, Month, Quarter,
  Year), a strip of the latest periods
  with a bar each for money in and money
  out, and for the chosen period three
  rows: Income, Total spend and the
  difference.
- What counts as income, spending or
  neither was agreed on 2026-12-29 (D5
  to D8 in [STATUS.md](STATUS.md)); the
  exact rule is in
  [BACKEND.md](BACKEND.md), "What
  counts". What it can't place shows as
  Unclassified, never silently in a
  total or out of one.
- A category is Plaid's guess, not
  proof, so each transaction has a Count
  as choice, which Automatic undoes.
- Worked out in `Models/` and unit
  tested: each of those cases, refunds,
  transfers and card payments, a
  transaction with no category, and
  totals per currency. Then check a real
  month with the maintainer.
- Periods follow the phone's calendar.
  Mark a period the history only partly
  covers (the first one, and the current
  one) so a short month doesn't read as
  a cheap one. Per currency, as
  everywhere.
- Income and Total spend open the
  Transactions screen filtered to that
  period (`Ledger.Filter`).
- With a second main view, navigation
  moves to a tab bar (decided, D3):
  Overview, Spending and Transactions,
  with Bank and Widget staying in the
  overview's toolbar.
- History is short at first: about 90
  days before each link (late September
  2026), growing from then on. Year and
  Quarter fill in with time; older
  history isn't needed (D4).
- Version 0.9.0.

Possible later, not planned: a breakdown
by category.

## 15. Recurring and upcoming

Built (0.10.0), not yet checked on the
phone. The maintainer's third idea
(2026-12-28): find repeating
transactions by going through the
history for the same source at the same
cost, and from them show what is coming.
Done on the phone from stored
transactions (`Recurring`). Plaid's own
Recurring Transactions product isn't
used: it is a separate product, and
whether the Trial has it or what it
costs wasn't checked.

- Recurring: the same name (in any
  case), amount and currency on at least
  three days, the latest of them a steady
  time apart, and those most of all there
  are, so a shop visited at random isn't
  one. Pay counts too. What counts as
  Ignored doesn't, such as moves between
  the user's own accounts.
- Days apart allowed: 5 to 9 is weekly,
  11 to 17 every two weeks, 26 to 35
  monthly, 84 to 98 quarterly, 355 to
  375 yearly (`Cadence`).
- The next is expected one step after
  the last. Past that it shows as "Not
  here yet", then as "May have stopped"
  after 4, 7, 10, 21 or 30 days, in the
  same order: an estimate from what's
  saved, which can also be out of date.
- The Recurring tab: Next 30 days (every
  time each is expected, soonest first),
  Repeating (how often, last and next),
  then May have stopped.
- Known limits: a bill whose amount
  changes (utilities) isn't found, so
  try a tolerance once the exact version
  is seen on real data; a new price
  shows the old one as maybe stopped
  until the new one has come three
  times; pay on the 1st and 15th reads
  as every two weeks, so its next date
  can be a day or two off; two
  subscriptions with the same name and
  amount on different days aren't found;
  and with history from late September
  2026, quarterly and yearly ones can't
  be found yet.
- No backend or stored-model change.
- Version 0.10.0.

## Review and handoff

Each PR description records what changed,
tests and iPhone checks run, setup that still
needs the maintainer, and any new data
retained, credentials, permissions, or costs.
Keep docs current when a pilot invalidates an
assumption. Never merge on the maintainer's
behalf. Treat provider enrollment, linking a
real card, and enabling a paid resource as
separate decisions rather than prerequisites
an agent should silently perform.
