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
  and open follow-ups:
  `docs/STATUS.md` (read it first, keep
  it current). So far: the
  overview (balances by kind, totals per
  currency, recent activity), the
  Transactions screen (every one, by
  name, account, period or dates, and
  amount; `Ledger`), the Home
  Screen widget, and Plaid Sandbox banks
  synced from the backend (the
  Bank screen; `Refresher`, `Syncing`,
  token in the Keychain via `Tokens`;
  `docs/BACKEND.md`, "The app").
- The widget (`LessMoneyWidget`, the
  template's `docs/WIDGETS.md`) reads a
  narrow feed (`WidgetFeed`: the newest
  sixteen transactions; the medium
  widget shows three, the large one as
  many as fit)
  that the app saves
  in the App Group
  `group.com.gastly92.lessmoney`
  (`FeedSync`, `FeedWriter`) on launch
  and after each change, then reloads
  the widget. It shows nothing until
  turned on in the overview's Widget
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
  `SyncResult.doneKey`). Through the
  day iOS wakes the app in the
  background to run the same refresh
  (`Wake`, a `BGAppRefreshTask` named in
  `LessMoney/Info.plist`): asked for
  each time the app opens or leaves and
  at each wake, at least two hours on,
  only with the widget on and a token
  saved. When iOS says time is up the
  refresh stops with the wake's task
  (`timed`), recording no result. The
  widget also fetches by itself when
  iOS reloads it, app running or not
  (`FeedFetch`, 0.7.5): the newest rows
  from `POST /api/recent` into its own
  file (`Fetched`), shown when newer
  than the app's feed and fetched under
  the same settings and saved token
  (`WidgetFeed.shown`, `fits`; the app
  drops them on such a change), at one
  pace with the wakes, with the token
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
- `.github/workflows/ios-build.yml` runs
  on every PR and push to `main` (macOS
  runners: GitHub's `xcode-27` image, as
  App Store Connect refuses builds from
  an older SDK from April 2027; for the
  next Xcode, change every `runs-on` in
  `app-ci.yml` and `app-upload.yml`,
  list
  the label in
  `.github/actionlint.yaml` if actionlint
  doesn't know it, and re-record the
  snapshots). It generates the project and
  builds the tests once. By default,
  `Build & Test` runs Release, boots one
  simulator, runs each shard in turn and
  merges the results locally for coverage.
  A retry repeats the whole job.
  To use separate Macs, set
  `parallel: true` under `with` in both
  `ios-build.yml` and `record-snapshots.yml`.
  Release and the test build run in
  parallel, each shard gets its own Mac
  and Coverage merges their artifacts.
  In both modes, `run-tests.sh` runs
  `main`, `localization` for
  `LocalizationTests` alone, and `ui` for
  the classes in `ui-tests`, if any.
  A push to `main` with the same files as
  a passing PR skips tests, Release and
  coverage if those checks ran in the PR.
  It still warms the build cache and
  checks for newer iOS. A docs-only
  PR skips those jobs, so they still run
  on `main` after it. The CI summary
  shows how long building and each shard
  took. Docs-only
  PRs (`*.md`, `docs/`, `site/`) skip the
  macOS jobs. `CI Gate` is the single
  pass/fail check for a PR; the repo's
  `main` ruleset requires it and
  `Snapshots` (a recording's hold, see
  below; `docs/NEW-APP.md`), so keep
  both names.
  `ios-build.yml` runs the shared jobs by
  calling `app-ci.yml` (as job `Checks`,
  e.g. `Checks / Build & Test`)
  and
  keeps `CI Gate` itself (`gate.sh`),
  which needs every job: an app adds its
  own jobs there and lists them in the
  gate's `needs`.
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
  job fails if a screen in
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
  - CI's `String catalog` job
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
  SwiftLint job runs the same script, in
  Docker with the version pinned in
  `.github/swiftlint/Dockerfile` (the
  session start hook prepares it).
- Lines max 45 chars, so a diff line fits
  a phone in portrait without wrapping.
  This covers docs, YAML and scripts too:
  CI's `Line length` job runs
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
- UI tests launch the app with
  `App.start`, which passes `-uiTesting`;
  the app then turns off UIKit animations,
  so a long-press never lands on a screen
  still sliding in (it turns into a tap).
  No retries or longer waits in UI tests:
  CI's free runners (3 cores, no GPU)
  stall now and then, so a retry is
  allowed only when tied to a detected
  stall sign, never blind (the template's
  `menuItem` is one).
  `run-tests.sh` runs a shard once more
  only when the UI test runner failed to
  start and no UI test ran, the app never
  launched ("does not have a process ID")
  before any UI test passed and nothing
  else failed (`launch-stall.py`), or the
  simulator dropped out before any test
  ran; it adds a warning and a summary
  line. `AppStoreShots` draws a poster
  again only when it comes out all black
  (the renderer stalled on the GPU-less
  runner; a real poster never is), up to
  twice, logging "Poster came out black",
  and fails if it's black every time,
  deleting the image (so CI never saves
  one, new or recorded).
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
  jump itself uses `App.jump`, which
  fails if the app was launched instead
  (`JumpTests`). Tests that need launch
  arguments use `App.start`. When a
  screen depends on something new (a
  setting, a file), reset it in
  `AppLaunch.jump` or its `reset` too.
