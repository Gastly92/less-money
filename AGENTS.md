# AGENTS.md

Shared instructions for every agent in
this repo; `CLAUDE.md` imports them for
Claude. Notes that name Claude Code's
tools mean: use your own equivalent.

For any pull request work, follow
[REVIEWING.md](REVIEWING.md):
@REVIEWING.md
When authoring a pull request, follow
[WORKFLOW.md](WORKFLOW.md):
@WORKFLOW.md
For local time and notifications, follow
[PREFERENCES.md](PREFERENCES.md):
@PREFERENCES.md
For decisions and session handoffs, follow
[CONTINUITY.md](CONTINUITY.md):
@CONTINUITY.md
All four are identical copies of the
masters in `Gastly92/agent-city`. Change
them there first, then copy every master
to every repo.

LessMoney: a SwiftUI iPhone app, set up for
developing entirely from an iPhone with
Claude Code and the GitHub app, never a
desktop or Mac. Everything that needs a
Mac (building, testing, signing,
uploading) runs in CI.

## This app
- What it is: Less Money, a read-only
  personal finance dashboard: balances
  across accounts, a transactions list,
  and a recent-transactions Home Screen
  widget. Plan: `docs/PLAN.md`; the PR
  order: `docs/ROADMAP.md`; what's left
  and what was decided:
  `docs/STATUS.md` (read it first, keep
  it current and short: delete what's
  done). So far: the
  overview (a row per kind with its sum,
  opening to its accounts, Net cash,
  recent activity; `Overview`), the
  Spending screen (income and spending
  by period, by Plaid's category or the
  user's Count as choice; `Spending`,
  `Counted`; `docs/BACKEND.md`, "What
  counts"), the
  Transactions screen (every one, by
  name, account, period or dates,
  amount, and how it counts; `Ledger`),
  the Recurring screen (what repeats, and
  what's expected in the next 30 days;
  `Recurring`),
  and Settings (the Bank, Accounts and
  Widget screens), each a tab
  (`MainView`), a nickname for each
  account, shown in place of the bank's
  name, which stays (the Accounts
  screen; `Account.title`), the
  Home
  Screen widget, and Plaid Sandbox banks
  synced from the backend (the
  Bank screen; `Refresher`, `Syncing`,
  token in the Keychain via `Tokens`;
  `docs/BACKEND.md`, "The app").
- The widget (`LessMoneyWidget`, the
  template's `docs/WIDGETS.md`) reads a
  narrow feed (`WidgetFeed`: the newest
  sixteen transactions, of which the
  medium widget shows three and the large
  one as many as fit, each with its
  account's nickname if it has one; and
  the month's
  totals and Net cash, which a second
  widget, `MonthView`, shows)
  that the app saves
  in the App Group
  `group.com.gastly92.lessmoney`
  (`FeedSync`, `FeedWriter`) on launch
  and after each change, then reloads
  the widget. It shows nothing until
  turned on in the Settings tab's Widget
  screen, which can also hide payees and
  amounts (settings: `@AppStorage` with
  the `UserDefaults` `AppLaunch` passes
  in, set per screen by
  `ScreenID.prepare`). A failed save
  keeps the last feed, which the widget
  marks out of date after a day, unless
  the change was more private (off, or
  details hidden): then the last feed is
  removed, and if that fails too the
  Widget screen says so and offers Try
  again (`FeedWriter.Saved`). The
  widget's refresh button
  (`RefreshIntent`) runs in the app's
  process, started in the background if
  need be: `WidgetRefresh` asks the
  banks and syncs, saves
  the feed and reloads the widget.
  Either dates the feed when a
  refresh last got every bank up to
  date, and marks it after one that
  failed or found Plaid still getting a
  bank's transactions
  (`WidgetFeed.after`,
  `SyncResult.doneKey`). The
  widget also fetches by itself when
  iOS reloads it, app running or not
  (`FeedFetch`, 0.7.5): the newest rows
  alone, not Net cash or the month's
  totals, from `POST /api/recent` into its
  own
  file (`Fetched`), shown when newer
  than the app's feed and fetched under
  the same settings, nicknames and saved
  token
  (`WidgetFeed.shown`, `fits`; the app
  drops them on such a change), at
  most every two hours, with the token
  read from the Keychain in the App
  Group's access group (`SharedToken`).
  Its
  code is in `LessMoney/Widget/`,
  compiled into the app so tests run it;
  only `LessMoneyWidget/` is untested
  (`.github/untested.txt`).
- The backend (`backend/`,
  `docs/BACKEND.md`): an Azure Function
  (Python, Flex Consumption) behind a
  bearer token whose SHA-256 is its
  `TOKEN_SHA256` setting: fake data, and
  Plaid, Sandbox or production as
  `plaid.sh` stored (keys and access
  tokens in Key Vault, the Safari setup
  page in `site/link.html`). Only the
  standard library talks to Plaid and Key
  Vault (`lessmoney/web.py`), faked in
  tests.
  Its unit tests run in CI Gate
  (`backend.yml`, 100% line and branch
  coverage); `backend-deploy.yml` deploys
  `main` to staging over GitHub OIDC (the
  `staging` environment). The resources
  are `backend/infra/main.bicep`, which
  the maintainer applies with `setup.sh`
  in Azure Cloud Shell; agents never sign
  in to Azure. Run the tests before
  pushing backend changes (`pip install
  -r backend/requirements-test.txt`, then
  `coverage run -m unittest discover` and
  `coverage report` in `backend/`).
- Pieces of the template's sample this
  app removed, to copy back from
  `Gastly92/ios-template` when needed:
  notifications (`Notifier`, `Reminder`
  and their tests), and long-press menus
  in UI tests (`menuItem`, which presses
  again on a runner stall, and the test
  that taps first so that path runs).
  0.0.1 could
  schedule the sample's repeating
  reminder, so each launch clears it
  (`LegacyReminder`).
- Bundle ID `com.gastly92.lessmoney`.

## Pull requests
- Each agent uses its own default branch
  prefix (Claude: `claude/`, Codex:
  `codex/`) and targets `main`. Push only
  to your own branch.
- CI can commit snapshots to a PR branch,
  so fetch the branch head before pushing.

## Building
- This container is Linux: nothing
  Swift/Xcode builds locally. CI is the
  compiler.
- CI is shared. `ios-build.yml` and
  `record-snapshots.yml` call the template's
  `app-ci.yml`, `testflight.yml` its
  `app-upload.yml`, `pages.yml` its
  `app-pages.yml` and `snapshot-status.yml`
  its `app-status.yml`, all pinned to one
  release of `Gastly92/ios-template`, and run
  its scripts at that release from `.ci`. The
  pin is whatever `ios-build.yml` says
  (`app-ci.yml@v...`): read it there, as a
  version written in a doc goes stale. A CI
  or script fix is made in the template and
  reaches here as a Dependabot PR moving
  every pin to the new release: check its CI
  and the release notes; the maintainer
  merges.
- How that CI works is the template's to
  explain, at the release pinned, not this
  file's: the jobs and test sessions, what a
  docs-only PR or push skips, when a run
  reuses an earlier one, which stalls get a
  second try, how images are recorded and
  what holds a merge. Read its `AGENTS.md`
  ("Building") and `docs/` at that release,
  `docs/CI-REUSE.md` above all. After running
  `.github/setup-ci.sh`:

  ```sh
  git -C .ci show HEAD:AGENTS.md
  git -C .ci show HEAD:docs/CI-REUSE.md
  ```

  or open the tag on GitHub. Template docs
  copied into this repo's `docs/` when the
  app was made (`NEW-APP.md`,
  `SNAPSHOT-APP.md`, `IOS-UPDATES.md`,
  `ICLOUD.md`) are setup guides from that
  day; where they differ from the pin, the
  pin is right. A green check alone doesn't
  say a build was tested: read the run's
  summary, and report reuse as WORKFLOW.md
  says.
- This app's settings:
  `compiled-strings: true`, the same in
  `ios-build.yml` and `record-snapshots.yml`,
  and TestFlight's `entitlements` and
  `extensions` (the widget); `parallel` is
  off, so one Mac runs every session.
  `CI Gate` (`gate.sh`, a job of
  `ios-build.yml` itself) is the single
  pass/fail check for a PR and needs the
  shared jobs (`Checks`) and this app's
  `Backend` job (`backend.yml`, the Azure
  Function's tests); a job added there goes
  in the gate's `needs`. The `main` ruleset
  requires it and `Snapshots`, so keep both
  names.
- Tests: `LessMoneyTests/` (unit tests for
  logic in `LessMoney/Models/`) and
  `LessMoneyUITests/` (XCTest UI tests that
  launch the app and check the screen).
  Both run in the scheme's test action.
- Screens: every full screen is a view in
  `LessMoney/Views/Screens/` (one per file;
  pieces of screens go in
  `Views/Components/`). Each screen and
  screen state has a case in `ScreenID`
  (`LessMoney/Support/`, also compiled into
  the UI tests) and is shown by
  `LessMoney/Views/ScreenHost.swift`, which
  UI tests open directly with
  `-showScreen <id>`. CI's `Screen list`
  check fails if a screen in
  `Views/Screens/` isn't in `ScreenHost`.
  `Build & Test`'s `Screen list gate`
  (`unpictured.sh`) fails on view code no
  ScreenID draws (from the localization
  shard's coverage), so every state gets a
  snapshot. Lines that are never drawn
  (what a tap does, a sheet's contents) go
  in `.github/unpictured.txt` with why.
- Accessibility: use system colors and
  text styles (or `@ScaledMetric` for big
  custom sizes) so text scales and both
  light and dark mode work; the
  `fixed_font_size` lint rule flags fixed
  sizes. Large text snapshots show every
  screen scaled. Check on the phone too
  before a release.
- All user-facing text must be
  translatable:
  - In views, pass literals to `Text`,
    `Label`, `Button`, etc. Helper
    parameters that reach `Text` are
    `LocalizedStringKey`, not `String`.
    Never join text with `+` (one literal,
    or a `"""` literal with `\` line
    breaks).
  - Text built in `Models/` or `Support/`
    uses `String(localized:)`, as whole
    sentences (no gluing words together).
    A SwiftLint rule flags plain sentences
    there.
  - Words that change with a number ("1
    day" / "2 days") get plural forms in
    `LessMoney/Localizable.xcstrings`; edit
    its JSON by hand (no Xcode here).
  - CI's `String catalog` check
    (`check-strings.py`) fails on catalog
    keys no Swift string uses any more
    (delete them with the code), and on
    keys missing a translation into any
    language the catalog has. With the
    `compiled-strings` setting, the build
    also fails on a string the compiler
    found that the catalog lacks
    (`compiled-strings.py`).
  - `LocalizationTests` runs every
    `ScreenID` in a pseudo-language that
    brackets translatable text, and fails
    on unbracketed text
    (`LocalizationCheck`; tell it which
    system text to let through).
- SwiftLint runs in CI with `--strict`
  (warnings fail). Config:
  `.swiftlint.yml`. Every opt-in rule is
  on; the few turned off each say why
  there. When two rules disagree, keep the
  one that makes code shorter. No
  `swiftlint:disable` comments in code:
  fix the cause (a flagged line usually
  has a cleaner form), or turn the rule
  off in `.swiftlint.yml` with a reason.
  Run `.github/scripts/swiftlint.sh`
  before pushing Swift changes: CI's
  `SwiftLint` check runs the same script, in
  Docker with the version the template
  pins (the session start hook prepares
  it).
- Lines max 45 chars, so a diff line fits
  a phone in portrait without wrapping.
  This covers docs, YAML and scripts too:
  CI's `Line length` check runs
  `check-lines.py` (it skips URLs, single
  unbreakable words, Markdown tables and
  code blocks, and `uses:` lines). It
  reads only files git tracks, so `git
  add` new files before running it.
  Indent with 2 spaces. To fit:
  - Prefer short, clear names; a long line
    often means a name could be shorter.
  - Pull deeply nested view code into a
    small helper view or property, but
    only where nesting is what pushes lines
    over.
  - Use the helpers: `.testID(_:)`,
    `.fullWidth(_:)`, `.wrapsText()`
    (`Views/Components/ViewHelpers.swift`);
    in UI tests `App.show`, `App.start`,
    `app.text/button/bar(_:)`,
    `element.appears()`.
  - Long text uses a `"""` literal with
    `\` line breaks (one key, still one
    sentence).
  - Otherwise wrap: one argument per line
    is fine.
- Wrapped Swift lines go in one level (2
  spaces), never aligned by hand:
  SwiftLint's `indentation_width` rule
  checks it.
- Compiler warnings are errors, and every
  target builds in Swift 6 language mode,
  so data races are compile errors. The
  `unchecked_concurrency` lint rule bans
  the ways around that check
  (`@unchecked Sendable`,
  `nonisolated(unsafe)`,
  `@preconcurrency`). A handler for
  notifications Apple posts from
  background threads (Core Data,
  CloudKit) is `@Sendable` and hops to
  the main actor itself (`Task {
  @MainActor in … }`): a main-actor
  handler compiles but crashes when the
  post comes from another thread.
- Coverage gate (`coverage.sh`): every line
  of the app must run in tests (unit,
  snapshot and UI tests all count); the
  log names each untested function. Keep
  decisions out of views: put them in
  `Models/` or `Support/` and unit test
  them. Pass in outside pieces (store,
  clock, notifications) so tests can fake
  them. For an Apple class tests can't
  fake (e.g. `CKContainer`), declare a
  protocol with only the methods used,
  conform the class in an empty extension
  (`extension CKContainer: Cloud {}`), and
  pass fakes in tests. An Apple object
  tests can't make (e.g. a CloudKit
  event): read its fields by key-value
  coding, so a test can post an
  `NSObject` with the same `@objc`
  properties. Every button and branch in
  a view needs a UI test or snapshot that
  reaches it; code nothing can reach gets
  deleted. A view using Swift's automatic
  initializer shows its private property
  defaults as untested; give it an
  explicit `init`.
- UI tests launch the app with `App.start`,
  which passes `-uiTesting`; the app then
  turns off UIKit animations, so a long-press
  never lands on a screen still sliding in
  (it turns into a tap). No retries or longer
  waits in UI tests: CI's free runners (3
  cores, no GPU) stall now and then, so a
  retry is allowed only when tied to a
  detected stall sign, never blind (the
  template's `menuItem` is one). When CI runs
  a test session once more is the template's
  rule, at the release pinned
  (`launch-stall.py` and its `AGENTS.md`):
  only on a detected stall sign, never blind,
  with a warning and a summary line. Any
  other failure stands, a failed screen jump
  included. App Store posters are drawn with
  Core Graphics (`Poster`, in the `Screens`
  package), with no retry: SwiftUI's
  `ImageRenderer` now and then stalled on the
  GPU-less runners and drew them all black.
- Don't end a UI test, or a step of
  one, with `app.terminate()`: the next
  `App.start` closes the app anyway, and
  an explicit terminate now and then hung
  on CI for a minute, then failed the
  run ("Failed to terminate", pid 0).
- What slows CI (measured in an app made
  from this template, gastly92/novarena
  PR #33): on the 3-core runners the iOS
  simulator keeps the load at 300-600 for
  the whole test run (widgets,
  wallpapers, accounts, Health,
  shortcuts), so each app launch takes
  10-15 s. Moving that work around
  (building in each shard, booting during
  the build), pausing iOS services, or
  caching a booted simulator didn't help.
  Launching less did, so UI tests show
  screens within one launch: with
  `-screenJumps`, `ScreenHost`'s
  `screenJumps` shows a hidden toggle
  opening a button for each screen, which
  resets the store, settings, token,
  feed file and the widget's refresh
  button for it (`AppLaunch.jump`, as a
  launch on it would) and builds it
  afresh. A test opens a screen with
  `App.show(screen)`: the first launches,
  the rest jump within that app,
  launching again (logged) only if a jump
  fails, e.g. a sheet left open.
  `LocalizationCheck` checks every screen
  in one launch the same way and fails a
  screen whose jump fails; only the store
  error, which needs a store that failed
  at launch, gets its own. A test of the
  jump itself uses `app.jump(to:)`, which
  fails instead of launching the app
  (`JumpTests`). Tests that need launch
  arguments use `App.start`. When a
  screen depends on something new (a
  setting, a file), reset it in
  `AppLaunch.jump` or its `reset` too.
- The jumps (`screenJumps`, for the app),
  `ScreenJumping` and
  `LocalizationCheck` (for UI tests) and
  `Poster` (for unit tests) are
  the template's `Screens` package,
  which `project.yml` lists from `.ci`
  (the template's `.github` at the
  release this repo pins), so a release
  bump brings its fixes; never edit it
  in `.ci`. The app keeps what's its
  own: `ScreenID` (`Sendable`, and
  `Jumpable` in `ScreenState.swift`),
  what a jump resets and the check's
  allow-lists.
- In `@MainActor` tests, wait with
  `await fulfillment(of:)`, never
  `wait(for:)`: it blocks the main actor,
  so work that needs it never runs. Keep
  a `ModelContainer` alive as long as any
  context from it: a context whose
  container was freed crashes.
- Read many elements in one accessibility
  snapshot (`app.snapshot()`), not
  element by element: hundreds of separate
  queries a screen timed out when a runner
  stalled.
- Snapshot tests take a picture of every
  `ScreenID` with `Looks.check` in light,
  dark and large text (on a screen three
  phones tall, so long screens show in
  full), on a fixed day (`\.now`; views
  read "today" from it, not `Date()`).
  `main` has no light one: its tab bar's
  glass failed runs at random there
  (`docs/STATUS.md`, "Decided").
  Images live in
  `LessMoneyTests/__Snapshots__/`.
  How images are recorded and compared is the
  template's, at the release pinned (its
  `AGENTS.md`, "Building", with
  `docs/SNAPSHOT-APP.md` and
  `docs/IOS-UPDATES.md`): missing images, the
  `record-snapshots` label, the `Snapshots`
  hold, the iOS saved in
  `__Snapshots__/iOS.txt` and the precision.
  What to do here: CI commits missing images
  to the PR branch, so fetch before pushing
  again, and look at them in that commit, as
  a new image was only compared with itself.
  After an intended visual change, add the
  `record-snapshots` label first, then push,
  and don't delete images in that push; the
  label comes off after one recording, so a
  later visual change needs it again. A
  failed comparison uploads `snapshot-diffs`.
  A run GitHub holds behind "Approve and run"
  is the owner's to approve: inspect it,
  never approve it yourself. Re-record after
  Xcode, iOS or snapshot library updates.
  Nothing animated on a snapshot screen (a
  `ProgressView` spinner draws a different
  frame each run): use a still image. Don't
  loosen `precision: 0.9999`: at 0.99 a
  changed date format passed.
  Tests run in US English and UTC whatever
  the simulator's settings (`project.yml`
  scheme, `App.start`).
- Test-only Swift packages are declared in
  `Packages/TestSupport/Package.swift`
  (pinned with `exact:`), which tests
  `import TestSupport` to get. Dependabot
  opens weekly PRs for them, and daily
  ones for the GitHub Actions and the
  template's release,
  and weekly ones for the backend's
  Python packages:
  check CI and summarize what changed
  (release notes); the user merges. If
  snapshots change, re-record them before
  merging.
- CI's `actionlint` and `ShellCheck` checks
  (steps of the template's `Quick checks`
  job) run actionlint on `.github/workflows/`
  and ShellCheck on every `*.sh`. The session
  start hook installs both, at the versions
  the template pins, so run them before
  pushing workflow or script changes. Without
  that hook, run `bash .github/setup-ci.sh`
  and add `~/.cache/app-venv/bin` to `PATH`.
- `.github/scripts` is not this repo's: it is
  an ignored link into `.ci` (the template's
  `.github` at the release pinned), which
  `.github/setup-ci.sh` makes and
  `.gitignore` lists. Git tracks nothing in
  it, so a file added or edited there never
  reaches a commit or CI; locally it may
  linger and skew later checks, or be lost
  when `.ci` is made again, so put nothing
  there. This app's own scripts live in
  tracked paths outside it (the backend's are
  in `backend/`), and workflows and docs name
  them there. A fix to a shared script is
  made in `Gastly92/ios-template` and arrives
  with a release.
- Periphery (CI step after the build)
  fails on unused code. Delete it rather
  than ignore it; no `periphery:ignore`
  comments. For a real false positive,
  restructure the code or ask the user.
- Saved data (SwiftData) must never be
  lost. The models are in
  `Models/Schema.swift` (`SchemaV5`, used
  through the aliases `Account`, `Entry`
  and `Bank`; earlier versions are in
  `OlderSchemas.swift` and
  `SchemaV4.swift`, never edited:
  `SchemaV1` is the sample
  item TestFlight 0.0.1 stored), frozen
  from the first App Store release on:
  never edit a released schema. Until
  then no schema version is added
  (`docs/STATUS.md`, "Decided"): a stored
  model changes in `SchemaV5` in place,
  and the maintainer deletes and
  reinstalls the app, which loses what
  only the phone holds (Count as choices,
  nicknames); say so in the PR (0.12.0
  added `nickname`). From 1.0.0 on, to
  change a stored model, follow the
  steps in that file: a
  new schema version, a migration stage,
  and a test that the previous version's
  data opens (`StoreTests`). `AppStore`
  opens the store (in memory for UI and
  snapshot tests); if it can't,
  `StoreErrorView` shows instead.
- Seed data (`SeedData`) fills the
  screens that need it in UI tests,
  snapshots and App Store screenshots
  (`ScreenID.sample`, or launching with
  `-seedData`): replies shaped like the
  backend's `/api/sync`, with Plaid
  Sandbox's names, stored through
  `Syncing` as a refresh would. Names
  banks send aren't translated, so their
  `Text` gets `.testID("bankText")`,
  which `LocalizationTests` lets through.
  The app itself has no sample data: with
  no bank, the overview opens the Bank
  screen. Sample data 0.5.0 saved goes
  only with a reinstall.
- The Xcode project is generated from
  `project.yml` by XcodeGen. Never add a
  `.xcodeproj`; put new source files under
  `LessMoney/` (picked up automatically) and
  build settings in `project.yml`.
  Info.plist is generated from
  `INFOPLIST_KEY_*` settings there. Add
  permission strings the same way.
- After pushing, check CI with the GitHub
  MCP tools (`actions_list`,
  `get_job_logs`) and fix failures before
  calling the work done. Re-read Swift
  changes carefully first, since each CI
  round trip takes a few minutes.

## Shipping to the phone (TestFlight)
- `.github/workflows/testflight.yml`
  (manual, `workflow_dispatch`) archives,
  cloud-signs with an App Store Connect
  API key, uploads to TestFlight, and tags
  the commit (e.g. `v0.4.6-build12`).
- One-time setup (bundle ID, App Store
  Connect app, an API key, and the repo
  secrets `APPLE_TEAM_ID`,
  `ASC_ISSUER_ID`, `ASC_KEY_ID` and
  `ASC_KEY_P8`): the steps are in
  `docs/NEW-APP.md`; walk the user through
  them. Never print, log, or ask for the
  secrets.
- Walking the user through any setup (this
  guide, the snapshot app, iCloud): in the
  chat, one step at a time, waiting for
  each, never only in a PR description.
  Ask for a one-time setting before the
  step that would trip over it. Give each
  page's direct link; ask the user to
  copy a value only in the step that
  pastes it; put every name or value to
  copy in its own code block (a table
  cell can't be copied alone).
- When asked to ship or test on the
  phone, trigger it with
  `actions_run_trigger` (`run_workflow`,
  `workflow_id: testflight.yml`,
  `ref: main`). Verify the log shows
  "Upload succeeded". The build shows in
  TestFlight about 5–15 min later.
- Version scheme (`MARKETING_VERSION` in
  `project.yml`; Apple allows only three
  numbers): a new app starts at 0.0.1.
  Before 1.0, `0.<step>.0` when a planned
  step lands, patch for fixes between
  steps, bumped in the same PR. Never
  upload 1.0.0 early: App Store Connect
  won't take a lower version after it.
  1.0.0 is the first App Store release;
  after that, patch for bug fixes, minor
  for new features. Build number =
  workflow run number (automatic).
- iOS 17+, iPhone only, portrait.
  `ITSAppUsesNonExemptEncryption` is NO;
  keep it that way unless adding real
  encryption.
- Capabilities that need entitlements
  (HealthKit, push, iCloud, App Groups)
  need extra signing setup: a
  `.entitlements` file via `project.yml`,
  the capability enabled on the App ID,
  and the file named in `testflight.yml`
  (`entitlements:`): it archives with
  `CODE_SIGNING_ALLOWED=NO`, so the
  shared workflow signs them in and checks
  the signed app has each
  (`entitlements.sh`). Run it with
  `upload` off to check without
  uploading. iCloud sync
  step by step, with what was learned
  building it: `docs/ICLOUD.md`.
- Keep the privacy manifest
  (`LessMoney/PrivacyInfo.xcprivacy`) and
  the privacy page (`site/privacy.html`)
  true to what the app does: update both
  when adding tracking, collected data, or
  APIs Apple requires a reason for (e.g.
  `UserDefaults` / `@AppStorage`: reason
  `CA92.1`). `PrivacyInfoTests` checks the
  manifest.
- Claims about the app are accurate and
  scoped, wherever they appear: the App Store
  listing and its privacy answers, posters
  and captions, `site/`, the README and
  in-app copy. Say what the app itself does,
  not what happens to the user's data
  everywhere. Before writing "nothing leaves
  the phone", "offline", "no data collected"
  or the like, account for each way out: what
  the user shares or saves on purpose (the
  Share Sheet, Files, Photos), what the
  system syncs or backs up (iCloud, CloudKit,
  device backups, App Groups and the
  Keychain), and every outside service the
  app or its backend talks to (an API, a
  sign-in, a bank or AI provider). Name the
  exception or narrow the claim, and keep the
  listing, the privacy manifest and the
  privacy page saying the same thing. A claim
  no test or code path backs is rewritten or
  dropped. For this app: balances and
  transactions come from the backend and
  Plaid, the token is in the Keychain and the
  widget's feed in the App Group, so never
  say the data stays on the phone or that the
  app works offline; say what is stored where
  (`docs/BACKEND.md`).
- `site/` holds the App Store support and
  privacy pages; `pages.yml` publishes
  them to GitHub Pages (calling
  `app-pages.yml`) on each push to
  `main` that changes them, at
  `https://<owner>.github.io/<repo>/` and
  `.../privacy.html` (the URLs App Store
  Connect asks for). Keep the support page
  true to the app's features.
- App Store screenshots: `AppStoreTests`
  draws them with `AppStoreShots` from the
  same screens as the snapshots, framed
  and captioned by `Poster` (the
  `Screens` package's `Posters` product,
  so a release bump brings its fixes; the
  app keeps its shots, captions and
  colors), at the sizes App Store
  Connect takes; the images to upload are
  in
  `LessMoneyTests/__Snapshots__/AppStoreTests/`.
  Update the shots and captions when a
  pictured screen or a listed feature
  changes.
- The app icon comes from
  `.github/scripts/app-icon.sh <mark>
  <color> <color>` (a letter or two on a
  gradient, in light, dark and tinted),
  and the product page header from
  `.github/scripts/app-header.sh`. Both
  run in the cloud session (ImageMagick).
  Use the same colors in `AppStoreTests`.
