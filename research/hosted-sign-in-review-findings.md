# Hosted sign-in (PR #347): review findings A–O

Researched 2026-12-18 against PR #347 head `4ce83360` (issue #310, ALFMOB-616, parent
Mindera/Alfie-Home#6) and `origin/main` at `d3d01fa3`. Line numbers are from the PR head; paths are
under `Alfie/AlfieKit/` unless they start with `Alfie/`, `docs/`, `fastlane/` or `.github/`.
Alfie-BFF is read at `origin/main` `45fd881b`, Alfie-Web at `origin/main` `6f2c01e4`. Apple headers
are from Xcode 27.3 (`iPhoneSimulator27.3.sdk`). The list is in §Sources.

"Unverified" means no primary source was found; nothing below is filled from memory.

## Question

A review of #347 (Prathima's review, 2026-12-18, plus the standards, spec and smell passes) raised
the findings below. For each: what is true, what are the options, which one to take.

## Summary

| # | Finding | Recommendation | Effort |
|---|---|---|---|
| A | Cancel detection relies on `localizedFailureReason == nil` | Fix in this PR: move the mapping to a pure internal function, test three literal errors, log the failure branch. Keep the heuristic | Small: ~20 lines + 1 test file |
| B | `MockHostedSignInPage` keeps `openedURLs` | Fix in this PR: delete the array, capture in `onOpenCalled` | Trivial: 3 edits |
| C | `.presentationContextInvalid` for three cases | Leave as is. A second `open` has no reachable path today | None |
| D | Cancelling the task does not close the page | Follow-up: fold into the open #339, which already names #310 | None here; comment on #339 |
| E | Entitlements test reads disk and derives the expected value | Fix in this PR: keep the test, add it to the Testing.md exception | Trivial: 1 doc line |
| F | `code`/`state` strings; `callbackHost`/`callbackPath` pair | Leave as is | None |
| G | `customerLoginComplete` repeats `customerLoginWithPassword` | Leave as is. It is the house shape | None |
| H | Callback host hard-coded in two files | Leave as is. One site host exists; the test guards the pair | None |
| I | Hand check not done; `Closes #310` | Fix in this PR: body says `Part of #310`; #310 stays open until AC 7 | Trivial: PR body edit |
| J | `webcredentials:` goes beyond the spec | Leave the entitlement (Apple requires it). Fix the PR's wording; record it on Alfie-Web#69 and Alfie-Home#6 | Trivial: 2 issue comments |
| K | `SignInJourneyTests` is outside #310 | Leave as is (keep in this PR) | None |
| L | `?error=access_denied` shows the generic error | Leave as is. Matches the spec table; Shopify documents no such redirect for this page | None |
| M | Nothing tests the real page adapter | Leave as is beyond A. The spec puts the rest on the hand check | None |
| N | Minor standards (two acts, `"Not Now"`, doc comment, `state` not compared) | Reword the doc comment in this PR; leave the other three | Trivial: 1 line |
| O | Capability / project file / ADRs | Fix before merge: confirm both match profiles carry Associated Domains. No pbxproj change needed. No ADR applies | Small, human with Apple account access |

## Overall recommendation

**Not ready to merge as is. Ready after five small items; none needs a redesign.**

Must do before merge, in order:

1. **O.** Confirm the App ID has Associated Domains and regenerate the `appstore` and `development`
   match profiles. A push to `main` runs the signed TestFlight `release` job; the PR's own checks
   only build for the simulator, so green checks say nothing about signing.
2. **A.** Pure mapping function plus a unit test of the three error shapes; log the failure branch.
3. **B.** Spy inside the closure.
4. **I.** `Closes #310` becomes `Part of #310`. #310 closes with the hand check.
5. **J.** Comment on Alfie-Web#69: the AASA must carry `webcredentials.apps`, or Hosted sign-in can
   never complete. Fix "iOS refuses an https callback without it" to cite the header.

Same push, trivial: **E** (one Testing.md line), **N** (doc comment).

After merge: **D** on #339; the hand check on a device once Alfie-Web#69 is deployed, with the two
extra cases named in A.

Everything else: leave.

## A. Cancel detection heuristic