- The jumps (`screenJumps`, for the app)
  and `ScreenJumping` and
  `LocalizationCheck` (for UI tests) are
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
  Images live in
  `LessMoneyTests/__Snapshots__/`. CI records
  missing ones and commits them to the PR
  branch (pull before pushing again),
  pushing with the snapshot app's token so
  CI runs on the new commit
  (`docs/SNAPSHOT-APP.md`). Without the
  app's secrets (e.g. Dependabot PRs) it
  pushes with CI's own token and starts
  the run itself; GitHub then also holds a
  duplicate behind "Approve and run"
  (`action_required` in `actions_list`),
  which needs no approval. Look at the
  images, then push the next real change.
  Deleting images re-records them too.
  After an intended visual change, add
  the `record-snapshots` label to the PR
  to record all of them again; a failed
  comparison uploads `snapshot-diffs`.
  The label starts
  `record-snapshots.yml`, which runs
  `app-ci.yml` with `record` and `hold`
  (the build, the quick checks and the
  `main` shard without UI tests: the
  app's unit and snapshot tests; no
  Release build or Coverage). The `iOS`
  workflow skips labels: a PR shows
  only a workflow's newest run, so a
  label's run hid the push's
  `CI Gate`. Other labels (`lgtm:*`) just
  skip the jobs there. Don't delete
  images in the push the label follows:
  both runs would commit them. Recording
  all fails each snapshot test by design;
  `run-tests.sh` passes the run only when
  nothing else failed. A recording saves
  images only onto the commit it tested;
  a push while the label is on records
  that commit afresh. The label comes off
  when a recording finishes (images
  changed or not) and stays on if it
  fails, so the merge stays held. The
  hold is the PR commit's `Snapshots`
  status (`snapshot-status.sh`): pending
  while the label is on, success once
  it's off. `snapshot-status.yml` sets it
  on every push and on the label's
  events, by calling the template's
  `app-status.yml` pinned to a release
  (as job `Status`), so a fix to it
  comes with the bump PR (on
  `pull_request`: GitHub blocks
  `pull_request_target` on public repos
  by default. A fork's PR gets a
  read-only token, which can't set the
  status: there the caller's `pass` job
  passes a check named `Snapshots`
  instead, which the ruleset takes as it
  takes the status, so a fork's PR
  merges without a bypass; recording
  from a fork isn't supported),
  and the `Release the
  merge` job when a recording ends.
  Pending, not failed, so no run fails
  and GitHub sends no "Run failed" email;
  `CI Gate` doesn't read labels. A push
  with CI's own token starts no run, so
  `save-snapshots.sh` starts CI and sets
  that commit's status itself. Each
  writer reads the labels again after
  writing, so an older read landing last
  can't release a recording. Removing
  the label by hand cancels a recording
  and releases the merge. Job names
  hold no `${{ }}`: GitHub leaves a
  skipped job's name raw, and appends
  matrix values itself.
  `precision: 0.9999` lets only 0.01% of
  pixels differ (~130 on a phone image):
  runners now and then draw up to ~36 a
  shade off, so 1 and 0.99999 were
  flaky. Don't loosen it further: at
  0.99 a changed date format passed.
  Re-record after Xcode, iOS or snapshot
  library updates. Nothing animated on a
  snapshot screen: a `ProgressView`
  spinner draws a different frame each
  run, so use a still image there.
  CI tests on iPhone 17 with the iOS the
  images were drawn on, saved in
  `__Snapshots__/iOS.txt` (`run-tests.sh`
  logs which), so every run matches even
  while GitHub rolls out a new runner
  image. `record-snapshots` draws on the
  newest iOS and saves it; so does the
  first run without the file (a new app).
  A newer iOS on the runner only warns on
  the PR: move to it by adding
  `record-snapshots`. If the saved iOS is
  gone, the snapshot tests fail and say
  to record again (iOS draws system
  controls, e.g. the date picker's
  format). On `main`, a newer iOS opens a
  PR moving to it, assigned to the owner
  (`docs/IOS-UPDATES.md`). Tests run in
  US English and UTC whatever the
  simulator's settings (`project.yml`
  scheme, `App.start`).
- Test-only Swift packages are declared in
  `Packages/TestSupport/Package.swift`
  (pinned with `exact:`), which tests
  `import TestSupport` to get. Dependabot
  opens weekly PRs for them, and for the
  GitHub Actions, SwiftLint and the
  workflow checkers' versions:
  check CI and summarize what changed
  (release notes); the user merges. If
  snapshots change, re-record them before
  merging.
- CI's `Workflows & scripts` job runs
  actionlint on `.github/workflows/` and
  ShellCheck on every `*.sh`. The session
  start hook installs both (versions in
  `.github/checkers/requirements.txt`,
  which Dependabot bumps), so run them
  before pushing workflow or script
  changes. Without that hook, run
  `bash .github/setup-ci.sh` and
  add `~/.cache/app-venv/bin` to `PATH`.
  Runner labels actionlint
  doesn't know yet go in
  `.github/actionlint.yaml`;
  `runner-labels.sh` fails once it knows
  one, so the entry gets dropped.
- Periphery (CI step after the build)
  fails on unused code. Delete it rather
  than ignore it; no `periphery:ignore`
  comments. For a real false positive,
  restructure the code or ask the user.
- Saved data (SwiftData) must never be
  lost. The models are in
  `Models/Schema.swift` (`SchemaV3`, used
  through the aliases `Account`, `Entry`
  and `Bank`; `SchemaV1` is the sample
  item TestFlight 0.0.1 stored), frozen
  from the first App Store release on:
  never edit a released schema. Until
  then a TestFlight schema may change in
  place only when the maintainer agrees
  to delete and reinstall the app (0.5.1
  added `isClosed` to `SchemaV3`). To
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
  and captioned, at the sizes App Store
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
