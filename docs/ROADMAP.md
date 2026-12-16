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
| 7 | Transactions screen and filters | 2; 6 informs fixes | Newest-first transactions can be searched or filtered without changing the widget. |
| 8 | Manual balances and CSV import | 2, 7 | An offline user can use both overview and transactions. |
| 9 | Background freshness | 6 | On-device evidence justifies the chosen refresh behavior. |
| 10 | Self-hosting and release documentation | 6–9 as applicable | Another person can reproduce a fake-data build and understand what live setup requires. |

PRs 1–6 get the phone-only flow, overview and
widget into use. PR 7 builds the full history
UI. PRs 8–10 can be trimmed or reordered
based on the private pilot. Do not put off
the maintainer's iPhone checks until release.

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
(see [STATUS.md](STATUS.md)).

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

Status: in two parts, both in review:
part 1, the backend and the Safari
setup page, and part 2, the app
([STATUS.md](STATUS.md)).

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

## 7. Full transactions screen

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

## 8. Offline and coverage gaps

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

## 9. Background refresh only if needed

First measure app-open and manual sync on the
maintainer's real iPhone. If the widget still
routinely goes stale, try best-effort
background refresh with a preferred interval
and observable last-success time. If polling
or webhooks on Azure would help, record
provider delays, the retention/cursor design,
and cost first. Test stale data, disabled
background refresh, and reopened-app
recovery. No exact-schedule promise; no push
infrastructure unless measured behavior
warrants it.

## 10. Self-hosting and distribution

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
