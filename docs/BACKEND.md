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
  Python 3.12): `GET /api/accounts`
  returns made-up accounts and
  transactions marked `"fake": true`. At
  most one instance, the smallest size,
  none kept running.
- **Storage account** for the Functions
  host and deploy packages. No account
  keys: only Entra identities get in.
- **Log Analytics and Application
  Insights**: request logs, 30 days kept,
  0.1 GB a day at most.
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
  Logs keep the route, status and time.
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
  No Azure key or password is stored in
  GitHub. PRs and forks can't deploy.
- The environment's `AZURE_STAGING`
  variable holds the IDs and names
  `setup.sh` prints. None are secret.
- After deploying, it checks anonymous
  and wrong-token requests get `401` and
  nothing cacheable (`infra/probe.sh`).

## One-time setup (from the iPhone)

Claude walks you through this in the chat,
one step at a time. In short:

1. In the Azure app, open Cloud Shell
   (Bash) and clone the repo.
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
   one gets the fake data.

Running `setup.sh` again updates the
resources and keeps the token and the
budget.

## Day to day

- **Status**: the Azure app's Function app
  page, or the environment's deployments
  in GitHub.
- **Logs**: `backend/infra/logs.sh` in
  Cloud Shell (the last day's requests).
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

## Phone notes

What needed a workaround on the iPhone,
and charges seen: recorded here after the
first setup.