**Today.** `Sources/Core/Services/Session/WebAuthenticationHostedSignInPage.swift:56-60`, a
`private static` function, returns "closed by the Shopper" when the error is
`ASWebAuthenticationSessionErrorDomain` + `canceledLogin` + `localizedFailureReason == nil`. Its
comment (`:54-55`) says the system reports an unassociated callback domain as `canceledLogin` too.
The PR body says this was "seen on the simulator only". No test reaches it: the session tests fake
`open` returning `nil` (`SessionServiceHostedSignInTests.swift:100`).

**Sources.**

- `canceledLogin` is documented as a user action only: "The user has canceled login by cancelling
  the alert asking for permission to log in to this app, or by dismissing the view controller for
  loading the authentication webpage" [S1 `:22-24`].
- The only other codes are `presentationContextNotProvided` and `presentationContextInvalid`
  [S1 `:25-33`]. There is no code for a failed association. The web reference adds nothing: "The
  login has been canceled." [S3].
- Apple documents no `userInfo` key, underlying error or failure reason for this error. The
  completion handler is typed `(NSURL *_Nullable callbackURL, NSError *_Nullable error)` with no
  further contract [S1 `:36`].
- The requirement itself is documented: "The host must be associated with the app using associated
  web credentials domains" [S2 `:20-21`].
- The message exists in the system. `strings` on the iOS 26.5 simulator runtime's `SafariServices`
  binary finds: "Application with identifier %@ is not associated with domain %@. Using HTTPS
  callbacks requires Associated Domains using the `webcredentials` service type for %@." [S4].
  Which error code and which `userInfo` key carry it cannot be read from the string table.
  **Unverified**: that it arrives as `canceledLogin` with `NSLocalizedFailureReasonErrorKey`, on
  simulator or device. Only a run can show it.
- "Test a `private` method, or widen access to reach one" is a NEVER (`docs/Testing.md:81`).
  `CoreTests` already uses `@testable import Core` (`SessionServiceHostedSignInTests.swift:1`).

What the Shopper sees in each wrong direction:

| The rule is wrong this way | Result |
|---|---|
| A real close carries a failure reason | Closing the page shows the generic error with Retry. Breaks AC 3 of #310 |
| A broken association carries no failure reason | Tapping Sign in opens and closes the cover with no message. A config fault is silent |

**Options.**

| Option | Cost |
|---|---|
| Leave | The one rule behind AC 3 is untested and undocumented |
| Treat every `canceledLogin` as a close (the documented meaning only) | A broken association is always silent. Loses the one observed signal |
| Keep the rule; make the mapping an internal pure function from `(callback, error)` to the outcome, born internal, not widened; test it with literal `NSError`s; log the error on the failure branch | ~20 lines. The rule is still undocumented, but pinned, and a change shows up in one test |
| Drop the https callback for a custom scheme | Shopify accepts only `https://` callbacks for a confidential client [S12 `:456-457`]. Not available |

**Recommendation.** Fix in this PR, third option. The rule falls back to Apple's documented meaning
when there is no failure reason, so it is the safer of the two readings. Three test rows:
`canceledLogin` with no reason gives `nil`; `canceledLogin` with a reason throws;
`presentationContextInvalid` throws. Add two cases to the #310 hand check, on a device: close the
page (no message), and run once with the association missing (error shown, not silence). The
second is observable today, because the site does not serve the file yet (see I).

## B. Mock keeps its own spy

**Today.** `Sources/Mocks/Core/Services/MockHostedSignInPage.swift:5,11` stores `openedURLs`. Read
at `SessionServiceHostedSignInTests.swift:62` and `:148`.

**Sources.**

- "Stub a mock by assigning its `on<Method>Called` closure, and **spy** by capturing the arguments
  inside that same closure" (`docs/Testing.md:41-42`). "Spying inside the closure already gives
  call counts" (`docs/Testing.md:136`).
- "Every rule here binds both writing a test and reviewing one" (`docs/Testing.md:13`).
- Stored spy state does exist in older mocks: `MockAnalyticsTracker.swift:8` (`trackedEvents`),
  `MockWishlistStore.swift:6-7` (`loadCount`, `saveInvocations`), `MockUserDefaults.swift:9-11`.
  Testing.md does not list them as exceptions.

**Options.**

| Option | Cost |
|---|---|
| Leave, citing the three older mocks | A new mock copies a shape the standard rules out |
| Capture in the closure | `:62` captures in `shopperReturns`; `:148` sets a closure that records and asserts it stayed empty |

