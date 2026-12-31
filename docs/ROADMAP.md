# Less Money: roadmap

What was built, in order, and ideas not
planned. Each step's pull request has the
details; what's next is in
[STATUS.md](STATUS.md). Take one step at
a time, start from current `main`, and
have the maintainer check it on the
phone.

| Step | Change | Status |
| --- | --- | --- |
| 1 | App, CI and TestFlight from ios-template | Done |
| 2 | Local model and overview | Done |
| 3 | Recent-transactions widget | Done |
| 4 | Azure backend, deployed from GitHub | Done |
| 5 | Plaid Sandbox end to end | Done |
| 6 | Real banks | Done |
| 7 | Widget refresh, by itself and by its button | Done (0.7.5) |
| 8 | Linking banks in the app | Scrapped |
| 9 | Transactions screen and filters | Done (0.7.1) |
| 10 | Manual balances and CSV import | Scrapped |
| 11 | Self-hosting guide and release | Scrapped |
| 12 | Overview summary by kind, with Net cash | Done (0.8.0) |
| 13 | Plaid's categories stored on the phone | Done (0.8.1) |
| 14 | Spending screen | Done (0.9.0) |
| 15 | Recurring and upcoming | Done (0.10.0) |

Why 8, 10 and 11 were scrapped is in
[STATUS.md](STATUS.md), "Decided". The
plan for 8 (LinkKit, a Universal Link and
its domain) is in this file's history,
before 0.10.1.

## How Recurring finds them

- The same name (in any case), amount and
  currency on at least three days, the
  latest of them a steady time apart, and
  those most of all there are. What
  counts as Ignored is left out.
- Days apart: 5 to 9 is weekly, 11 to 17
  every two weeks, 26 to 35 monthly, 84
  to 98 quarterly, 355 to 375 yearly
  (`Cadence`).
- Past its date, one shows as "Not here
  yet", then as "May have stopped" after
  4, 7, 10, 21 or 30 days, in that order.
- Known limits: a bill whose amount
  changes isn't found; a new price shows
  the old one as maybe stopped until the
  new one has come three times; pay on
  the 1st and 15th reads as every two
  weeks, so its next date can be a day or
  two off; two subscriptions with the
  same name and amount on different days
  aren't found; history starts in late
  September 2026, so quarterly and yearly
  ones can't be found yet.

## Ideas, not planned

- Spending broken down by category.
- A Net cash widget.
- Filters for the widget: only one
  account, a name or a range of amounts.
- An allowance for a recurring bill whose
  amount changes.

Budgets stay out ([PLAN.md](PLAN.md),
"Product scope").
