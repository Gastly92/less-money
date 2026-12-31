# Where things stand

A handoff note for the next session:
what works, what was checked on the
phone, what's next, and what the
maintainer decided. Keep it short (the
maintainer asked on 2026-12-28): the
state, not the story of how it got
there. How a step was built is in its
pull request and `docs/ROADMAP.md`; how
the backend works is in
`docs/BACKEND.md`. Delete what's done.

Don't record TestFlight build numbers
or tags, clock times of checks on the
phone, branch names, or anything about
the maintainer's own transactions: say
what works (the maintainer asked on
2026-12-26).

## What works (0.10.0)

- The overview (one row per kind of
  account with its sum, opening to its
  accounts; Net cash; recent activity),
  the
  Transactions screen (search by name,
  account, period or custom dates,
  amount, how it counts; a tap opens one
  to choose how it counts), the Spending
  screen (money in and out by week,
  month, quarter and year), the Recurring
  screen (what repeats, and what's
  expected in the next 30 days), the Bank
  screen, and the Home
  Screen widget, medium and large.
- The backend on Azure (resource group
  `rg-lessmoney-staging` in `westus2`,
  app `func-lessmoney-4hqp4zo4rt5xo`),
  deployed from `main`, on Plaid's
  production environment with the Trial
  plan.
- Three real banks, linked on the Safari
  setup page: Citi (2026-12-19),
  American Express and Wells Fargo
  (2026-12-28). That is 3 of the Trial's
  10 links.
- Refreshing: opening the app syncs what
  Plaid already has; pulling down on the
  overview, Refresh now and the widget's
  button also ask the banks; the widget
  fetches for itself at most every two
  hours, with the app swiped away too.
- Roadmap 1–7 and 9 are done; 8, 10 and
  11 are scrapped ("Decided" below). 12
  to 15 are built, not all checked on
  the phone ("Next").

## Checked on the phone

By the maintainer:

- Sandbox (2026-12-18): every account
  kind shows and the totals add up; a
  bank that wants its sign-in is flagged
  and reconnecting clears it; removing a
  bank empties the overview; with the
  backend stopped a refresh says so and
  keeps what's saved.
- A real card (2026-12-19): the balance
  shows as owed and matches the bank's;
  a purchase is money out and a refund
  money in; pending charges are marked;
  the widget shows the same newest rows
  as the app.
- A purchase took 7½ to 12 hours to
  reach the app. That is Plaid's
  schedule for fetching from the bank,
  not the app's.
- The widget's button, and the widget
  refreshing itself, both with the app
  swiped away (2026-12-26).