**Recommendation.** Fix in this PR. The rule is explicit and the change is three edits.

## C. One error for three cases

**Today.** `ASWebAuthenticationSessionError(.presentationContextInvalid)` is thrown for a second
`open` while one runs (`WebAuthenticationHostedSignInPage.swift:19`), for `start()` returning
false (`:35`), and for a completion with neither callback nor error (`:50`). All three surface as
the generic failure (`Sources/Model/Models/MyAccount/SignInFailure.swift:23-34`).

**Sources.**

- `start()`: "Returns YES if the session starts successfully"; "start can only be called once for
  an ASWebAuthenticationSession instance. This also means calling start on a canceled session will
  fail" [S1 `:94-99`]. No reason is returned. `canStart` "returns the same value as calling
  -start" [S1 `:89-92`]. Whether the completion handler also fires after a false `start()` is
  **unverified**; `finish` ignores a second call (`:41`), so either way is safe.
- Completion handler: both parameters are nullable [S1 `:36`]. Apple's guide reads the error
  first, then the URL [S5]. Both being `nil` is allowed by the type and not documented.
- Real meaning of the code used: "The presentation context returned was not elligible to show the
  authentication UI" [S1 `:27-28`].
- Second `open`: `loadSignInMethod` is called from `.task` (`Sources/MyAccount/UI/SignInView.swift:38`)
  and from Retry (`:60`). Retry exists only in the `.error` state (`:51-63`), which is set after
  `signInOnHostedPage` has thrown (`Sources/MyAccount/UI/SignInViewModel.swift:35-40`), so the
  first `open` is over. `.task` runs again only if the view is removed and shown again or changes
  identity [S6]. Whether presenting the system sheet does that is **unverified** (see D).

**Options.**

| Option | Cost |
|---|---|
| Leave | Logs for the three cases look alike |
| An own error enum with three cases | A new type for three cases with one outcome and no reachable trigger for the first |

**Recommendation.** Leave as is. The Shopper sees the same message whichever case fires.

## D. Task cancellation does not close the page

**Today.** `SignInView.swift:38` starts sign-in from `.task`. Nothing calls `session.cancel()`,
and nothing checks `Task.isCancelled`. The cover is a `fullScreenCover`
(`Sources/MyAccount/UI/AccountView.swift:37`, `Sources/AppFeature/Navigation/RootTabView.swift:85`).
The Close button stays live while the method and the start call are in flight
(`SignInView.swift:19-28`).

**Sources.**

- "If the task doesn't finish before SwiftUI removes the view or the view changes identity,
  SwiftUI cancels the task"; "SwiftUI will automatically cancel the task at some point after the
  view disappears" [S6].
- `cancel()`: "If the view controller is already presented to load the webpage for authentication,
  it will be dismissed. Calling cancel on an already canceled session will have no effect"
  [S1 `:101-103`].
- The cancellation handler "is always and immediately invoked when the task is canceled" and "might
  execute concurrently with the operation" [S7].
- Continuation: "Never resuming leaves the task in a suspended state indefinitely, and leaks any
  associated resources" [S8]. Not the case here: the handler is called "when the session completes
  successfully, or when the person using the app cancels the request" [S9], and a false `start()`
  resumes at `:35`. A cancelled task only waits for the page to end.
- **Unverified** (no Apple statement found): whether presenting the web sheet over the cover counts
  as the view disappearing, and whether dismissing the cover dismisses a web sheet presented above
  it. Device check.
- Reachable today: Close during loading drops the cover; the task is cancelled; the calls go on
  (no cancellation check in `SessionService.swift:77-87`); the hosted page then opens with no
  sign-in cover under it. Whether the BFF call itself throws on cancellation is **unverified**.
- #339 (open): "Let the sign-in view model own the sign-in attempt, so closing the sheet cancels
  it", "Related: … #310 (Hosted sign-in will meet the same close-during-attempt question)".

**Options.**

| Option | Cost |
|---|---|
| `withTaskCancellationHandler { session.cancel() }` plus a cancellation check before `open`, here | ~10 lines, untestable without a session seam; a second partial answer next to #339's design |
| Follow-up in #339 | The window stays open until #339: Close during the two short BFF calls |
| Leave, no ticket | The defect is known and unowned |

**Recommendation.** Follow-up. Comment on #339 with the Hosted path above; add "close during
loading" to the hand check. Password sign-in has the same defect on `main`, so #347 does not make
it worse.

