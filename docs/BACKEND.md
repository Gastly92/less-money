# Backend (staging)

Roadmap PR 4: a small Azure Function in
`backend/` that serves **fake data only**,
deployed from GitHub, to prove hosting,
deploys, sign-in, logs and costs work from
an iPhone before any bank data (PR 5).

## What runs

All in the resource group
`rg-lessmoney-staging`
(`backend/infra/main.bicep`):

- **Function app** (Flex Consumption,
  Python 3.13): `GET /api/accounts`
  returns made-up accounts and
  transactions marked `"fake": true`. At
  most one instance, the smallest size,
  none kept running. That instance takes
  up to 16 requests at once (Python's
  default of one left requests waiting a
  minute: `docs/STATUS.md`).
- **Storage account** for the Functions
  host and deploy packages. No account
  keys: only Entra identities get in.
- **Log Analytics and Application
  Insights**: request logs, 30 days kept,
  with a 0.1 GB daily cap (a brake, not a
  ceiling: see the costs below).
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
  `Authorization: Bearer <token>`. A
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
  from the IP). Fine for fake
  data. Before any bank data (roadmap PR
  5), inspect what's stored, or redact it
  on the way in.
- HTTPS only (TLS 1.2+), and every
  response says `Cache-Control: no-store`.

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

- **Status**: the Azure app's Function app
  page, or the environment's deployments
  in GitHub.
- **Logs**: `backend/infra/logs.sh` in
  Safari's Cloud Shell (the last day's
  requests: time, route, status, ms).
- **Costs**: Cost Management in the Azure
  app, for the resource group. The budget
  emails before it's used up, but it's an
  alert, not a cap.
- **New token**: in Cloud Shell,
  `rm ~/.lessmoney/staging-token` and run
  `setup.sh` again. The old token stops
  working.
- **Tear down**: `backend/infra/teardown.sh`
  deletes the resource group (everything
  above) and the token. Then delete the
  `staging` environment in GitHub.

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
