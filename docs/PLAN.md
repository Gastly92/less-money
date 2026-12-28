# Less Money: design plan

Status: proposed for review. No hosting,
provider signup, or release is approved by
this document.

## Product scope

Less Money is a read-only personal finance
dashboard. “Less is more” is a nod to Unix's
`less` and `more`, and to making everyday
finance features available without charging
for the app. The repository is `less-money`.
Working subtitle: **Balances & spending**.
The public App Store name has not been
reserved.

The product is broader than its first widget:

1. **Overview:** see checking, savings,
  credit cards, and investments across
  accounts. Show as-of time and currency;
  keep amounts owed distinct from assets, and
  don't silently add unlike currencies.
2. **Transactions:** one filterable list,
  newest first by default. Start with account
  and date filters. Distinguish pending and
  posted when the source provides that
  information.
3. **Home Screen widget:** one small
  recent-transactions widget. Show the last
  few charges and the age of the feed, with a
  tap into the app. This is the first Rocket
  Money premium feature to build without an
  app subscription, not the definition of the
  whole app. Rocket Money can remain the
  existing full-featured tool while Less
  Money proves its value.
  [Rocket Money widget reference](https://help.rocketmoney.com/en/articles/9217610-rocket-money-widgets)

The first useful build is **overview plus
widget**, supported by a small transaction
model. The full transactions screen can
follow. The first live test is one supported
U.S. card, then Amex and Citi together. Do
not promise every account type at launch. Let
manual balances cover institutions or
brokerages that aren't connected. No
payments, money movement, trades, investment
advice, budgeting suite, or subscription
cancellation in this scope.

Added by the maintainer on 2026-12-28
([ROADMAP.md](ROADMAP.md), 12–15): an
overview summary by kind with Net cash,
money in and out by period, and
recurring and upcoming transactions.
Budgets stay out. Manual balances were
scrapped with roadmap 10.

## Recommended first implementation

- Follow
  [ios-template’s existing-repo guide](https://github.com/Gastly92/ios-template/blob/main/docs/NEW-APP.md)
  for SwiftUI, XcodeGen, CI, and TestFlight.
  Keep development and operations usable from
  an iPhone; GitHub's macOS runners do the
  building. Put the Azure code in `backend/`
  in the same repo, deployed separately. Keep
  app settings in this repo, but call the
  template's shared iOS workflows and scripts
  at a pinned release. Fix shared CI upstream
  in `ios-template`; adopt releases here
  through Dependabot pin bumps. The widget
  needs an upstream release that supports
  extension signing, entitlement checks, and
  an explicit coverage policy. See roadmap PR
  3.
- Start with fake fixtures and an internal
  TestFlight build. Prove one staging
  Function from the phone before spending
  time on bank linking. Use a separate Azure
  resource group and separate credentials.
  Keep Adventure Tracker on its existing
  Cloudflare deployment; reuse the
  GitHub-driven workflow idea, not its
  authentication or storage.
- Use Plaid **Transactions only** for the
  first live slice. Prefer a private setup
  page in Safari with Plaid Link so the app
  does not need native Link or Universal
  Links initially. Browser OAuth can still
  require an HTTPS return URL registered with
  Plaid; validate the return flow on iPhone
  in Sandbox first. Link a second card only
  after proving the first round trip. Once
  the live pilot works, move linking into
  the app with native Link and a Universal
  Link return, and retire the setup page
  (roadmap PR 8).
  [Link for web](https://plaid.com/docs/link/web/)
  ·
  [Native iOS Link](https://plaid.com/docs/link/ios/)
- Keep the Plaid secret and issued access
  tokens server-side, ideally in Azure Key
  Vault with a managed identity. Return only
  the data the authenticated client needs.
  Keep transaction history on the phone by
  default. The backend can relay incremental
  updates to the app; if independent server
  polling proves useful, revisit how to
  persist a sync cursor and a bounded
  recent-feed cache. Do not advance a server
  cursor without safely persisting the
  corresponding results. Do not add a
  server-side history database by default.
- Fetch on app open and on demand, in the
  app and from a button on the widget,
  and through the day with best-effort
  background refresh (roadmap PR 7): the
  widget staying fresh is the app's main
  reason. Write only a small widget
  snapshot to an App Group. Refresh the
  WidgetKit timeline after a successful sync,
  keep last-known data on failures, and mark
  it stale instead of showing a false empty
  state. Show no financial content by default
  until configured; provide an option to hide
  amounts or merchant details and mark
  sensitive widget views for redaction.
  Distinguish last fetched by this app from
  when an institution actually updated its
  data.
  [WidgetKit timing](https://developer.apple.com/documentation/widgetkit/timeline)
  ·
  [Background task timing](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate)
  ·
  [Widget privacy](https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension)

There are two independent delays: the
institution/provider publishing the charge
and iOS giving the app/widget time to
refresh. A preferred interval is reasonable;
an exact schedule or instant charge
notification is not. Plaid typically checks
for updates one to four times a day, varying
by institution. Measure pending and posted
behavior on the target cards. A scheduled
Function or Plaid webhook may improve server
freshness, but won't force the widget to
redraw. Widget push adds infrastructure and
remains opportunistic.
[Plaid timing](https://plaid.com/docs/api/products/transactions/)
·
[Widget pushes](https://developer.apple.com/documentation/widgetkit/updating-widgets-with-widgetkit-push-notifications)

## Data sources and tradeoffs

| Approach | What works | Why it isn't the first choice, or what to prove |
| --- | --- | --- |
| **Plaid Trial + own backend (recommended live experiment)** | Plaid lists U.S. Amex and Citi OAuth on the Trial. It covers real Transactions, Balance, and Investments within the Trial's product bundle. A U.S.- or Canada-based developer with an eligible new team can apply, verify email and identity, and accept Plaid's terms without an LLC or business registration. | Ten lifetime Item creations on a Trial team, normally one per institution login. Amex and Citi should usually consume two; deleting an Item doesn't give the slot back. Reconnect with Link update mode when appropriate. No published wall-clock countdown was found, and additional Items require an upgrade, not automatic billing. Paid upgrade can make existing subscription products billable. Use Sandbox for disposable tests; don't burn Trial slots. Exact card coverage, latency, and eligibility still need testing. [Trial](https://support.plaid.com/hc/en-us/articles/39994173227159-What-is-the-Plaid-Trial-plan) · [Billing](https://plaid.com/docs/account/billing/) · [Updates and reconnects](https://plaid.com/docs/link/update-mode/) |
| **SimpleFIN Bridge** | Direct iPhone-to-Bridge fetching; no custom backend and no bank password in the app. The setup token is exchanged for revocable per-user access. Free fake-data demo. | Real U.S./Canadian sync is $1.50/month or $15/year plus tax at time of review. Bridge still handles data; it is designed around daily updates. Check actual bank/card/brokerage coverage and do not assume holdings are available. Good fallback if simpler operations matter more than $0 sync. [Pricing](https://bridge.simplefin.org/) · [Developer guide](https://beta-bridge.simplefin.org/info/developers) · [Institution search](https://beta-bridge.simplefin.org/search-institutions) |
| **Teller development** | Free testing with real data for up to 100 enrollments. | Live requests need a client certificate and private key; keep those server-side. Coverage for the exact Amex and Citi cards was not tested; Plaid explicitly lists both issuers. Development access is not a commitment to free production hosting. [Environments](https://teller.io/docs/guides/environments/) · [Authentication](https://teller.io/docs/api/authentication/) |
| **FinanceKit** | Eligible Wallet data available on-device without our own backend. | U.S. coverage is Apple Card, Apple Cash, and Savings; U.K. coverage differs. Requires Apple approval for a managed entitlement and an organization developer account. Not a route to general U.S. Amex/Citi coverage. [Eligibility](https://developer.apple.com/financekit/) · [Organization requirement](https://developer.apple.com/documentation/FinanceKit) |
| **Direct issuer APIs** | A supported official API can work for a narrow personal connector; Schwab, for example, has an individual brokerage API. | Amex and Citi advertise data APIs, but a self-serve path to live consumer card transactions for an individual developer was not verified for either. A backend doesn't grant bank API access. U.S. open-banking rule compliance dates are stayed as of this research. Don't collect bank passwords or scrape bank sites. [Amex](https://developer.americanexpress.com/open-banking) · [Citi](https://developer.citi.com/) · [Schwab](https://developer.schwab.com/products/trader-api--individual) · [CFPB](https://www.consumerfinance.gov/compliance/compliance-resources/other-applicable-requirements/personal-financial-data-rights/) |
| **Purchase alerts or Wallet Shortcuts** | Free, phone-only experiment for a glanceable recent-alerts widget. Try the lowest purchase alert threshold permitted by each card and check actual merchant, amount, and timing in email or text before building a parser. Wallet transaction automation can cover supported taps. | No history, balances, reconciliation, or guaranteed coverage; threshold, delivery format, and institution behavior vary. Don't treat fraud alerts, declines, or pending authorizations as settled charges. Wallet taps miss physical cards and many other purchases. [Amex alerts](https://www.americanexpress.com/en-us/credit-cards/credit-intel/fraud-alerts/) · [Citi alerts](https://www.cardbenefits.citi.com/Credit-And-Account-Protection.aspx) · [Shortcuts triggers](https://support.apple.com/guide/shortcuts/communication-triggers-apdd711f9dff/ios) |
| **Manual balances and statement imports** | Works without a subscription, a bank connection, or our backend. Keep records on the phone. CSV is a sensible first import format. | No automatic freshness; files differ across issuers. Import previews, duplicate handling, and explicit as-of dates matter. Keep as a fallback and a viable free mode even if live sync exists. |

## Hosting and phone-only operations

| Host | Upside | Tradeoff / decision |
| --- | --- | --- |
| **Microsoft Azure (leaning toward)** | Functions Flex Consumption has a recurring pay-as-you-go grant of 250,000 executions and 100,000 GB-seconds per month. GitHub Actions can deploy with short-lived OIDC credentials; the iPhone app supports monitoring and Cloud Shell. | Storage, Key Vault, logs, and overages can cost money; don't promise a $0 total. Avoid always-ready instances for the pilot. Put a low budget alert on the resource group; that alert is not a hard cap. The full portal does not officially support iPhone Safari. Prove initial provisioning, deploy, monitoring, and cleanup from the phone. [Functions pricing](https://azure.microsoft.com/en-us/pricing/details/functions/) · [Storage requirements](https://learn.microsoft.com/en-us/azure/azure-functions/storage-considerations) · [Budget alerts](https://learn.microsoft.com/en-us/azure/cost-management/tutorial-acm-create-budgets) · [Mobile Cloud Shell](https://learn.microsoft.com/en-us/azure/azure-portal/mobile-app/cloud-shell) · [Browser support](https://learn.microsoft.com/en-us/azure/azure-portal/azure-portal-supported-browsers-devices) |
| **Cloudflare Workers** | Already familiar and GitHub-driven. Free Workers have a shared allowance of 100,000 requests/day and 10 ms CPU per invocation. Cloudflare describes free users as helping attract direct network connections that lower transit costs; some free users also upgrade. Cloudflare says it doesn't sell user data. | Free caps can interrupt service. The self-serve agreement restricts processing or collecting credit-card information on properties receiving Free Services; applicability to read-only, masked Plaid activity is unverified. Don't route live data there without clarification. Paying buys capacity, not automatic authentication or a blanket terms clearance. Leave Adventure Tracker there. [Limits](https://developers.cloudflare.com/workers/platform/limits/) · [Economics](https://blog.cloudflare.com/cloudflares-commitment-to-free/) · [Terms](https://www.cloudflare.com/terms/) |
| **AWS, Google Cloud, Render, hosted Supabase** | AWS has Lambda, iPhone CloudShell, and GitHub OIDC. Render offers a straightforward Git deploy; Supabase bundles Postgres, auth, and functions. | Avoid Google and Amazon products for this project. Render is independent but uses AWS for much of its platform; hosted Supabase runs projects on AWS. Supabase Free can pause after inactivity; Render Free can sleep and its free Postgres expires. Neither is the recommended alternative. [Render infrastructure](https://render.com/blog/render-joins-aws-marketplace) · [Supabase regions](https://supabase.com/docs/guides/platform/regions) |
| **Vercel Hobby** | Free serverless functions and GitHub deployments for personal use. | Hobby is non-commercial; review hosting dependencies and plan terms before considering it for a public project. It doesn't replace managed sign-in or bank sync. [Hobby plan](https://vercel.com/docs/plans/hobby) |
| **Other options** | Fly.io has a small monthly free allowance and runs apps on its own and rented bare-metal infrastructure. Oracle Cloud offers Always Free compute. DigitalOcean App Platform deploys from GitHub. | Fly lists AWS and Google as subprocessors. DigitalOcean lists Google Cloud for infrastructure, and its dynamic services start at $5/month. Oracle can reclaim idle free compute and a VM adds patching and maintenance. Don't assume unrelated subprocessors meet the preference; recheck each vendor if strict exclusion is required. [Fly free plan](https://fly.io/changelog/introducing-the-free-plan/) · [Fly subprocessors](https://fly.io/legal/sub-processors/) · [Oracle free resources](https://docs.oracle.com/en-us/iaas/Content/FreeTier/freetier_topic-Always_Free_Resources.htm) · [DigitalOcean subprocessors](https://www.digitalocean.com/trust/subprocessors) |

Codex or Claude can write scripts and
workflow changes without inheriting a
signed-in Azure session. The maintainer signs
into Azure Cloud Shell on iPhone for one-time
setup. Use a deployment identity scoped to
the target app and GitHub repo/environment;
don't give the workflow a subscription Owner
role. Use a separate runtime identity for
secret access. Review deploy-affecting
changes before merging; never expose
production secrets to fork or PR-preview
builds.
[Azure GitHub OIDC](https://learn.microsoft.com/en-us/azure/developer/github/connect-from-azure-openid-connect)

## Security and distribution

- Authenticate the browser setup and every
  data route. Use an explicit owner allowlist
  and a revocable app credential in Keychain
  if needed. An obscure URL is not
  authentication. Deny anonymous and invalid
  requests without exposing private response
  data. Restrict Plaid access to read-only
  products.
- Require HTTPS, use noncacheable private
  responses, and never log access tokens,
  OAuth return parameters, account
  identifiers, merchants, or amounts. Keep
  downloaded data, widget snapshots, and
  fixtures separate. Store only what the
  client needs; disable unintended backups
  for sensitive local caches, and document
  disconnect, deletion, and credential
  rotation. No bank credentials, secrets, or
  real transactions in git, agent chats, CI
  logs, screenshots, or test fixtures. Use
  fake data by default.
- **Personal beta first:** use internal
  TestFlight with the existing developer
  membership and no public listing. Builds
  expire after 90 days. A public source repo
  and self-hosting guide are a separate
  decision from publishing a shared hosted
  service. Each user would use their own
  eligible Plaid team, deployment,
  credentials, and app build; don't share the
  maintainer's tokens or Trial slots. Hosting
  and Apple signing may still cost money.
  [Internal TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers)
- **If publishing:** check Apple's
  sensitive-data and regulated-services rules
  and Plaid's terms before building a shared
  service. No blanket open-source or
  on-device exemption. Apple doesn't require
  an LLC specifically; organization-only
  paths require a qualifying entity.
  [OpenStatement](https://apps.apple.com/us/app/openstatement/id6820634735)
  and
  [Simple Budget](https://apps.apple.com/us/app/simple-budget-money-tracker/id6817035730)
  are individual-seller precedents for
  optional SimpleFIN, not guarantees for
  Plaid. Neither listing advertised a
  recent-transactions widget when checked.
  [App Review rules](https://developer.apple.com/app-store/review/guidelines/#privacy)
  ·
  [Pre-submission appointments](https://developer.apple.com/help/app-review/before-submitting-for-review/app-review-appointment/)

See [Implementation roadmap](ROADMAP.md) for
the proposed PR sequence. Provider terms,
pricing, and eligibility can change; recheck
before creating a paid resource or connecting
real accounts.