## E. Entitlements test reads disk and derives its expected value

**Today.** `Tests/CoreTests/ServiceTests/Session/HostedSignInAssociatedDomainTests.swift:7-11`
reads `Alfie/Alfie/Alfie.entitlements` through `#filePath`; `:14-15` builds the expected strings
from `ThemedURL.webSiteHost`.

**Sources.**

- NEVER "Touch the network, disk, real `UserDefaults` or the real BFF in a unit test"
  (`docs/Testing.md:82`). "Write the expected value as a literal. Deriving it from the code under
  test yields a test that passes while both sides share the same bug" (`docs/Testing.md:71-72`).
- Precedent on `main`: `Tests/CoreTests/ServiceTests/BFFService/ResponseLogRedactionCoverageTests.swift:9-14`
  reads generated sources through `#filePath` and compares them with a constant in code (`:33`).
  Testing.md names neither test as an exception.
- #310 AC 5: "The app's entitlements include the associated domain for the Web site's domain."
- The code under test here is the pair (entitlements file, host constant). The test exists to fail
  when one changes without the other, so a literal would stop it doing that.

**Options.**

| Option | Cost |
|---|---|
| Leave, undocumented | The next reviewer raises it again |
| Literal expected value | The test no longer catches the constant drifting from the file (H) |
| Build-phase script or lint rule | New tooling for one check; `verify.sh` already runs this test |
| Keep; name both file-consistency tests in `docs/Testing.md:82` as the exception | One doc line |

**Recommendation.** Fix in this PR, last option. Wording: a test whose subject is a checked-in
file may read that file through `#filePath`; `ResponseLogRedactionCoverageTests` and
`HostedSignInAssociatedDomainTests` are the two.

## F. `code`/`state` primitives; `callbackHost`/`callbackPath`

**Today.** `Sources/Core/Services/API/Session/SessionService.swift:82` reads `code` and `state`
from the callback and passes them to `customerLoginComplete(code:state:)`
(`Sources/Model/Services/BFFService/BFFClientServiceProtocol.swift:33`,
`Sources/Mocks/Core/Services/MockBFFClientService.swift:143`). The adapter takes
`callbackHost` and `callbackPath` (`WebAuthenticationHostedSignInPage.swift:12`).

**Sources.**

- The BFF contract is the same two strings: "`customerLoginComplete(code, state)`" [S12 `:178`].
  Alfie-Home#6: "complete it with the callback's `code` and `state`".
- The parsing is tested where it sits now, through the fake page
  (`SessionServiceHostedSignInTests.swift:65-79`, `:128-137`). The adapter has no tests (M).
- Apple's API takes the same pair: `https(host:path:)` [S2 `:23`].

**Options.**

| Option | Cost |
|---|---|
| A callback value type returned by the adapter | One more type and file; parsing moves into the untested class |
| Leave | Two strings cross one method |

**Recommendation.** Leave as is. A type here would move tested code into untested code.

## G. Duplicated mutation shape

**Today.** `Sources/Core/Services/BFFService/BFFClientService+Customer.swift:68-89` has the same
steps as `:26-47`: log, `perform` with `mapError`, convert, guard, log, catch and log.

**Sources.**

- Every method in the client is written this way. `BFFClientService.swift` has 13 methods each
  with its own `log.info(… →)` / `do` / `log.error("… failed")` (`:59-340`); the same file's only
  shared helper is `received(_:from:)` for cart logging (`:349`).
- The two methods differ in operation, error mapping and log name.

**Options.**

| Option | Cost |
|---|---|
| A helper for mutations that return a token | Saves ~12 lines; one method in a file of 6 then reads differently from the rest |
| Leave | Two methods of 22 lines with the same steps |

**Recommendation.** Leave as is. Changing the shape is a decision for the whole client, not for
this PR.

## H. Hard-coded callback host

**Today.** `alfie-web.labs.mindera.com` is in `Sources/Model/Models/Themed/ThemedURL.swift:14`
and `Alfie/Alfie/Alfie.entitlements:9-10`. `SessionServiceHostedSignInTests.swift:12` has it as a
test literal; the service never reads the host.

**Sources.**

- The project has two build configurations, Debug and Release, sharing one entitlements file
  (`Alfie/Alfie.xcodeproj/project.pbxproj:510`, `:552`). There is no `.xcconfig`.
