# Backend (staging)

A small Azure Function in `backend/`,
deployed from GitHub. Roadmap PR 4 proved
hosting, deploys, sign-in, logs and costs
work from an iPhone with fake data. PR 5
adds Plaid **Sandbox**: test banks and
made-up transactions, never a real
account ([Plaid Sandbox](#plaid-sandbox)).

## What runs

All in the resource group
`rg-lessmoney-staging`
(`backend/infra/main.bicep`):

- **Function app** (Flex Consumption,
  Python 3.13): `GET /api/accounts`
  returns made-up accounts and
  transactions marked `"fake": true`;
  the Plaid routes are below. At
  most one instance, the smallest size,
  none kept running. That instance takes
  up to 16 requests at once (Python's
  default of one left requests waiting a
  minute on this one-instance app; #10).
- **Storage account** for the Functions
  host and deploy packages. No account
  keys: only Entra identities get in.
- **Log Analytics and Application
  Insights**: request logs, 30 days kept,
  with a 0.1 GB daily cap (a brake, not a
  ceiling: see the costs below).
- **Key Vault** (`kv-lessmoney-…`):
  Plaid's Sandbox keys and each linked
  bank's access token. Only the app's
  own identity and the maintainer (who
  ran `setup.sh`) get in, by Entra role.
  Billed per operation: cents a month.
- **Deploy identity**
  (`id-lessmoney-deploy`): what GitHub
  signs in as. It may change only the
  Function app.
- **Budget** (`lessmoney-monthly`): emails
  when the month's cost passes 80% of 5
  (in the billing currency), or is
  forecast to pass 100%.

## Who can read it

- Every data route needs
  `Authorization: Bearer <token>` (the
  setup page sends it in the body
  instead, below). A
  missing, malformed or wrong token gets
  the same `401` with no data. With no
  token configured, everyone is refused.
- `setup.sh` makes the token in Cloud
  Shell (`~/.lessmoney/staging-token`)
  and never prints it. Azure stores only
  its SHA-256 (`TOKEN_SHA256`), so the
  app setting isn't a secret.
- The token goes only in a header, never
  the URL, so request logs can't hold it.
  Keep it that way: no credential ever
  goes in a URL.
- What `logs.sh` prints (route, status,
  time, duration) is not all Azure keeps.
  Application Insights stores each
  request's full URL, query string
  included, and client details (location
  from the IP). No route takes anything
  in its URL, and Plaid's OAuth return
  goes to GitHub Pages, so neither holds
  a token, an OAuth parameter or an
  account. The app logs only Plaid's
  error codes and request IDs. Checked
  on 2026-12-18 over 7 days of Sandbox
  use: nothing found (below, "Checking
  the logs for secrets").
  Check again after the first live link
  (roadmap 6). Linking in the app
  (roadmap 8), the other time to check,
  was scrapped on 2026-12-28.
- HTTPS only (TLS 1.2+), and every
  response says `Cache-Control: no-store`.

## Plaid Sandbox

Roadmap PR 5: link a test bank in
Safari (part 1) and read its
transactions in the app (part 2).
Plaid's two addresses, Sandbox and
production, are fixed in
`lessmoney/plaid.py`; which one the app
uses is stored in Key Vault with the
keys (`plaid.sh`). Sandbox stays the
default, so nothing reaches a real bank
until the maintainer switches
([Real banks](#real-banks-roadmap-6)).

The routes, all `POST` with a JSON body
and the app token, never data in a URL:

- `link/token`: a Plaid Link token for a
  new bank, or `{"item": id}` to sign in
  to that one again (update mode).
- `link/exchange`: swaps Link's public
  token for an access token, kept in Key
  Vault. Access tokens never leave the
  server.
- `items`: linked banks, and which need
  signing in again.
- `items/remove`: ends the bank's link at
  Plaid and deletes its token.
- `items/reset`: Sandbox only; makes a
  bank ask for its sign-in again, to try
  reconnecting.
- `sync`: one page of changes per bank,
  in the app's shape (`lessmoney/feed.py`:
  money out is negative; no account
  numbers or locations). Since 0.8.1
  each transaction has Plaid's
  `category` and narrower `detail`, null
  when it gave none, and each page the
  `taxonomy` they're from ("v2",
  [Categories](#categories)). The
  app keeps each bank's cursor and sends
  it back only after storing that page,
  so the server never skips a change.
  Accounts come from `/accounts/get`,
  since Plaid's sync lists only
  accounts with transactions in that
  page, never investment ones.
  `preparing` says Plaid hasn't got a
  new bank's transactions yet.
- `refresh`: asks Plaid to fetch each
  bank's newest transactions from the
  bank now (`/transactions/refresh`),
  instead of on Plaid's own schedule.
  Plaid fetches after it answers, so a
  `sync` a little later has them. Each
  bank is asked at most once in five
  minutes (`"asked": false` in between;
  the count is kept in memory, so a
  restarted instance may ask once more).
  An ask Plaid turns down (a 4xx)
  doesn't count; one whose answer was
  lost, or that Plaid answered with an
  error on its side (5xx), does, since
  Plaid may have taken it.
  Plaid bills this per request outside
  the Trial.
- `recent`: the sixteen newest
  transactions across every bank, newest
  first, from the last 30 days
  (`/transactions/get`, part of
  Transactions, which Plaid bills by the
  bank, not the request). For the
  widget, which keeps no cursors: only
  what it shows (payee, amount,
  currency, day, pending) and each
  one's account ID, by which the widget
  finds the nickname the app keeps
  (the backend never sees nicknames); no
  account names or balances. Per bank,
  `error` is
  `reconnect` or `unavailable`, or
  `preparing` while Plaid is still
  getting its transactions; the rows
  then lack that bank's, so the widget
  keeps what it has.

### Categories

Plaid guesses a category for each
transaction
(`personal_finance_category`): a broad
one (`LOAN_PAYMENTS`) and a narrower one
(`LOAN_PAYMENTS_CREDIT_CARD_PAYMENT`).
`sync` sends both and the app stores
them on the phone, for the Spending
screen ("What counts"). Plaid's
confidence in the guess isn't sent, and
`recent` (the widget) has no categories.

- Plaid has two lists. The request asks
  for `v2` by name
  (`personal_finance_category_version`),
  since the default depends on when the
  Plaid team joined. Among others, v2
  splits pay (`INCOME_SALARY`, not
  `INCOME_WAGES`) and has loan proceeds
  as `LOAN_DISBURSEMENTS`, not a
  transfer
  ([migration guide](https://plaid.com/docs/transactions/pfc-migration/),
  [the full list](https://plaid.com/documents/pfc-taxonomy-all.csv)).
- Transactions stored before 0.8.1 have
  none, and a sync from the saved cursor
  sends only changes. So after such a
  bank's usual sync, the app reads its
  history once from the beginning (no
  cursor), as Plaid's guide says, and
  sets the categories of the rows it has,
  by their IDs. That pass adds and
  deletes nothing and leaves the saved
  cursor: only the usual sync does, so a
  row goes only when Plaid says it was
  removed or replaced.
- The app notes the `taxonomy` on the
  bank once every page of that pass named
  the same one and Plaid said it had the
  whole history (`complete`, its
  `HISTORICAL_UPDATE_COMPLETE`). Until
  then each refresh fills in again.
- A page without a `taxonomy` (an older
  backend) leaves stored categories as
  they are and clears the bank's note, so
  the rows it sent are filled in once
  the backend sends categories again.

A new link asks for 730 days of history,
Plaid's most (`DAYS`; 90 before). Plaid
applies it only as a bank is linked: the
three banks linked before keep theirs.

### What counts

How the Spending screen (0.9.0) counts a
transaction (`Counted`), agreed with the
maintainer on 2026-12-29 and, for what
Plaid doesn't place, 2027-01-01. By
Plaid's v2
category; a name starting with `_` is
both `TRANSFER_IN_...` and
`TRANSFER_OUT_...`:

- Income: money in under `INCOME`, and
  through payment apps
  (`TRANSFER_IN_TRANSFER_IN_FROM_APPS`).
- Spending: every category not named
  here, `LOAN_PAYMENTS` (mortgage, car,
  student) included; cash withdrawals
  (`TRANSFER_OUT_WITHDRAWAL`); money
  out through payment apps; and money
  out under `INCOME`. Money in
  under one of these is a refund and
  lowers it.
- Neither ("Ignored" in the app): card
  payments
  (`LOAN_PAYMENTS_CREDIT_CARD_PAYMENT`);
  any loan payment as it arrives on a
  loan or card account; transfers to and
  from the user's own accounts, savings
  and investments (`_ACCOUNT_TRANSFER`,
  `_SAVINGS`,
  `_INVESTMENT_AND_RETIREMENT_FUNDS`,
  `TRANSFER_OUT_CRYPTO`); and
  `LOAN_DISBURSEMENTS`.
- What Plaid doesn't place (no category,
  `OTHER`, and any other transfer, such as
  a wire, a deposit or a new kind Plaid
  adds) counts by which way the money
  went: in is income, out is spending. In
  on a card or loan account lowers
  spending, as a refund does. A move
  between the user's own accounts that
  Plaid doesn't recognize counts too,
  until it's set to Ignored.

The user can choose for one transaction
(its Count as: Income, Spending or
Ignored; `Entry.countAsRaw`). The choice
is stored beside Plaid's category, which
only a sync changes, so Automatic undoes
it. A sync never touches the choice, but
copies it to the posted transaction that
replaces a pending one in that refresh
(`Linked`). If Plaid removes the pending
one in an earlier refresh than it sends
the posted one, the choice is lost.

A choice that can't be saved is put back,
and the screen says so and offers Try
again. When a bank's transactions may be
missing (a failed refresh, a sign-in, or
Plaid still getting them), the Spending
screen says so above the totals.

### Real banks (roadmap 6)

The personal pilot uses Plaid's Trial
plan: free, real banks for a new US or
Canada team, with 10 bank links for the
team's whole life. Removing one doesn't
give its slot back, and linking the same
login twice uses two, so a bank that
needs its sign-in again gets Reconnect,
never Remove and link again
([Trial plan](https://support.plaid.com/hc/en-us/articles/39994173227159-What-is-the-Plaid-Trial-plan)).
Moving to a paid plan is one-way and
bills Transactions monthly per linked
bank ([billing](https://plaid.com/docs/account/billing/)).

- `plaid.sh` asks for the environment
  (`sandbox` or `production`), the
  client ID and that environment's
  secret, and stores all three as one
  JSON secret, `plaid-config`, in one
  write: a failed or cut-off run leaves
  the old set whole, and the app caches
  the set as one. With no
  `plaid-config` (roadmap 5's setup) the
  app reads `plaid-client-id` and
  `plaid-secret` as Sandbox. An unknown
  environment or a missing key refuses
  every Plaid call.
- Each bank's token is tagged with the
  environment it was linked in (`env`;
  banks from roadmap 5 have none and
  count as Sandbox). The routes list,
  sync, reconnect and remove only the
  current environment's banks, so after
  a switch the app drops the other's
  and the setup page doesn't show them.
  Switching back brings them back.
- `items` also says which environment
  it is, and the setup page shows Test
  reconnecting only in Sandbox
  (`items/reset` refuses it elsewhere)
  and warns that each link is for good.
  Link a bank stays off until the page
  knows the environment, and
  `link/token` takes the one the page
  shows: if it isn't the one in use, the
  app makes no token (409), and the page
  updates its note and waits for another
  tap.
- The app labels every Plaid account
  "Plaid", in either environment.

Switching, from Cloud Shell, once the
Trial is approved: copy the production
secret from
https://dashboard.plaid.com/developers/keys,
then run `backend/infra/plaid.sh` and
answer `production`. Switch back the
same way with `sandbox` and the Sandbox
secret. The setup page's redirect URI
stays the same.

What the first real link showed
(2026-12-19, one Citi card):
- An OAuth bank names the app that has
  access by its own registration: on
  the Trial that is Plaid's, so Citi
  lists "Plaid Trial", not Less Money.
  Revoke it there by that name.
- Plaid fetches new transactions on its
  own schedule (one to four times a
  day, it says); a refresh only reads
  what Plaid has. A purchase took 7½ to
  12 hours to reach the app.
- Plaid's dashboard shows when it last
  fetched: Observe, Logs lists each
  call (open one for its Item ID), and
  Item Debugger, searched by that Item
  ID, shows the Item's health and its
  last successful update. Never search
  by access token, and keep Item IDs
  out of chats and issues.

### The setup page

`site/link.html`, published with the
support pages at
`https://gastly92.github.io/less-money/link.html`.
It asks for the app's address and token,
keeps them in that Safari tab only
(`sessionStorage`), and lists, links,
reconnects and removes banks. It calls
the app from another origin, so the app
answers CORS for that origin alone
(`LINK_ORIGIN`). The page sends its
token as a `token` field of the JSON
body, typed `text/plain`, and no
`Authorization` header, so Safari sends
no CORS preflight: on Flex Consumption,
Azure answers a preflight itself with a
bare `204` before the code runs, and
Safari then refuses the call.

Why GitHub Pages: a bank's own sign-in
(OAuth) sends Safari back to the page
with its state in the query string.
Azure's request logs keep full URLs, so
that return lands where Azure doesn't
log it. The page clears it from the
address at once. Every GitHub Pages site
of the same owner shares the origin, so
the token stays in one tab, not in
storage that outlives it.

### The app

The Bank screen, in Settings, keeps the
app token and the backend address it was
saved for as one Keychain record (this
iPhone only, `Pairing`): the token goes
only there, a record without both is
never used, and changing the address
means removing the token and saving it
again. Each time the app opens or comes
back, `Refresher` asks `sync` for pages
until no bank has more (at most 100
replies): what Plaid already has. On a
pull
down on the overview (`pulled`, which
lets go at once),
on Refresh now and from the widget's
refresh button it also calls `refresh`,
at the same time as its first sync, so
Plaid fetches the banks' newest. While a
refresh runs, the line under each main
screen's title (`BankStatus.line`), which
otherwise says when it was updated or that
it couldn't be, says so, and the
Bank screen's button says so; for one
that asks the banks, until they answer
and the first sync ends, and nothing
through the syncs that follow, unless
the user refreshes or opens the app
meanwhile. If a
bank was asked, it syncs again 5, 15, 30
and 60 seconds after the answer, saying
nothing meanwhile, and stops if a
sync fails, the token changes or the
task that asked is cancelled (also
mid-wait); the widget's
button follows up twice (5 and 15
seconds). The backend asks a bank only
once in 5 minutes, so the app notes when
one was asked: asked again on demand
before those syncs would have ended, it
runs the ones still due without a new
ask (waiting first for a refresh cut
short that's still ending). If a
bank couldn't be asked, the screen says
so whenever the sync worked, also while
Plaid is still getting a new bank's. One
refresh runs at a time, and one begun
before the
token was saved or removed stores
nothing. `Syncing` keeps a bank's pages
until its last one comes, then stores
them with that cursor in one save, as
Plaid asks: a run Plaid starts again, or
one cut short, stores nothing. A bank
the reply no longer lists is removed
with its accounts and transactions. The
user's nickname for an account
(`Account.nickname`, 0.12.0) is only on
the phone: a sync changes the bank's
name and leaves it, and an account of a
bank removed and linked again takes it
over when one refresh sees both, told by
the bank's name for it and its kind. An
account a bank no longer lists (each
page lists every open one) is kept as
closed: out of the balances and sums,
its transactions still shown.
If
the backend can't be reached or says a
bank is unavailable, `Refresher` tries
again after 1, 3 and 6 seconds
(`retries`; also asking the banks), since
coming back to the app often finds the
network not there yet. Over those tries,
a bank counts as asked only once the
backend says so (`Asks`): `"asked":
false` after an error proves nothing, so
the warning stays and the later syncs
run. If all fail,
what's saved stays
and the screen says the refresh failed,
but not while another runs;
while Plaid is still getting a new
bank's transactions, the screen says so
and to refresh again in a minute; a
bank that wants its sign-in again is
flagged on the overview. Linking and
removing banks stays on the setup page
(roadmap 8, moving it into the app, was
scrapped on 2026-12-28).
With no bank linked, the overview is
empty and opens the Bank screen.

The widget also refreshes by itself
(0.7.5, `FeedFetch`), whether or not the
app is running: when iOS reloads it, at
most every two hours counting the app's
own refreshes, and only while it's
turned on, it calls `recent`, keeps
those rows in its own file in the App
Group (`Fetched`), then calls `refresh`
so the next reload has the banks'
newest. For that the Keychain record is
kept in the App Group's access group
(`SharedToken`), same protection, where
the widget can read it; a record 0.7.4
saved is copied there the first time
the app reads it. The widget shows its
own rows only when they're newer than
the app's feed and were fetched under
the same setting for details, with the
same nicknames, and for
the same saved token, which the app
names in its feed with a made-up ID,
new each time a token is saved
(`WidgetFeed.fits`); it never writes
the app's feed or opens the store. A
failed call, or a bank that didn't
answer, keeps what it had. When the
rows come back it checks the app's
feed and the Keychain record again: if
the widget was turned off, details
were hidden or shown, or the token
changed meanwhile, it drops them and
doesn't ask the banks. The app drops
the widget's rows itself as it saves
such a change (`FeedWriter`), and if a
change that hides more can't be saved,
counts them as shown; a change that
asks for less to show (off, or details
hidden) and can't be saved never
leaves the old feed in place, rows or
not, since the widget fetches under the
saved feed's settings. Each fetch
claims its turn under a file lock
beside the widget's file
(`FetchFile.claim`), which is kept when
the widget is turned off and never
waits (a turn that can't be claimed or
noted is skipped), and none runs within
two hours of the last, so the widget
asks the banks at most 12 times a day.
The app's background wakes (0.7.3),
which shared that pace, were removed in
0.7.7: iOS gave a swiped-away app none,
and the widget's own fetch does their
work. A
refresh the user starts (a pull down,
Refresh now, the widget's button)
isn't held back.

### Setting it up (from the iPhone)

Claude walks you through it in the chat.
In short:

1. Make a free Plaid account at
   `dashboard.plaid.com` and copy the
   client ID and Sandbox secret from
   https://dashboard.plaid.com/developers/keys
   (Plaid's menu showed no Developers
   item on the phone, so open the link).
2. Add the setup page's address above
   to Allowed redirect URIs at
   https://dashboard.plaid.com/developers/api
3. In Cloud Shell, run `setup.sh` again:
   it adds the Key Vault and the app's
   new settings.
4. Run `backend/infra/plaid.sh`: it asks
   for the client ID and the secret
   (hidden) and stores them in Key Vault.
5. Open the setup page in Safari, enter
   the app's address and token, and link
   a test bank (`user_good`,
   `pass_good`). When Link asks for a
   phone number, continue without one:
   Sandbox doesn't need it. Try Cancel,
   Test reconnecting and Remove too.
6. In the app, open Bank, enter the same
   address and token, and save it.

## How GitHub deploys

`backend-deploy.yml` runs on a push to
`main` that changes `backend/` (or by
hand): the tests (`backend.yml`, which
CI Gate also runs on every PR), then the
deploy.

- It signs in with GitHub's short-lived
  OIDC token. Azure trusts only tokens for
  this repo's `staging` environment, and
  only `main` may use that environment.
  The token names the repo by its fixed
  owner and repo IDs, so a repo re-created
  under the same name can't deploy.
  No Azure key or password is stored in
  GitHub. PRs and forks can't deploy.
- The environment's `AZURE_STAGING`
  variable holds the IDs and names
  `setup.sh` prints. None are secret.
- After deploying, it checks anonymous
  and wrong-token requests get `401`,
  nothing cacheable, and no stall once
  the app has answered
  (`infra/probe.sh`).

## One-time setup (from the iPhone)

Claude walks you through this in the chat,
one step at a time. In short:

1. Open Cloud Shell (Bash) and clone the
   repo. The first time, use Safari
   (see the phone notes).
2. Run `backend/infra/setup.sh <region>
   <email>`. It registers what Azure
   needs, deploys `main.bicep` and prints
   the `AZURE_STAGING` value.
3. In GitHub, create the `staging`
   environment, limited to `main`, with
   that `AZURE_STAGING` variable.
4. Run **Backend deploy** in GitHub
   Actions.
5. In Cloud Shell, run
   `backend/infra/check.sh`: no token and
   a wrong token are refused, the right
   one gets the fake data. Once the app
   has answered, any later wait fails it
   as a stall, with how far the request
   got (connect, TLS, first byte).

Running `setup.sh` again updates the
resources and keeps the token and the
budget.

## Day to day

- **Stop and start**: to check the app
  with the backend down (roadmap 5, 7
  and 8), stop the Function app in Cloud
  Shell:

  ```
  cd ~/less-money
  . backend/infra/common.sh
  app=$(output appName)
  az functionapp stop -g "$group" -n "$app"
  az functionapp show -g "$group" -n "$app" --query state -o tsv
  curl -s -o /dev/null -w "HTTP %{http_code}\n" "$(output url)/api/accounts"
  ```

  It prints `Stopped`, then `HTTP 403`
  or `HTTP 503`; `HTTP 401` means it is
  still running. Start it again with the
  same first three lines, then:

  ```
  az functionapp start -g "$group" -n "$app"
  az functionapp show -g "$group" -n "$app" --query state -o tsv
  backend/infra/check.sh
  ```

  It prints `Running` and `ok` lines.
  The first request after a start can be
  slow: if `check.sh` fails or stalls,
  run it again after a minute.
- **Status**: the Azure app's Function app
  page, or the environment's deployments
  in GitHub.
- **Logs**: `backend/infra/logs.sh` in
  Safari's Cloud Shell (the last day's
  requests: time, route, status, ms).
  Agents never sign in to Azure, and
  request rows stay out of GitHub
  Actions: this repo is public, so
  anyone can download its workflow
  logs, and a read-only identity limits
  what a workflow can query, not who
  reads its output. A workflow showing
  only a summary (requests and errors
  over a day) was weighed; the
  maintainer found it not needed on
  2026-12-28.
- **Costs**: Cost Management in the Azure
  app, for the resource group. The budget
  emails before it's used up, but it's an
  alert, not a cap.
- **New Plaid keys**: run `plaid.sh`
  again; it restarts the app.
- **New token**: in Cloud Shell,
  `rm ~/.lessmoney/staging-token` and run
  `setup.sh` again. The old token stops
  working.
- **Tear down**: remove each bank on the
  setup page first, then
  `backend/infra/teardown.sh` deletes the
  resource group (everything above),
  purges the Key Vault and deletes the
  token. Then delete the `staging`
  environment in GitHub.

## Checking the logs for secrets

Roadmap 5 asks that Azure's request
telemetry keep no token, OAuth return
parameter or account identifier. Two
read-only queries check the stored logs
from Safari's Cloud Shell. Neither prints
a value it finds.

The first counts, per table over the last
7 days, rows with a query string, a Plaid
token (`access-sandbox-…` and the like), a
64-character hex string (the app token's
shape), a 37-character run (the shape of
Plaid's Item and account IDs), the words
`access_token`, `public_token`,
`oauth_state_id`, `account_id`, `bearer`
or `authorization`, or a saved client IP:

```
cd ~/less-money
. backend/infra/common.sh
export AZURE_EXTENSION_USE_DYNAMIC_INSTALL=yes_without_prompt
export AZURE_EXTENSION_DYNAMIC_INSTALL_ALLOW_PREVIEW=true
ws=$(az monitor log-analytics workspace show -g "$group" -n "$(output workspace)" --query customerId -o tsv)
az monitor log-analytics query -w "$ws" -o tsv --query "[].Line" --analytics-query '
union withsource=Table isfuzzy=true AppRequests, AppTraces, AppExceptions, AppDependencies
| where TimeGenerated > ago(7d)
| extend Row = tostring(pack_all())
| summarize Rows = count(),
    Query = countif(tostring(Url) contains "?"),
    Tokens = countif(Row matches regex @"(access|public|link)-(sandbox|development|production)-"),
    Hex64 = countif(Row matches regex @"[0-9a-fA-F]{64}"),
    Ids = countif(Row matches regex @"[A-Za-z0-9]{37}"),
    Words = countif(Row has_any ("access_token", "public_token", "oauth_state_id", "account_id", "bearer", "authorization")),
    IPs = countif(isnotempty(ClientIP) and ClientIP != "0.0.0.0")
  by Table
| project Line = strcat(Table, ": ", Rows, " rows; query strings ", Query, "; Plaid tokens ", Tokens, "; 64-hex ", Hex64, "; 37-char IDs ", Ids, "; key words ", Words, "; client IPs ", IPs)'
```

Clean means 0 for every count after the
rows. "37-char IDs" also matches long
names that aren't IDs. The second query
sorts those matches into classes and
prints only counts: no value, prefix,
operation or text around a match, so it
is safe to run on live data too. A match
is "known .NET frame" if it is exactly
`HandleNonSuccessAndDebuggerNotification`,
"name-shaped" if it is only capitalised
words (letters, no digits, like an Azure
event or feature-flag name; a random
Plaid ID almost never is), and
"unverified" otherwise:

```
cd ~/less-money
. backend/infra/common.sh
export AZURE_EXTENSION_USE_DYNAMIC_INSTALL=yes_without_prompt
export AZURE_EXTENSION_DYNAMIC_INSTALL_ALLOW_PREVIEW=true
ws=$(az monitor log-analytics workspace show -g "$group" -n "$(output workspace)" --query customerId -o tsv)
az monitor log-analytics query -w "$ws" -o tsv --query "[].Line" --analytics-query '
union withsource=Table isfuzzy=true AppRequests, AppTraces, AppExceptions, AppDependencies
| where TimeGenerated > ago(7d)
| extend Bag = pack_all()
| where tostring(Bag) matches regex @"[A-Za-z0-9]{37}"
| mv-expand Key = bag_keys(Bag) to typeof(string)
| extend Ms = extract_all(@"([A-Za-z0-9]{37,})", tostring(Bag[Key]))
| mv-expand M = Ms to typeof(string)
| where isnotempty(M)
| extend Class = case(
    M == "HandleNonSuccessAndDebuggerNotification", "known .NET frame",
    M matches regex @"^([A-Z][a-z]+)+$", "name-shaped",
    "unverified")
| summarize Count = count() by Table, Key, Class
| project Line = strcat(Table, " ", Key, ": ", Class, " x", Count)'
```

Each line names a table, a column and a
class. Any "unverified" line means the
check hasn't passed: don't paste rows or
samples into a chat or an issue; have an
agent write a narrower check that still
prints only classes and counts.

Result on 2026-12-18 (7 days, Sandbox):
AppRequests 92 rows, AppTraces 278,
AppExceptions 3, every count 0 except 14
"37-char" rows (11 traces, 3
exceptions). An earlier version of the
second query, since replaced because it
printed text around each match, showed
all 14 were Azure's own names: trace
event names starting `Func` or `Prim`,
feature-flag names starting `Enab` in
host startup traces, and, in the
exceptions' stack traces,
`TaskAwaiter.HandleNonSuccessAndDebuggerNotification`.
No Plaid ID, so no redaction was needed.

Result on 2026-12-19 (7 days, after the
first live link): AppRequests 113 rows,
AppTraces 321, AppExceptions 4, every
count 0 except 15 "37-char" rows. The
second query classed their matches by
shape: AppExceptions `Details` known
.NET frame x8, AppTraces `Properties`
name-shaped x13, AppTraces `Message`
name-shaped x4, none unverified. So no
confirmed secret match; a shape class
doesn't verify the value itself. All 4
exceptions (Dec 13 to 19) were the web
server's `ConnectionAbortedException`,
with no function name: a client hung up
mid-request. The newest came between
two successful syncs, during app
switching; every request that day
returned 200.

## What it costs

Flex Consumption bills per execution and
memory-second; its monthly free grant
(pay-as-you-go subscriptions) covers far
more than this needs. Storage and logs
cost cents at this size, and Log
Analytics' first 5 GB a month is free.
Expect a few cents a month, not zero; the
budget alert says if that changes.

None of this is a hard limit. The logs'
daily cap stops ingesting only after it's
passed, so a day can overshoot, and the
overshoot is billed. It doesn't limit
executions or storage transactions either:
a request flood still costs per request.
One instance at most bounds how fast that
grows, and the budget emails when it
does; teardown stops it.

## Phone notes

What needed a workaround on the iPhone
(first setup, December 2026):

- The Azure app's Cloud Shell couldn't
  create its storage on first use
  (`UserSettingsNetworkTypeInvalid`).
  Safari at `shell.azure.com` could;
  after that, the app's Cloud Shell
  connects fine.
- A new subscription needs
  `az provider register -n
  Microsoft.CloudShell` once, or Cloud
  Shell warns on every start.
- Pasting in Safari's Cloud Shell: a
  long-press shows no menu; a triple tap
  does.
- `logs.sh` works only in Safari's Cloud
  Shell. The Azure app's fails with
  "Timeout waiting for token from
  portal" (audience
  `api.loganalytics.io`).
- Cloud Shell drops when you switch apps.
  Stay on it while `setup.sh` runs; if it
  drops, reconnect and run it again.

Charges seen: on 2026-12-14, Cost
Management for `rg-lessmoney-staging`
showed under $0.01 for December 2026,
and the `lessmoney-monthly` budget at
0% of its 5 USD.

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
