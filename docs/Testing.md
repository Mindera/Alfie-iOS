# Testing

This standard covers every target in `Alfie.xctestplan` and `AlfieIntegration.xctestplan`.
`AlfieUITests` (XCUITest, in `AlfieUI.xctestplan`) and the standalone generator packages
`Tools/DesignTokenGen` and `Tools/SeedAnchorGen` (Swift Testing, run by their `generate-*.sh`
script, never by `verify.sh`) keep their own conventions.

The `tdd` skill drives the red-green loop; where its guidance on how a test is written differs from this
file, this file wins.

## Rules

Every rule here binds both writing a test and reviewing one. A review is not done until each has been
checked against the diff.

### ✅ ALWAYS

- Write the failing test before the bugfix — it is the proof the bug existed.
- Name the test as a claim about behaviour, in lower_snake segments:
  `test_<trigger>_<condition>_<expectation>`, as in
  `test_state_is_generic_error_when_webview_reports_failure`. Where the test guards against a
  specific wrong outcome, name that outcome:
  `test_non_finite_totals_map_to_no_total_rather_than_zero`. A name that will not stay
  short means the test covers too much. Two small groups of legacy names predate this — `testExample`
  with no prefix, and `test_` on a single camelCase sentence — and are to be renamed, not copied.
- Structure every test **arrange → act → assert**, the three phases separated by blank lines. One
  **act** per test: a single call on the SUT, then assertions about its outcome. Several assertions
  after one act is right, not a smell.
- Build a fresh SUT in `setUpWithError()`, or in a `makeSUT(...)` helper where configurations differ,
  and nil every stored `var` in `tearDownWithError()`. Each test passes alone and in any order. An
  immutable `let` collaborator needs no teardown — XCTest builds a fresh test instance per test.
