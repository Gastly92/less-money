# Where things stand

A short note for the next session: what
works, what to check on the phone, open
decisions, and what was decided so it
isn't asked again. Delete what's done
instead of recording it: pull requests
and git have the history, and how the
backend works is in `docs/BACKEND.md`.

Leave out TestFlight build numbers and
tags, times of checks on the phone,
branch names, and anything about the
maintainer's own transactions.

## Now

- 0.11.1 is on TestFlight, and the
  maintainer says the pages and widgets
  look good.
- 0.12.0 (not shipped) adds a nickname
  for each account: the Accounts screen
  in Settings. Installing it needs the
  app deleted first (below, "Decided"),
  and the backend deployed for the
  widget's own rows to show nicknames.
- Every step of the
  [roadmap](ROADMAP.md) is built or
  scrapped.
- Nothing is planned next: ideas are in
  the roadmap ("Ideas, not planned").
- The backend runs on Azure (resource
  group `rg-lessmoney-staging`), on
  Plaid's production environment with the
  Trial plan. Three real banks are
  linked, of the Trial's 10 links: Citi,
  American Express and Wells Fargo.

## To check on the phone

By the maintainer. None blocks other
work:

- 0.12.0: a nickname typed in Settings,
  Accounts shows on the overview, under
  transactions, in the Transactions
  filter and after the payee on the
  widget, also once the widget has
  fetched by itself; the list doesn't
  jump while typing; a long one is left
  off the widget's row, not squeezed in.

- 0.11.0: a refresh is said under the
  title, nothing jumps as it starts and
  ends, and scrolling stays smooth; a
  glint crosses Net cash as the app opens.
- 0.10.2: coming back to
  the app shows no Couldn't refresh unless
  it really can't; a transaction opens
  from a Spending total, and Back returns
  to it.
- 0.10.1: a pull down shows no scroll bar;
  removing the token asks first.
- The overview: a tap on a kind opens it
  to its accounts, and another closes it.
- Recurring, on real data: is each one
  under Repeating right, is one missing
  (most likely a bill whose amount
  changes: decide on a tolerance then),
  do the next dates come true, and is one
  under May have stopped still active?
- Transactions: after the update that
  added categories (0.8.1), none doubled
  or missing.
- Custom dates: the calendar shows a
  six-week month in full (0.8.0; the
  sheet has no snapshot).
- When one comes up: a move between the
  maintainer's own accounts that Plaid
  doesn't recognize counts as income or
  spending until it's set to Ignored (if
  it's often, look for a rule); a Count as
  choice on
  a pending charge stays once it posts;
  no pending row goes stale; a charge
  that posts at another amount (a fuel
  hold) shows once, at the posted amount.

## Open decisions

None.

## Decided

- Ship a TestFlight build only when
  asked.
- Tabs: Overview, Spending, Recurring,
  Transactions and Settings, which holds
  Bank, Accounts and Widget (2026-12-31;
  they were in the overview's toolbar).
- No new schema version before 1.0.0:
  the maintainer is the only user, so a
  stored model changes in place and the
  app is deleted and installed again
  (2027-01-02). That loses what only the
  phone holds: Count as choices and
  nicknames. The older versions and
  their migrations are still in the
  code.
- Nicknames are per account and kept
  only on the phone. The bank's name
  stays and shows under the nickname.
  The widget shows nicknames only, never
  a bank's name, and none with details
  hidden, and drops one the row has no
  room for, so the payee stays whole
  (2027-01-02). A bank removed and
  linked again loses its accounts'
  nicknames: they come back with new
  IDs and nothing says which is which
  (the app stores no bank's name). To
  keep them, the backend would have to
  send each bank's institution.
- The overview: every kind of account in
  one section, Net cash the size of the
  rest, on a bar of gold when more is held
  than owed and of steel when less, with no
  emoji, glow or lines (2027-01-01), no
  note on how it's worked out,
  and as many recent transactions as the
  large widget fits (2026-12-31).
- Titles are only in the bar at the top,
  not large above the list too
  (2026-12-31).
- A refresh shows as a line under the title
  of each main screen: Updating…, when it
  was updated, or that it couldn't be, only
  once its retries have failed. Nothing may
  move the list: a pull lets go at once,
  and only what the user must act on (a
  sign-in, the token) gets a box
  (2027-01-01; a pulse of light around the
  boxes, 0.10.2, lagged and said less).
  iOS's own spinner isn't drawn: it
  crossed the first row as the list sprang
  back.
- Every transaction counts unless it's
  Ignored: what Plaid doesn't place goes by
  which way the money went, with nothing
  set apart as Unclassified (2027-01-01).
- The spending widget shows what the app
  last saved: how the user chose to count
  a transaction is only on the phone, so
  it can't fetch the totals itself. Net
  cash is on it, not on the recent widget
  (2027-01-01). Its
  refresh button runs the app's refresh.
  At the largest text size only the
  month's spending fits.
- What counts as income and spending, and
  the Count as choice: `docs/BACKEND.md`,
  "What counts".
- Opening the app refreshes from what
  Plaid has and says so, but doesn't ask
  the banks: that was too much. A pull
  down, Refresh now and the widget's
  button ask them.
- The widget fetches for itself. No
  background wakes of the app: iOS gives
  none to an app that was swiped away.
- No Shortcuts, Siri or Control Center:
  the widget's button is enough.
- Linking banks stays on the Safari setup
  page, and there's no manual entry or
  CSV import. The app can't be launched
  for others while it runs on one Plaid
  Trial; revisit only if a way comes up.
  Plaid's
  [Developer Policy](https://plaid.com/developer-policy/)
  bars distributing its services without
  written permission.
- No new data provider for now.
  SimpleFIN Bridge updates daily only,
  with no refresh on demand.
- Older history isn't needed: don't
  suggest linking a bank again for it.
- No light picture of the main screen
  (#65) or of plain Transactions: iOS
  draws the glass of the tab bar and the
  search icon a shade different now and
  then. Don't loosen the 0.01% limit for
  it. If a third does it, look for a fix
  in the template instead.
- A recording can also save new copies of
  pictures whose screens didn't change
  (`main-dark`, `transactionsRange-dark`
  and the App Store's `1-overview` so
  far). Compare them: a few thousand
  pixels off by under 1% is noise, not a
  change to look into.

## The Plaid Trial

- 10 bank links for good; Remove frees
  none, and the same login linked twice
  uses two. If a link seems to hang,
  reload the setup page and look for the
  bank before trying again. A bank that
  wants its sign-in again uses Reconnect,
  never a new link.
- No stated end, and no cap on calls
  beyond each endpoint's rate limits;
  three months without use can deactivate
  the account.
  ([Trial FAQ](https://support.plaid.com/hc/en-us/articles/39994173227159-What-is-the-Plaid-Trial-plan))
- Upgrading is one-way, and a paid plan
  bills per linked bank and per
  Transactions Refresh, which the widget
  makes up to 12 times a day per bank:
  look at the price before ever leaving
  the Trial.
  ([pricing](https://plaid.com/pricing/))
- Plaid fetches from the banks on its own
  schedule: a purchase took 7½ to 12
  hours to show when nothing asked.