- The app has one BFF endpoint, `http://localhost:3000/`, plus a custom URL from the debug menu
  (`Alfie/Alfie/Service/ApiEndpointService.swift:51-74`). No endpoint option maps to a site host.
- Associated domains are fixed when the app is signed: "When a user installs your app, the system
  attempts to download the associated domain file and verify the domains in your entitlement"
  [S10]. `CODE_SIGN_ENTITLEMENTS` is "The path to a file specifying code-signing entitlements"
  [S11], a build setting, so it can differ per configuration. Build-setting variables inside an
  entitlements file: **unverified**, no Apple statement found.
- `?mode=developer`: "only devices in developer mode can access the domain … you can use any valid
  SSL certificate … only apps that you sign with a development profile can use developer mode"
  [S13]. It bypasses Apple's CDN; the file must still be served by the host.
- The BFF owns the redirect URI: "The redirect URI comes from `CUSTOMER_LOGIN_REDIRECT_URIS` for
  the caller's channel, never from the client" [S12 `:171-173`]; "Each URI must be `https://…` or
  start with `com.mindera.alfie:`" [S12 `:234`]. Shopify needs it registered as a callback URI
  [S12 `:454-457`]. So the host is deployment config in four places: app, BFF, Shopify, site.
- The drift between the two app files is already guarded (E).

**Options.**

| Option | Cost |
|---|---|
| A setting per build configuration now | Two entitlements files or a variable, for one host and no second environment |
| Leave; revisit when a second site host exists | Testing against another host means editing two lines locally |

**Recommendation.** Leave as is. No issue until a second site host is planned.

## I. Hand check not done; `Closes #310`

**Today.** The PR body opens with `Closes #310` and lists the hand check as not done, blocked on
Mindera/Alfie-Web#69. #310 AC 7: "Checked by hand against a local Shopify BFF."

**Sources.**

- "When you merge a linked pull request into the default branch of a repository, its linked issue
  is automatically closed." The keywords are close, closes, closed, fix, fixes, fixed, resolve,
  resolves, resolved [S14]. `Part of` is not one.
- Repo rule: "the PR body carries `Closes #<n>` for the spec and for each ticket it resolves"
  (`docs/agents/issue-tracker.md`, §When a skill says "the way the issue tracker closes work").
  A PR that leaves an AC open does not resolve the ticket.
- Alfie-Web#69 is open with no PR. Alfie-Web `origin/main` has no `apple-app-site-association`
  and no `/app/sign-in/callback` route. Live on 2026-12-18:
  `/.well-known/apple-app-site-association` answers 200 `text/html`, `/app/sign-in/callback`
  answers 404. The file must be JSON at that path, served over https "with a valid certificate and
  with no redirects" [S10].
- So no build can complete Hosted sign-in today, on any device. Alfie-Home#6 names what the hand
  check proves: "the https return, the fresh browser, the close-the-page case".
- Not a regression: on `main` a Hosted platform already shows the generic failure (PR body,
  "Before"). No deployed environment uses a Shopify BFF (H).

**Options.**

| Option | Cost |
|---|---|
| Hold the merge until Alfie-Web#69 ships and the check is done | 946 lines wait on another repo's unstarted ticket |
| Merge with `Closes #310` | #310 closes with an AC unmet and the platform behaviour unproven |
| Merge with `Part of #310`; #310 stays open, blocked by Alfie-Web#69 | The check must be picked up later; #310 is the reminder |

**Recommendation.** Fix in this PR: `Part of #310`. Tick ACs 4–6 on #310, leave 1–3 and 7 for the
hand check, and add the blocked-by edge to Alfie-Web#69.

## J. `webcredentials:` beyond the spec

**Today.** `Alfie/Alfie/Alfie.entitlements:9-10` adds `applinks:` and `webcredentials:` for the
site host. #310 names only `applinks:`. The PR body says "iOS refuses an https callback without
it". `Alfie/AlfieUITests/Pages/SignInPage.swift:29-42` dismisses a "Save Password?" sheet if one
shows.

**Sources.**

- Decisive: `https(host:path:)`, "The host must be associated with the app using associated web
  credentials domains" [S2 `:20-21`]. The web reference is weaker: "The host must be a member of a
  domain associated with the app, as described in Supporting associated domains" [S15]. The
  runtime's own message names the service: "Using HTTPS callbacks requires Associated Domains
  using the `webcredentials` service type" [S4].