- Reach every collaborator through a **seam**, never a singleton or a type the SUT constructs itself.
  In a feature ViewModel test that seam is the feature's `DependencyContainer`, built from the
  `Mock<Service>` types — construct the container rather than bypassing it. An `AppFeature` ViewModel
  wires the app graph, so its seam is a `MockServiceProvider`. A `Core` service test has
  no container: inject the protocol collaborators straight into the initialiser, as
  `ProductListingServiceTests` does. One exception: a ViewModel test of failure mapping, or of PDP
  Retry, may build the real services over a `MockBFFClientService`, so a BFF error is traced end to
  end to what the screen shows, as `ProductListingBlockingErrorTests` and `ProductDetailsRetryTests`
  do (#173).
- Stub a mock by assigning its `on<Method>Called` closure, and **spy** by capturing the arguments
  inside that same closure (navigation into a `capturedRoutes` array).
- Leave the unset closure of a value-returning mock throwing — `guard let x = try onFooCalled?(…) else
  { throw … }`. A silent success lets a test assert an empty result while the mock was never configured
  at all. Return the empty value only where empty is itself a real answer, such as `categoryPriceRange`
  giving `nil`: a category with no price range is legitimate.
- Build domain values with `.fixture(...)`, naming only the field the test is about.
- Assert `ViewState` / `PaginatedViewState` transitions with the `XCTAssertEmitsValue*` helpers and
  the named timeout constants in `TestUtils`.
- **Gate** concurrent behaviour: an `actor` that suspends the first call until the test releases it,
  driven with `async let` plus `fulfillment(of:)`. The file-scoped `FetchGate` at the foot of
  `ProductListingViewModelTests.swift` is the reference implementation.
- Give anything ambient — `Date`, `UUID`, schedulers, `Locale`, `TimeZone` — the same seam: a
  parameter defaulting to the real thing, so a test passes a fixed value. `CurrencyFormatter` is the
  reference: it takes `locale:`, so its tests pin `en_GB` and `de_DE` rather than inheriting whatever
  the simulator is set to.
- In a SwiftUI view the ambient seam is an environment value defaulting to the real thing. `RemoteImage`
  loads through `\.imagePipeline` (default `ImagePipeline.shared`); a snapshot test serves its images
  with `.remoteImageFixtures([URL: UIImage])` from `Mocks`, applied to the SUT, never by seeding the
  shared cache. An unfixtured URL never touches the network; its failure lands asynchronously, so the
  snapshot shows the placeholder. The PDP several-photos and `ZoomableCarouselSnapshotTests`
  snapshots are the reference (#225).
- Compare `Double` and `Float` with `XCTAssertEqual(_:_:accuracy:)`, at the tightest tolerance the
  maths genuinely needs — see §Tolerances.
- Forward `file: StaticString = #filePath, line: UInt = #line` through a new assertion helper, so a
  failure lands on the test rather than on the helper. `trackForMemoryLeak` does this; the
  `XCTAssertEmitsValue*` family does **not**, so its failures report against `XCTestCase+Combine.swift`
  and you read the call site from the stack trace. Adding the two parameters there is a wanted fix,
  and source-compatible across all 140 call sites.
- Cover every state the screen can reach: loading, success, empty, error.
- Write the expected value as a literal. Deriving it from the code under test yields a test that
  passes while both sides share the same bug.

### ❌ NEVER

| Never | Instead |
|---|---|
| Branch in the assert phase — an `if` wrapping an assertion reports green on the run where the branch never fires | Split into separate tests, or drive a table of cases with a per-row failure message. Branching *inside a mock closure* to route on its argument is the stub doing its job, not logic in the test |
| `Task.sleep`, `Thread.sleep` or `asyncAfter` to wait for async work | `await` the call, use the `TestUtils` publisher helpers, or gate it |
| `await scheduler.advance(...)` on a `TestScheduler` — the async overload hops through background-priority tasks 20 times per step, which a busy CI runner starves for seconds | Call the synchronous `advance` from a non-`async` helper, then await the work with `fulfillment(of:)` or a gate |
| Test a `private` method, or widen access to reach one | Assert the public behaviour that calls it |
| Touch the network, disk, real `UserDefaults` or the real BFF in a unit test | Use a mock — `MockUserDefaults` for defaults; real-BFF coverage belongs in `BFFIntegrationTests`. `ProductListingStyleProviderTests` still drives a real suite and tears it down: debt, not precedent. One exception: a test whose subject is a checked-in file may read that file through `#filePath`, as `ResponseLogRedactionCoverageTests` and `HostedSignInAssociatedDomainTests` do |
| `zip` two collections to pair test inputs | Pair them in one array of tuples — `zip` truncates to the shorter side and drops cases silently |
| Comment out, delete or placeholder (`XCTAssertTrue(true)`) a failing test | Fix it, or `XCTSkip("reason")` with a linked issue |
| Chase a coverage number | Cover the behaviours that would hurt if they broke |
| Set an `accuracy:` looser than the maths needs, or widen one so a failing test goes quiet | Use the tightest value that passes, and name the constant when it budgets something physical. A loose tolerance **blocks the review** — see §Tolerances |
| Loosen snapshot `precision` to absorb a diff | Re-record the reference (`docs/SnapshotTesting.md`) |
| Assert screen *content* through a snapshot | Snapshot the layout; unit-test the content |
| Leave a test target out of its test plan | Add it — an absent target is skipped silently and still reports green. Unit targets belong to `Alfie.xctestplan`; `BFFIntegrationTests` is the sole integration target and belongs to `AlfieIntegration.xctestplan` alone; `AlfieUITests` runs from `AlfieUI.xctestplan`, which selects `AlfieUITestsLaunchTests`, `BagFailedReReadJourneyTests`, `BrowseJourneyTests`, `WishlistJourneyTests`, `AddToBagJourneyTests`, `SearchJourneyTests` and `SignInJourneyTests` (`testLaunchPerformance` stays out, run it locally from Xcode) |

### Tolerances

An `accuracy:` is a budget for floating-point error and nothing else. Anything wider silently absorbs
the regression the assertion exists to catch, so **a tolerance looser than the maths needs fails
review** — treat it as a defect in the diff, not a style preference. Two shapes:

- **Computed arithmetic** — `0.001` or tighter. The expected value is exact, so the budget covers
  representation error alone.
- **Measured SwiftUI layout** — the pixel grid, named in a constant so the number is traceable.
  Resolved sizes snap to the grid, so a height lands up to half a pixel off the arithmetic: at
  `displayScale` 3, `300 / 0.77` resolves to 389.667, not 389.610. That makes the budget 1/6pt, so
  `0.2` covers it with headroom.

Read any bare literal above `0.001` as unexamined until someone shows the maths behind it.

**Not precedent.** `SnapCarouselHeightTests` used to be the known offender here — nine layout
assertions at `accuracy: 1` and five colour-channel assertions at `accuracy: 0.1`. It went with the
`SnapCarousel` when the PDP gallery moved to a native `TabView`, so the debt is gone rather than
swept. Should a loose budget turn up elsewhere, treat it the same way: measure it, don't copy it.

### Framework

`XCTest` is the house framework; every test in either plan is written against it. Swift Testing
(`@Test` / `#expect`) is **not** adopted there, and introducing it is a funded migration rather than a
per-PR choice. Three things block it:

1. The assertion helpers — `XCTAssertEmitsValue*` (140 call sites) and `trackForMemoryLeak` — are
   `XCTestCase` extensions, so a `@Test` function cannot reach them. Porting
   `XCTestCase+Combine.swift` and `XCTestCase+MemoryLeak.swift` is the first move in any migration.
   The rest of `TestUtils` extends `TimeInterval`, `View` and `Snapshotting`, and carries over as is.
2. `XCTAssertEqual(_:_:accuracy:)` has no Swift Testing equivalent, and the carousel-geometry and
   typography tests depend on it throughout.
3. The package builds in Swift 5 language mode with no strict-concurrency opt-in. Swift Testing runs
   tests on arbitrary tasks, so the data-race warnings would all land at once.

UI and performance tests stay on XCTest whatever happens: Apple does not support `XCUIApplication`
or `XCTMetric` under Swift Testing.

## Settled

General iOS testing advice argues against each of these, and each is a deliberate choice here.
Treat them as correct, in review and when writing.

| Choice | Why it stands |
|---|---|
| Feature and service mocks are hand-written, never generated | They double as `#Preview` fixtures, so they live in a production target. A generator would add a third codegen step and make them un-hand-tunable, losing the throwing unset closure. Spying inside the closure already gives call counts. |
| Table-driven `for` loops over cases | XCTest has no parameterized tests; the loop is the workaround. |
| `do { … XCTFail() } catch is SomeError {}` on error paths | The typed `catch` expresses what `XCTAssertThrowsError`'s `Error`-typed closure cannot. The typed form is the house idiom. |
| No `// Given` / `// When` / `// Then` labels | Blank lines separate the three phases already. Comments are spent on *why* a behaviour matters, citing the issue the behaviour comes from (`(#170)`). Older citations such as `(AC 5)` or `(Q36)` index specs retired in ADR-0005. |
| No CI test retries | Retries suit unreliable external services; CI runs the unit plan on mocks and the integration and UI plans on the Mock BFF's fixed seed, so a flake in any of them is a real bug. |
| Test code is held to this document, not to SwiftLint | `Alfie/.swiftlint.yml` excludes `AlfieKit/Tests` and `AlfieKit/Sources/Mocks`, so no lint runs on either. Review test code against the rules above — naming, seams, the state matrix — and leave formatting alone. Lifting the exclusion is a repo-wide call, not a per-PR one. |


## Test Structure

- **Location**: `Alfie/AlfieKit/Tests/` — one test target per module, named `<Module>Tests`
  (`ls Alfie/AlfieKit/Tests/` for the current set), plus the app-level `Alfie/AlfieTests`.
  `BFFIntegrationTests` is the odd one out: it runs against the Mock BFF, not mocks, in CI's
  `tests` job (§CI) and locally only when `verify.sh` runs without `--only-unit`. It pins only
  to `SeedAnchors` (the `TestSeed` module), the Mock BFF's seed anchors; "the first item" only where
  the assertion holds for any item. `SeedAnchors` is generated: when the BFF adds an anchor a test
  needs, pull `Alfie-BFF` and run `./Alfie/scripts/generate-seed-anchors.sh`, then commit the diff.
  `verify.sh` fails before the Mock BFF boots when the committed file no longer matches the BFF
  checkout's anchors. The run's API key reaches the tests as `ALFIE_BFF_API_KEY`
  (`IntegrationTestCase.apiKey`); a test that signs a Customer in skips without it. What each anchor promises is in the BFF's `docs/mock-platform.md` §Seed
  anchors.
- **UI test plan** (`AlfieUI.xctestplan`): `run-integration-tests.sh` turns AutoFill Passwords off on
  its simulator (`disable_password_autofill`, `Alfie/scripts/simulator.sh`) and never turns it back
  on. `SignInJourneyTests` relies on it: on a simulator the script never prepared, iOS shows its
  "Save Password?" sheet over Sign Out and the test fails there. Run the script once on that
  simulator before running the journey from Xcode.

## CI

The `Alfie CI/CD` workflow runs one test job, `tests`, on every PR, in the merge queue and on manual
dispatch. `tests` is a required status check on `main`, so the merge queue is the test gate: a push
to `main` starts no test job.

| Event | Jobs |
|---|---|
| `pull_request`, `merge_group`, `workflow_dispatch` | `tests` |
| `push` to `main` | `release`, `build-cache` (independent of each other) |

When a PR or a merge group changes only docs (`*.md`, `docs/**`; decided by `ci-docs-only.sh` in
the ubuntu `changes` job), `tests` is skipped, which satisfies the required check without waiting
for a macOS runner. `tests` runs whenever `changes` does not answer "docs only", a failed `changes`
included. Keep the job id `tests`: the ruleset names it.

`release` ships each push to `main` to TestFlight without waiting for a test job. Releases run one
at a time (two would race on the build-number tag), and one in progress is never cancelled; a push
that arrives while another release is already waiting replaces the waiting one, whose commits ship
with it.

`build-cache` runs `build-for-testing` on each push to `main` and saves the DerivedData and Swift
package caches, keyed per commit. It is the only job that saves them; `tests` restores the newest
entry built from the same project, package and test plan files, else the newest of any (a build
that fails on a restored cache rebuilds clean once), and saves nothing. Both go through the `restore-build-cache` action, so they build with the
same flags and file dates and the cache stays reusable. Swift packages are cloned into
`build/DerivedData/SourcePackages` in every job (`release` included) and live in the package cache
only. After saving, `build-cache` deletes the older entries of those two caches on `main`
(`prune-build-caches.sh`), so they hold one build's worth of the repository's 10 GB.

`tests` runs `verify.sh`, the local "Done" check: one `build-for-testing`, then `Alfie.xctestplan`,
`AlfieIntegration.xctestplan` and `AlfieUI.xctestplan` from that build, the last two against the
Mock BFF built from `Alfie-BFF` `main`. Each stage is a group in the job log with its result line
below it, and a row with its duration in the job summary's result table. The summary also names the
runner's CPU count, memory and load, and the DerivedData cache restored. Every `⏱️` line in the log
is a phase duration (`grep '⏱️'` gives a run's timeline): an xcodebuild call's line carries the
second it started, resolved packages, began compiling and started its first test suite. CI adds
its xcodebuild flags (package flags, coverage off, DerivedData and package paths) through
`ALFIE_XCODEBUILD_ARGS`, which `restore-build-cache` exports.

`tests`:

- writes the BFF commit it tested to the job summary, which tells an iOS break from a BFF break;
- on failure or cancel (the timeout included) uploads the `test-results` artifact (every
  `/tmp/alfie_*` result bundle and log, kept 7 days);
- runs `verify.sh --only-unit` on fork and Dependabot PRs, which cannot read `Alfie-BFF`, and skips
  the BFF checkout, Node and BFF cache steps. Those PRs get no secrets, so `setup-ios` writes an
  empty Debug `GoogleService-Info.plist` in place of the git-secret one: the build only copies it,
  and tests never start Firebase;
- fails when the runner has no iPhone on the pinned iOS version, where a local run falls back to the
  newest;
- starts booting the simulator before the build (`verify.sh` does, locally too) and prints how long
  each stage then waited for it. A simulator still booting after `BOOT_TIMEOUT` (120 s) does not
  stop the unit stage, which prints the boot progress and records runner-stall evidence instead;
- uploads the `runner-stall` artifact when a passing run's test runner took over 120 s to start or
  went silent for 120 s (`runner-stall.sh`: simulator log and samples of `xcodebuild`);
- reads the private `Alfie-BFF` with the repo secret `BFF_READ_TOKEN`, a fine-grained personal
  access token with read-only Contents on that repo alone. It belongs to one person and expires:
  when the BFF checkout fails on authentication, renew it.

## Mocks and fixtures

Under `Alfie/AlfieKit/Sources/Mocks/`: `Core/Features/` for mock ViewModels, `Core/Services/` for
mock services and test seams over them (`remoteImageFixtures`), `Fixtures/` for the `.fixture(...)`
builders. BFF mocks are Apollo-generated under `Sources/BFFGraph/Mocks/` — regenerate them rather
than editing.

`Mocks` is a production `.target`, not a test target: `SharedUI` depends on it for `#Preview`s, which
puts it in nearly every module, so anything added there ships in the app binary.

## Snapshot Testing

Snapshot tests live in the module test targets and run as part of `verify.sh`. See
`docs/SnapshotTesting.md` for the device/OS pin, the precision policy, and the record loop.

## Code Coverage

Coverage is a diagnostic, never a target: read it to find a behaviour nobody exercised.

An unfiltered `verify.sh` run leaves a coverage bundle at `/tmp/alfie_test.xcresult`. Read it with:

```bash
xcrun xccov view --report --json /tmp/alfie_test.xcresult
```

Beside it, `/tmp/alfie_test.xcresult.sha` says what the bundle describes:

```
<commit sha>
snapshots=included|skipped
```

Treat the bundle as unusable unless both lines check out. The sha is the commit the run measured, so
it going stale against `HEAD` means the coverage predates your edits; note it is commit-granular, so
it cannot tell you the tree was dirty. `snapshots=skipped` means SwiftUI `body` declarations read as
uncovered because nothing executed them, which is a measurement gap rather than a missing test.

Two things the bundle does not cover. A `--filter` run writes to
`/tmp/alfie_test_filtered.xcresult` and is never stamped, because its coverage describes a subset of
the suite. And `AlfieIntegration.xctestplan` and `AlfieUI.xctestplan` collect nothing, so anything exercised
only by `BFFIntegrationTests` or `AlfieUITests` reads as 0%.

Coverage is off in CI (`-enableCodeCoverage NO` in the `tests` job's `ALFIE_XCODEBUILD_ARGS`): the
run has no consumer there, and the xcresult is uploaded only on failure.
