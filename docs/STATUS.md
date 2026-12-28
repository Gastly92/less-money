# Where things stand

A handoff note for the next session: what
has shipped, what's left of the current
roadmap step, and the open follow-ups,
each with the evidence behind it. Update
it when an item closes or a new one
opens; delete what's done.

## Shipped

- Roadmap 1–3: TestFlight 0.3.0 has
  the overview and the widget. The
  maintainer checked all six widget
  steps on the phone.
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
  the app itself didn't change. Ship a
  build only when asked.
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
  0.5.1 on the phone:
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
    wasn't looked at, which the
    maintainer accepted on 2026-12-28:
    the banks stay linked, so it matters
    only if a way to the App Store opens.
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
  those two entries. Never confirmed;
  the maintainer set it aside on
  2026-12-28 and will report any quirk
  seen with real bank data instead.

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
- 0.6.0 (#20) lets the backend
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
- Pending to posted, deferred to the
  transactions screen and reported by
  the maintainer on 2026-12-28: over
  the past few days no charge showed
  twice when it posted, as far as they
  saw. That was the Citi card in day to
  day use (Amex and Wells Fargo were
  linked that day), not a count against
  Citi's app; a stale pending row or a
  changed posted amount
  (`docs/ROADMAP.md`, 9) wasn't looked
  for one by one.
- Deferred by the maintainer:
  - Remove revoking access: only with a
    plan to launch for other users
    (`docs/ROADMAP.md`, 11, scrapped on
    2026-12-28). A test needs a fresh
    link, as Remove frees none.
- On 2026-12-28 the maintainer linked
  American Express and Wells Fargo on
  the setup page, each on the first try
  (3 of the 10 links used; these are the
  two more banks roadmap 8's decision
  expected). Wells Fargo is on the
  Trial too, which nothing read had
  confirmed. The token saved on
  2026-12-17 still worked: only a new
  `setup.sh` token replaces it. The
  maintainer looked over the app after
  a refresh and reported that all the
  accounts appeared correctly, without
  a line-by-line check against the
  banks' apps. Wells Fargo is the first
  bank that isn't a card on real data.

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
   TestFlight. On the phone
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
   with 0.6.4,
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
   TestFlight on 2026-12-21.
   0.7.1 (#31) adds to the screen a
   search by name, custom dates and a
   range of amounts; the maintainer
   tried the filters there on
   2026-12-22 and found them useful.
   0.7.2 (#34)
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
   fill its space on 2026-12-23.
   On the phone, 2026-12-28: Amex
   linked, pending to posted reported
   fine, and the custom dates filter
   the list as they should, but the
   calendar sheet is cut off ("Open
   follow-ups", the calendar sheet).
   Then this, approved on 2026-12-24
   and built as 0.7.3 (#43):
   - The app asked iOS to wake it in
     the background
     (`BGAppRefreshTask`) and ran the
     refresh the widget's button runs.
     iOS gives a swiped-away app no
     wakes, which is how the maintainer
     uses the phone, so the widget now
     fetches for itself (5 below) and
     0.7.7 removed the wakes, with the
     `timed` refresh only they used
     (the maintainer agreed on
     2026-12-26).
   - 0.7.4 (#45): the overview
     says at its top what a refresh
     under way is doing ("Asking your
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
   On 2026-12-25 the widget went most
   of a day with no update:
   Background App Refresh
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
   - Works on the phone (0.7.5, the
     maintainer, 2026-12-26): with the
     app opened once and swiped away,
     the widget refreshes by itself,
     no sooner than two hours apart
     and sometimes later, as iOS
     picks. So the copied token reads
     from the widget, the deployed
     `recent` answers and ten seconds
     is enough.
   - Each fetch asks the banks, which
     paid Plaid plans bill per request
     (the Trial doesn't): at most 12 a
     day per bank; refreshes the user
     starts come on top.
   - The widget's button works after
     the app is swiped away too (the
     maintainer, 2026-12-26).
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
   the first sync ended. On the phone
   (0.7.6) the pull down works, but
   the maintainer doesn't like how it
   looks: its UI is to be worked on
   later. Its UI test drags the list,
   but the notice it checks is there
   before the drag (the sync on
   opening fails with no backend), so
   what proves the pull ran is the
   coverage gate.

Roadmap 7 is done. The maintainer
called the pull down fine on 2026-12-28
and will do a UX pass over the app
later, at a time of their choosing.

Don't record TestFlight build numbers
or tags here, clock times of checks on
the phone, or anything about the
maintainer's own transactions: say
what works (the maintainer asked on
2026-12-26).

## Scrapped: roadmap 8, 10 and 11

- [x] Decided by the maintainer on
  2026-12-28:
  - Roadmap 8, linking in the app:
    scrapped, a step past the put-off
    below. Revisit only if a way to
    launch the app comes up. The
    maintainer expects that only without
    Plaid, "Apple transactions at best"
    (not looked into).
  - Roadmap 10, manual balances and CSV
    import: scrapped; it wasn't the
    maintainer's idea.
  - Roadmap 11, self-hosting and release
    docs: scrapped, as the app can't be
    launched for now. Its test of Remove
    on a real bank goes with it.

- [x] Decided by the maintainer on
  2026-12-27: bank linking stays on the
  Safari setup page. Moving it into the
  app (Plaid's iOS SDK, a Universal
  Link) isn't worth the work for the two
  more banks the maintainer expects to
  link, in an app that can't be
  published in a meaningful way while it
  runs on one Plaid Trial. Keep the
  setup page and its tests.
- What was weighed that day, so it
  needn't be asked again:
  - The Universal Link's domain would
    be an Azure Static Web App, Free
    plan (no charge; past 100 GB a month
    Azure stops serving, never bills).
    It was built and then taken out
    unmerged, never tried on Azure:
    commit `82098f5` on
    `claude/dazzling-euler-b1atyi` had
    the resource, `links/`, its deploy
    workflow and check. With roadmap 8
    scrapped, the maintainer deletes
    that branch (said on 2026-12-28),
    so the work would be written again.
    The association file makes
    the Apple team ID public; the
    maintainer is at ease with that,
    since a published app's signature
    carries it already.
  - The Trial has no stated end, only
    its 10 links
    ([pricing](https://plaid.com/pricing/),
    [billing](https://plaid.com/docs/account/billing/)).
    Above it, Pay as You Go has no
    monthly fee or minimum; its prices
    show only in the dashboard, before a
    Production request is sent. This
    app would pay for Transactions
    monthly per linked bank and for each
    Transactions Refresh call, which
    the widget makes up to 12 times a
    day per bank: look at that price
    before ever leaving the Trial.
    Growth and Custom are sales
    contracts for businesses.
  - Rocket Money, which this replaces,
    says accounts update once every 24
    hours, with a manual sync in the
    app for Premium only, and names no
    widget refresh interval
    ([widgets](https://help.rocketmoney.com/en/articles/9217610-rocket-money-widgets),
    [balances](https://help.rocketmoney.com/en/articles/1315287-wrong-account-balance)).
  - A link that fails before the bank
    confirms the sign-in (cancel, wrong
    password, bank down) uses no Trial
    slot: Plaid counts access tokens
    created. One that fails after the
    backend got the token does, even
    though the backend then ends it at
    Plaid (`exchange`, `undo`). If a
    link seems to hang, reload the page
    and look for the bank before trying
    again: the same login twice is two
    slots.
  - Plaid's public terms against this
    setup
    ([Developer Policy](https://plaid.com/developer-policy/),
    the billing and OAuth docs): nothing
    found against it. The Trial is "for
    exploring Plaid or building a hobby
    project" with real data; the client
    ID and secret must never be
    published (the repo has neither);
    OAuth's company profile and security
    questionnaire wait until an upgrade;
    the widget's refreshes are far under
    the rate limit. Three months without
    use can deactivate an account, and
    Plaid may suspend or change terms as
    it sees fit. Not read: the agreement
    accepted at sign-up (not on Plaid's
    public pages).
  - Plaid's
    [Trial FAQ](https://support.plaid.com/hc/en-us/articles/39994173227159-What-is-the-Plaid-Trial-plan),
    as Dot read it in review on
    2026-12-27 (it refused Claude's
    fetches that day, so Claude didn't
    check it): Items already connected
    have no cap on API calls in all,
    only each endpoint's usual rate
    limits; Transactions Refresh is
    part of the Trial; Amex and Citi
    are among its OAuth banks; upgrading
    is one-way; and support cases are
    for paid plans, the Trial getting
    Plaid's assistant, Bill.
  - A second Trial if this one fails:
    nothing read forbids or allows it.
    Sign-up verifies identity, so assume
    one per person. Asking Plaid first
    may not be possible on the Trial:
    support cases are for paid plans
    (the FAQ above), which leaves Bill
    or the sign-up form itself.
  - Claude's own Personal Finance
    feature reads accounts linked to
    Claude, in a chat: no source of data
    for this app. The Plaid Developer
    Tools connector (an Item's health,
    usage) could let an agent check
    Plaid's side; not connected.
- For others (roadmap 11, scrapped on
  2026-12-28), not decided: fork and build
  your own, as written; one App Store
  app that takes each user's own
  backend; never one hosted service,
  which paid Plaid plans make costly.
- The maintainer on 2026-12-28: no new
  data provider for now, and the App
  Store idea below is moot without a
  way to launch.
- Idea, not planned: another provider
  beside or in place of Plaid if a
  better one turns up. SimpleFIN Bridge
  ([protocol](https://www.simplefin.org/protocol.html),
  [developer guide](https://beta-bridge.simplefin.org/info/developers)):
  the user pays $1.50 a month or $15 a
  year and pastes a token, with no
  Plaid team or Link; but it updates
  daily, expects 24 requests a day at
  most, has no refresh on demand, gives
  no account type, and sends a window
  of dates, not changes since a cursor.
  The stored models are neutral
  already; the backend's reply and the
  app's sync follow Plaid's cursors and
  Items, so a new provider needs a seam
  there: about one roadmap step.
  Whether it lists Amex and Citi wasn't
  checked.

- Idea, asked 2026-12-27, not planned
  and not checked with Plaid: one App
  Store app that each user points at
  their own Plaid Trial. Ways to supply
  the backend: the fork and `setup.sh`
  of today; a one-tap deploy of this
  backend to the user's own cloud; or
  none at all (the app keeps the user's
  Plaid client ID, secret and each
  bank's access token in the Keychain
  and calls Plaid itself, linking
  through Plaid's Hosted Link). That
  last one goes against Plaid's
  documented guidance, so it is out
  unless Plaid confirms an exception:
  its [API docs](https://plaid.com/docs/api/)
  say that except for the public and
  link tokens, "all Plaid tokens are
  long-lasting and should never be
  exposed on the client side", and it
  would keep long-lived access tokens
  on the phone. Apart from that, and
  for every way above, the
  [Developer Policy](https://plaid.com/developer-policy/)
  bars distributing the Services
  without Plaid's written permission
  and sharing the client ID or secret
  with third parties: whether Plaid
  allows an app made to run on its
  users' Trials is to settle with Plaid
  before any of it. Whether Hosted Link
  works on the Trial wasn't checked.

## Next

- The banks are linked (Amex and Wells
  Fargo, 2026-12-28; roadmap 6 above).
  Pending to posted showed no charge
  twice (roadmap 6 above). Custom
  dates work. Roadmap 9 owes no other
  phone check.
- Roadmap 8, 10 and 11 are scrapped
  (above). On 2026-12-28 the maintainer
  described what comes next, from the
  parts of Rocket Money they use most:
  its dashboard card of accounts by
  kind with Net cash, its Spending tab
  (money in and out by period) and its
  recurring transactions, with an
  upcoming view. The plan is
  `docs/ROADMAP.md`, 12–15, one pull
  request each. Take the ideas, not
  Rocket Money's look.
- Start with roadmap 12, the overview
  summary: app only, and the calendar
  sheet's fix goes in it ("Open
  follow-ups"). It needs D1 below;
  13–15 need D2–D4.
- A UX pass over the app, the pull
  down included: the maintainer's, later.

### Decisions for the maintainer

Asked on 2026-12-28; tick each with the
answer when given.

- [ ] **D1, the overview's totals**
  (blocks 12). Today the overview opens
  with Held, Owed and Net per currency,
  then every account under its kind.
  Options: the summary replaces both;
  or it replaces the account sections
  and the three totals stay above it.
  Recommended: replace both. The kind
  rows already give what's held and
  owed, and Net cash is the figure asked
  for; a net worth line can come back
  if missed.
- [ ] **D2, Plaid's categories on the
  phone** (blocks 13, so 14). The
  backend drops them today on purpose,
  to send only what is shown. Options:
  send each transaction's category and
  store it; or guess transfers and card
  payments from amounts and names.
  Recommended: send them. Guessing would
  count card payments and transfers as
  spending or income now and then, and
  the category is no more sensitive than
  the payee already sent.
- [ ] **D3, a tab bar** (blocks 14).
  Today everything hangs off the
  overview's toolbar. Options: tabs for
  Overview, Spending and Transactions
  (Recurring joins in 15), with Bank and
  Widget staying in the toolbar; or keep
  one screen with links. Recommended:
  tabs from 14 on.
- [ ] **D4, older history** (blocks
  nothing). Each bank was linked asking
  for 90 days, and Plaid can't extend
  that on a linked bank: only removing
  and linking it again asks for more,
  which uses a new Trial link each (3
  of 10 used). Options: leave it, and
  history grows from late September
  2026; or, once 13 asks for 730 days,
  link the three again (6 of 10 used)
  for two years back. Recommended: wait
  until Spending is in use. Linking
  again later reaches just as far back,
  so waiting loses nothing.
  ([Plaid on days requested](https://plaid.com/docs/transactions/troubleshooting/))

## Open follow-ups

### The calendar sheet is cut off

Found by the maintainer on the phone on
2026-12-28 (0.7.7, dark mode, standard
text size): tapping From or To under
Custom dates opens `DateRow`'s sheet at
half height with a large title, a gap
below it, and December's last week cut
off by the sheet's bottom edge. The
dates still pick and filter correctly.
Whether dragging the sheet up shows the
rest wasn't tried. Not fixed yet: the
maintainer chose on 2026-12-28 to
bundle the fix into the next pull
request rather than build it alone. No
fix is agreed: one to try is a small title in
the bar and a sheet tall enough for a
six-week month. The sheet has no
snapshot (`.github/unpictured.txt`), so
only the phone shows whether it fits.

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