- `applinks` is "for universal links" [S13]. No Apple source ties it to
  `ASWebAuthenticationSession`. It only affects the link when opened outside a sign-in. The app
  then gets it through `onContinueUserActivity` (`Alfie/Alfie/AlfieApp.swift:32`) and drops it,
  because the site host is not a deep-link host (`Sources/DeepLink/Models/LinkConfiguration.swift:10-11`).
- `webcredentials` has no paths: "The `details` dictionary only applies to the `applinks` service
  type; other service types don't use it" [S10]. Its AASA form is
  `"webcredentials": { "apps": [ "<Team ID>.<bundle id>" ] }` [S10].
- Alfie-Home#6: the site serves the file "for the app path only", and the reason given is link
  routing (a Web sign-in must not land in the app). `webcredentials` routes no links, so it does
  not conflict. Alfie-Web#69's ACs say "covers only the app callback path" and do not mention
  `webcredentials`. Built as written, it ships a file with which Hosted sign-in cannot complete.
- "Save Password?": Apple documents no trigger for the prompt. What it does say: "Password AutoFill
  uses heuristics to determine when the user logs in or creates new passwords … These heuristics
  give users some Password AutoFill support in most apps, even if those apps haven't been updated"
  [S16]; and only "If all the steps succeed, the system associates the app with that domain, and
  enables Password AutoFill for that domain's credentials" [S17].
- On `main` the form already had `.textContentType(.username)` and `.password`
  (`origin/main:Alfie/AlfieKit/Sources/MyAccount/UI/SignInView.swift:79`, `:92`) and the
  entitlements had no associated domains. The association cannot have succeeded for this PR
  either, since the site serves no file (I). So a prompt seen now is not explained by a verified
  `webcredentials` association. Whether the entitlement alone changes the prompt is
  **unverified**; one run of `SignInJourneyTests` with the two lines removed would settle it.
- Once the file is served, AutoFill will offer the site's saved credentials in the app's password
  form [S17]. That is the documented purpose of the service.

**Options.**

| Option | Cost |
|---|---|
| Remove `webcredentials:` to match the spec | Hosted sign-in cannot work [S2] |
| Remove `applinks:` as unneeded | Departs from #310's wording and AC 5 for no gain |
| Keep both; correct the spec and Alfie-Web#69 | Two issue comments |

**Recommendation.** Leave the entitlement. In the PR body replace the claim with the header quote.
Comment on Alfie-Web#69 (add `webcredentials.apps`; "app path only" applies to `applinks`
components) and on Alfie-Home#6 (the iOS callback needs `webcredentials`, not `applinks`).

## K. `SignInJourneyTests` out of scope

**Today.** The head commit `4ce83360` adds `Alfie/AlfieUITests/SignInJourneyTests.swift`, two
page objects and the test-plan entry: 4 files, 152 lines, Password sign-in on the Mock BFF.

**Sources.**

- #310 has no UI journey AC. Alfie-Home#6 puts Hosted sign-in under "Not tested automatically".
- No issue owns a sign-in UI journey. #307 (closed) asks for "BFF integration tests run journeys
  1–3". #309 (closed) is Sign-in expiry. The other journeys each had a ticket (#255–#258).
- The PR body declares it: "Also adds the first sign-in / sign-out UI journey". PR checks are
  green with it, `tests` at 20m42s.
- It is its own commit, so it can be split without conflict.

**Options.**

| Option | Cost |
|---|---|
| Split into its own PR | Another review and CI round for reviewed, green code |
| Keep | A revert of #347 also removes the journey |

**Recommendation.** Leave as is. It is declared, isolated in one commit, and tests the screen this
PR changes.

## L. `?error=access_denied` shows the generic error

**Today.** A callback without `code` throws `BFFRequestError(.generic)`
(`SessionService.swift:82-84`), tested at `SessionServiceHostedSignInTests.swift:128-137`.

**Sources.**

- RFC 6749 §4.1.2.1: "If the resource owner denies the access request or if the request fails for
  reasons other than a missing or invalid redirection URI, the authorization server informs the
  client by adding the following parameters to the query component of the redirection URI";
  `access_denied`: "The resource owner or authorization server denied the request" [S18].