- 2026-12-28: the American Express and
  Wells Fargo accounts appeared
  correctly after a refresh (looked
  over, not compared line by line with
  the banks' apps); over a few days no
  charge showed twice when it posted;
  the custom dates filter correctly.
- Azure's stored logs held no confirmed
  token or Plaid ID, after Sandbox and
  after the first real link
  (`docs/BACKEND.md`, "Checking the logs
  for secrets").

Unverified, and not waived. Neither
blocks the roadmap; look when one comes
up on a real card:

- That no pending row goes stale.
- That a charge whose posted amount
  differs from the pending one (a fuel
  hold) shows once, at the posted
  amount.

Set aside by the maintainer, who reports
quirks seen with real bank data:

- In Sandbox a CD deposit and a payroll
  credit showed as money out. Likely
  Plaid's test data, never confirmed.
- The widget's empty state with no bank
  linked: the banks stay linked.
- Remove on a real bank (does the bank
  drop the access): only with a plan to
  launch for others.

## Next

- Roadmap 12–15 (`docs/ROADMAP.md`), one
  pull request each, described by the
  maintainer on 2026-12-28 from the
  parts of Rocket Money they use most:
  an overview summary by kind with Net
  cash, categories stored for each
  transaction, a Spending screen (money
  in and out by period), and recurring
  and upcoming transactions. Take the
  ideas, not Rocket Money's look.
- Roadmap 12, the overview summary, is
  built (0.8.0). The sums matched on the
  phone (2026-12-29). Still to check
  there, by the maintainer: a tap opens
  a kind to its accounts and another
  closes it; and the calendar sheet
  ("Open follow-ups").
- Roadmap 13, categories and longer
  history, is on TestFlight (0.8.1;
  nothing new on screen). Still to check
  there, by the maintainer, after a
  refresh: the Transactions screen has
  the same rows as before, none doubled
  or missing.
- Roadmap 14, the Spending screen, is
  on TestFlight (0.9.0) and looked good
  to the maintainer there (2026-12-30).
  Still to see when one comes up: does a
  Count as choice on a pending charge
  stay once it posts.
- Roadmap 15, the Recurring screen, is
  built (0.10.0). Then, by the
  maintainer, on real data: is each one
  under Repeating right, is one missing
  (most likely a bill whose amount
  changes: decide on a tolerance then),
  and do the next dates come true. It is
  the last step planned.
- A UX pass over the app, the pull down
  included: the maintainer's, later.

### Decided by the maintainer

On 2026-12-29, for roadmap 14:

- [x] **D5, the rule**: yes, by
  Plaid's category (`docs/BACKEND.md`,
  "What counts"):
  - Income: money in under `INCOME`.
  - Spending: money out in every
    category not named here, loan
    payments (mortgage, car, student)
    included. A refund, money in under
    one of those, lowers it.
  - Neither: credit card payments,
    transfers between accounts, savings
    and investments, money a loan pays
    out, and a payment as it arrives on
    a loan or card account.
  - Unclassified, shown on its own: no
    category, `OTHER`, other transfers
    and deposits (wires, checks, cash),
    and money out under `INCOME`.
- [x] **D6, payments through apps**
  (Venmo, Cash App): money in is income
  and money out is spending. The
  maintainer doesn't use them.
- [x] **D7, cash withdrawals**: spending.
- [x] **D8, correcting Plaid by hand**:
  yes, a "Count as" choice on each
  transaction: Automatic, Income,
  Spending or Ignored. Plaid's category
  must stay stored beside it, never
  overwritten, so Automatic always undoes
  the choice. It's kept on the phone,
  outlasts syncs, carries over from a
  pending transaction to the posted one,
  and needs a new schema version. An
  ignored one still shows in
  Transactions.

All four on 2026-12-28, for roadmap
12–15:

- [x] **D1, the overview's totals**:
  the summary replaces both the Held,
  Owed and Net totals and the account
  sections under each kind.
- [x] **D2, Plaid's categories on the
  phone**: yes. The backend sends each
  transaction's category and the app
  stores it, so card payments and
  transfers aren't counted as spending
  or income.
- [x] **D3, a tab bar**: yes, from
  roadmap 14 on: Overview, Spending and
  Transactions, with Recurring joining
  in 15; Bank and Widget stay in the
  toolbar.
- [x] **D4, older history**: not
  needed. Each bank keeps the 90 days it
  was linked with, and history grows
  from late September 2026. Plaid can't
  extend it on a linked bank; only
  linking again asks for more, at a
  Trial link each
  ([Plaid on days requested](https://plaid.com/docs/transactions/troubleshooting/)).
  Don't suggest linking again for it.

## Open follow-ups

### The calendar sheet was cut off

Found by the maintainer on 2026-12-28
(dark mode, standard text size): the
calendar under Custom dates opened at
half height with a large title, and the
month's last week was cut off. 0.8.0
opens it at full height with a small
title in the bar (`DateRow`). The sheet
has no snapshot
(`.github/unpictured.txt`), so only the
phone shows whether a six-week month
now fits: the maintainer's to check,
then delete this.

## Decided, so it needn't be asked again

- Ship a TestFlight build only when
  asked.
- No light picture of the main screen
  (2026-12-30, #65). iOS draws the tab
  bar's glass a shade different there now
  and then, which failed `main-light` in
  #63 and #64 with nothing changed. The
  maintainer agreed to take the tab bar
  out of that picture; the overview above
  it is still pictured in light
  (`overviewActivity`). The dark and
  large text pictures never varied, so
  they stay, to check the bar's icons,
  selected tab and layout. Don't loosen
  the 0.01% limit for it.
- Linking banks stays on the Safari
  setup page. Roadmap 8 (linking in the
  app) was put off on 2026-12-27 and
  scrapped on 2026-12-28: not worth the
  work for an app that can't be
  published in a meaningful way while it
  runs on one Plaid Trial. Revisit only
  if a way to launch comes up, which the
  maintainer expects only without Plaid.
- Roadmap 10 (manual balances, CSV
  import) is scrapped: not the
  maintainer's idea. Roadmap 11
  (self-hosting and release docs) is
  scrapped: the app can't be launched
  for now.
- No new data provider for now.
  SimpleFIN Bridge was looked at: daily
  updates only, no refresh on demand, no
  account types.
- An App Store app that each user points
  at their own Plaid Trial is moot
  without a way to launch. If it ever
  comes back: Plaid's
  [Developer Policy](https://plaid.com/developer-policy/)
  bars distributing its services without
  written permission, and its docs say
  access tokens must never be kept on
  the client, so ask Plaid first.
- No Shortcuts, Siri or Control Center
  (2026-12-25): the widget's button is
  all the maintainer needs.
- No background wakes of the app: iOS
  gives none to an app that was swiped
  away, which is how the maintainer uses
  the phone. The widget fetches for
  itself instead.
- Opening the app doesn't ask the banks:
  the maintainer found that too much.
- No GitHub workflow for the backend's
  logs (`docs/BACKEND.md`, "Day to
  day").

## The Plaid Trial

What was read, so it needn't be looked
up again (`docs/BACKEND.md`, "Real
banks", has how the app uses it):

- 10 bank links for good; Remove frees
  none. A link that fails before the
  bank confirms the sign-in uses none;
  the same login linked twice uses two.
  If a link seems to hang, reload the
  setup page and look for the bank
  before trying again. A bank that wants
  its sign-in again uses Reconnect,
  never a new link.
- No stated end, and no cap on calls for
  linked banks beyond each endpoint's
  rate limits. Transactions Refresh is
  part of it.
  ([Trial FAQ](https://support.plaid.com/hc/en-us/articles/39994173227159-What-is-the-Plaid-Trial-plan),
  [pricing](https://plaid.com/pricing/))
- Upgrading is one-way. A paid plan
  bills monthly per linked bank and per
  Transactions Refresh call, which the
  widget makes up to 12 times a day per
  bank: look at the price in Plaid's
  dashboard before ever leaving the
  Trial.
- Banks with their own sign-in list the
  access as "Plaid Trial", not Less
  Money.
- Nothing found in Plaid's public terms
  against this setup. Three months
  without use can deactivate an account.
  Not read: the agreement accepted at
  sign-up.
- Support cases are for paid plans; the
  Trial gets Plaid's assistant. A second
  Trial: nothing read forbids or allows
  it; assume one per person.