- Shopify's Customer Account API reference documents the success redirect only: `state` "will be
  returned along with the `code` during callback/redirect". The one error it names is
  `login_required`, for `prompt=none` [S19]. No error redirect is documented for the login page.
  Whether Shopify's page can send `access_denied` at all is **unverified**.
- The BFF doc describes step 3 as a redirect "with `code` and `state`" and says nothing about an
  error callback [S12 `:176-177`]. For `ERR_LOGIN_STATE_MISMATCH` it says "Start the login again"
  [S12 `:250`].
- Spec table (#310, Alfie-Home#6): only `ERR_LOGIN_STATE_MISMATCH` maps to "Sign-in didn't
  finish. Try again."; "Anything else → the normal failure messages".

**Options.**

| Option | Cost |
|---|---|
| Map a missing `code` to `.notFinished` | Departs from the spec table for a case no source says can occur |
| Treat `access_denied` as a close, no message | Same, and hides real platform errors |
| Leave | Generic message with Retry |

**Recommendation.** Leave as is. The code matches the spec. If the hand check shows Shopify
sending an error redirect, raise the copy on Alfie-Home#6 then.

## M. Nothing tests the real page adapter

**Today.** `WebAuthenticationHostedSignInPage` (73 lines) has no test: the ephemeral flag
(`:31`), the callback host and path (`:26`), the outcome mapping (`:40-60`).

**Sources.**

- Alfie-Home#6, "Not tested automatically": Hosted sign-in "is tested by hand … Check the https
  return, the fresh browser, the close-the-page case". #310 AC 6 asks for tests "with the web-auth
  session behind a fake", which is what the PR has.
- `ASWebAuthenticationSession` cannot be built without its real initialiser, and `start()` needs a
  presentation anchor [S1 `:71-77`]. Asserting the flag or the callback needs a seam over the
  session.
- `Callback` has `matchesURL:`, "may also be useful for other apps for debugging purposes"
  [S2 `:28-31`], so host and path matching can be asserted without UI, given access to the
  callback value.
- The mapping from `(callback, error)` is pure once extracted (A).

**Options.**

| Option | Cost |
|---|---|
| A session factory seam; assert flag, callback and mapping | A protocol and a fake for two property assignments |
| Test the mapping only (A) | Flag and callback stay on the hand check |
| Leave | AC 3's rule untested |

**Recommendation.** Leave as is beyond A. A covers the one rule that would hurt; the spec assigns
the rest to the hand check.

## N. Minor standards

| Item | What is true | Recommendation |
|---|---|---|
| Two acts, `Tests/MyAccountTests/SignInViewModelTests.swift:141-158` | "One **act** per test: a single call on the SUT" (`docs/Testing.md:26-28`). The first `loadSignInMethod()` (`:148`) sits in the arrange block and sets up the failed state; the act is `:154`. A retry test needs a prior failure | Leave |
| Raw `"Not Now"`, `Alfie/AlfieUITests/Pages/SignInPage.swift:31` | Rule: "Use `AccessibilityID` … for every UI test identifier" (`CLAUDE.md`, §Critical Rules). The button belongs to an iOS sheet, so the app cannot give it an identifier. `AlfieUITests` "keep their own conventions" (`docs/Testing.md:4-6`). The comment at `:29` states the `en` pin | Leave |
| Doc comment, `Sources/Model/Services/Session/SessionServiceProtocol.swift:12` | "Returns still signed out when the Shopper closes the platform's page." The content is needed (a close does not throw); the wording is not English | Fix in this PR: "Returns without signing in when the Shopper closes the platform's page." |
| Client never compares `state` | By design: "The BFF takes the `state` (once only, same channel only)" [S12 `:178-180`]; "On iOS, `ASWebAuthenticationSession` returns the callback only to the session that started it" [S12 `:553-555`]; Apple says the same [S20]. The app does not select `state` from `customerLoginStart` | Leave |

## O. Capability, project file, ADRs

**Today.** The PR changes no `.pbxproj`. `Alfie.entitlements` existed on `main` with
`aps-environment` only and is already wired for both configurations
(`project.pbxproj:510`, `:552`).

**Sources.**

- No project change is needed for the file to apply: the entitlement is a key in the file that
  `CODE_SIGN_ENTITLEMENTS` already names [S11].
- The App ID and profiles are a separate step. Xcode updates them only "If you enable the
  'Automatically manage signing' option" [S21]. This target signs manually:
  `CODE_SIGN_STYLE = Manual`, profiles `match Development com.mindera.alfie` and
  `match AppStore com.mindera.alfie` (`project.pbxproj:512`, `:536`, `:554`, `:578`).
- A profile lists the entitlements it allows; Apple documents how to read them from a downloaded
  profile [S22].
- Every push to `main` runs the signed release: job `release`, `if: github.event_name == 'push'`,
  `bundle exec fastlane ios release` (`.github/workflows/alfie.yml:218-247`), which runs
  `match(type: "appstore")` then `gym` (`fastlane/Fastfile:7-33`).
- PR checks do not sign: `tests` runs `verify.sh` on the simulator. Green checks on #347 say
  nothing about the profile.
- Mindera/Alfie-match history: `appstore` last updated 2026-05-19, `development` 2026-09-10. Both
  predate this PR. Whether the App ID had Associated Domains then is **unverified**; the profiles
  are encrypted. The exact failure when a profile lacks the entitlement is **unverified** from
  Apple's docs.
- The renew lane is commented out and "Not for CI" (`fastlane/Fastfile:51-70`).
- The PR body lists this under Blast Radius ("Signing profile needs the Associated Domains
  capability for device builds") but not as a merge gate.
- ADRs: none of `docs/adr/0001`–`0006` covers sign-in, sessions, associated domains or deep
  links. ADR-0005 (GitHub issues hold specs) is the only one in play, through I. The PR adds no
  ADR and needs none: the https callback is decided in Alfie-Home#6.

**Options.**

| Option | Cost |
|---|---|
| Merge and see | If the profile lacks the entitlement, the `main` release job fails for every later merge until someone renews it |
| Check first: decrypt the two profiles (`fastlane match` read-only, then the command in [S22]) or look at the App ID; renew if missing | Minutes, by someone with Apple Developer access |

**Recommendation.** Fix before merge. Record the result in the PR body.

## Sources

- **S1** `AuthenticationServices.framework/Headers/ASWebAuthenticationSession.h`,
  `iPhoneSimulator27.3.sdk`, Xcode 27.3 (27C47).
- **S2** `AuthenticationServices.framework/Headers/ASWebAuthenticationSessionCallback.h`, same SDK.
- **S3** https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsessionerror/code
- **S4** `strings` on `System/Library/Frameworks/SafariServices.framework/SafariServices`, iOS 26.5
  simulator runtime (23F77), run locally 2026-12-18. `AuthenticationServices` in the same runtime
  has "Application with identifier %@ is not associated with domain %@ as a validated
  webcredentials association."
- **S5** https://developer.apple.com/documentation/authenticationservices/authenticating-a-user-through-a-web-service
- **S6** https://developer.apple.com/documentation/swiftui/view/task(name:priority:file:line:_:)
- **S7** https://developer.apple.com/documentation/swift/withtaskcancellationhandler(operation:oncancel:isolation:)
- **S8** https://developer.apple.com/documentation/swift/checkedcontinuation
- **S9** https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession/init(url:callback:completionhandler:)-6nut7
- **S10** https://developer.apple.com/documentation/xcode/supporting-associated-domains
- **S11** https://developer.apple.com/documentation/xcode/build-settings-reference
- **S12** Alfie-BFF `docs/customer-session.md` at `origin/main` `45fd881b`.
- **S13** https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.associated-domains
- **S14** https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue
- **S15** https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession/callback/https(host:path:)
- **S16** https://developer.apple.com/documentation/security/password-autofill
- **S17** https://developer.apple.com/documentation/security/about-the-password-autofill-workflow
- **S18** RFC 6749 §4.1.2.1, https://www.rfc-editor.org/rfc/rfc6749.txt
- **S19** https://shopify.dev/docs/api/customer/latest (API version 2026-10), §Authorization and
  §Use refresh token.
- **S20** https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession
- **S21** https://developer.apple.com/documentation/xcode/configuring-an-associated-domain
- **S22** https://developer.apple.com/documentation/bundleresources/diagnosing-issues-with-entitlements
- Issues and PR, read 2026-12-18: Mindera/Alfie-iOS #347, #310, #307, #309, #339;
  Mindera/Alfie-Home#6; Mindera/Alfie-Web#69; Mindera/Alfie-match commit list.
