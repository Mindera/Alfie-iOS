# What does the remote-config trigger of the soft restart do in production?

## Answer

1. Yes, a shopper on a release build can hit it, but only if the Firebase console holds a remote value for `ios_wishlist` that resolves to `false` or for `ios_store_services` that resolves to `true`. The console values could not be read, so whether that is the case today is unknown.
2. When it fires, it fires on every cold launch, not once: the value read at bootstrap always comes from `local_config.json` or the hardcoded default (wishlist `true`, store services `false`), because the Firebase provider is never ready at that point, even when it has cached values from an earlier run.
3. It fires once, when `fetchAndActivate` completes without error: after a network round trip on a first launch or after the fetch interval has passed, within milliseconds of launch otherwise. Offline or on a failed fetch it does not fire and remote values are ignored for the whole session.
4. Nothing changes the values later in a session: no real-time listener, no refetch on foreground, no second fetch, and no caller for the country or sign-in inputs of versioned values.
5. By code reading (not run): the restarted app repeats the same bootstrap, the second `fetchAndActivate` returns cached data without error, and the sink fires again, so a differing console value appears to restart the app in a loop rather than once.

Researched 2026-12-09 against `origin/main` at `a20b29ab` (issue #325). App paths are relative to
`Alfie/`. SDK paths are relative to `FirebaseRemoteConfig/Sources/` in firebase-ios-sdk `11.11.0`
(commit `d1f7c7e8`, pinned `exact` at `AlfieKit/Package.swift:109`), read from the resolved Swift
package checkout.

## 1. Fetch, activate, readiness and emission

### Order at launch

- `didFinishLaunchingWithOptions` calls `bootstrap` (`Alfie/Delegate/AppDelegate.swift:47`), which
  configures Firebase (`:78`) and builds `ServiceProvider` (`:80`).
- `ServiceProvider.init` builds the providers: Local first, then Firebase inserted at index 0, then
  Debug inserted at index 0 under `#if DEBUG` (`Alfie/Service/ServiceProvider.swift:53-65`). A UI
  test run gets Local only (`:55`).
- `FirebaseRemoteConfigurationProvider.init` calls `fetchAndActivate` once and sets `isReady` to
  `true` only when the completion has no error
  (`AlfieKit/Sources/Core/Services/Configuration/Providers/FirebaseRemoteConfigurationProvider.swift:30-36`).
  `isReady` starts `false` (`:16`) and never goes back.
- The SDK delivers that completion with `dispatch_async` to the main queue
  (`FIRRemoteConfig.m:384-386`, `:394-396`), after hops through its own queues (`:348-353`,
  `RCNConfigFetch.m:141`). So it can never run inside `ServiceProvider.init`.
- `bootstrap` then reads the two flags synchronously (`AppDelegate.swift:87-88`). The Firebase
  provider is not ready, so `providerValue` skips it
  (`AlfieKit/Sources/Core/Services/Configuration/ConfigurationService.swift:164`). This holds on
  every launch, including ones where Remote Config has activated values on disk.
- The sink subscribes (`AppDelegate.swift:90`). The subject is a `CurrentValueSubject`
  (`ConfigurationService.swift:24`), so it emits the bootstrap values at once; they equal the
  stored ones and the guard returns (`AppDelegate.swift:94-99`).
- First render: `AlfieApp` shows `Color.clear`, whose `onAppear` builds `AppFeatureViewModel`
  (`Alfie/AlfieApp.swift:46-55`). That view model picks the tabs from `isFeatureEnabled(.wishlist)`
  once, in `init` (`AlfieKit/Sources/AppFeature/Navigation/AppFeatureViewModel.swift:62-66`), and
  holds the loading screen for 2 seconds (`:49`).

### What makes `featureAvailabilityPublisher` emit

`updateFeatureAvailability` is the only writer (`ConfigurationService.swift:117-125`). It runs:

- once in `init` (`:45`);
- when any provider's `isReadyPublisher` emits (`:47-57`), including the initial value each
  `CurrentValueSubject` replays on subscription;
- when any provider's `configurationUpdatedPublisher` emits (`:59-63`);
- from `updateDependencies` (`:66-71`).

It assigns a new dictionary every time, with no `removeDuplicates`, so every run emits. The
`AppDelegate` guard is what filters.

Which of those can happen on a release build:

- Firebase `isReady` turning `true`: yes, once per `ServiceProvider`.
- `configurationUpdatedPublisher`: no. Firebase and Local declare the subject and never send on it
  (`FirebaseRemoteConfigurationProvider.swift:17`, `LocalConfigurationProvider.swift:14`). Only the
  Debug provider sends (`DebugConfigurationProvider.swift:93`), and it is compiled into the
  provider list for DEBUG only.
- `updateDependencies`: no. It is internal, absent from `ConfigurationServiceProtocol`, and has no
  caller outside the tests.

So on a release build the one runtime emission is the Firebase provider becoming ready.

### When the completion lands

- First launch, or last successful fetch older than the interval: a Firebase Installations token
  request and then the fetch request (`RCNConfigFetch.m:190-194`). Network latency, so usually
  during the 2 second loading screen, later on a slow connection.
- Last successful fetch within the interval: the SDK returns success without a request
  ("Returning cached data", `RCNConfigFetch.m:147-154`), activation finds nothing new
  (`FIRRemoteConfig.m:427-437`), and the completion arrives with no error a few queue hops after
  launch. Whether that is before or after the first `onAppear` was not measured.
- Fetch failure (offline, token failure, backoff): the completion carries an error
  (`RCNConfigFetch.m:174-188`, `:257-262`, `:286-291`, `:324-329`), the provider logs and stays not
  ready (`FirebaseRemoteConfigurationProvider.swift:31-32`). No emission, no soft restart, and the
  remote values activated on an earlier run are not used for that session either.

## 2. Can values change while the app runs?

No, not on a release build.

- No real-time listener. The SDK offers `addOnConfigUpdateListener` (`FIRRemoteConfig.m:736`); the
  app never calls it. A search of the Swift sources for `addOnConfigUpdateListener`, `.activate(`
  and `fetchAndActivate` finds the single call in the provider's `init`.
- No refetch on foreground. The only `scenePhase` use is the scanner
  (`AlfieKit/Sources/Scanner/UI/ScannerView.swift:21`); there is no `willEnterForeground` or
  `didBecomeActive` observer.
- One fetch per `ServiceProvider`. A new one is built only at launch and by `rebootApp`
  (`AppDelegate.swift:58`).
- Minimum fetch interval: 30 seconds on DEBUG, 1800 seconds otherwise
  (`ServiceProvider.swift:57`, `AlfieKit/Sources/Core/Helpers/ReleaseConfigurator.swift:14-20`).
  TestFlight and App Store builds both get 1800. It only decides whether the launch fetch goes to
  the network; it schedules nothing.
- The provider reads `configValue(forKey:)` live (`FirebaseRemoteConfigurationProvider.swift:50-56`),
  but the service caches the result in the subject and `isFeatureEnabled` answers from that cache
  for the three known keys (`ConfigurationService.swift:75-87`).

Consequence: a console change reaches a device on the next cold launch at least 30 minutes after
that device's last successful fetch.

DEBUG builds differ. The Debug provider sits first and, when switched on and holding a value,
answers both at bootstrap and afterwards, so the Firebase value cannot cause a flip. Its
`updateFeature` sends `configurationUpdatedPublisher` (`DebugConfigurationProvider.swift:91-94`)
and `toggleAvailability` flips `isReady` (`:30-34`); both emit and can trigger the soft restart from
the Debug Menu.

## 3. What each provider resolves

| Key | `local_config.json` | Firebase in-app defaults | `defaultAvailabilityValue` | Value at bootstrap (release) |
|---|---|---|---|---|
| `ios_wishlist` | `true` (`Alfie/Configuration/local_config.json:2`) | none | `true` (`AlfieKit/Sources/Model/Models/Configuration/ConfigurationKey.swift:52-53`) | `true` |
| `ios_store_services` | absent | none | `false` (`ConfigurationKey.swift:50-51`) | `false` |

- Firebase in-app defaults: the app never calls `setDefaults`, and no defaults plist is tracked.
  They would not count anyway: every getter returns `nil` unless the value's source is `.remote`
  (`FirebaseRemoteConfigurationProvider.swift:52-54`). The SDK returns a default or static value
  when the key is missing from the active config (`FIRRemoteConfig.m:525-536`), and the provider
  discards it.
- So a key absent from the console falls through to Local, then to the default
  (`ConfigurationService.swift:127-130`, `:163-173`): same value as at bootstrap, no restart.
- A key present in the console replaces the local value once the provider is ready. A remote
  boolean arrives as data and is parsed with `Bool(String)` (`ConfigurationValue.swift:79-82`), so
  only the strings `true` and `false` parse; anything else falls back to the default
  (`ConfigurationService.swift:128-130`).

Hence the soft restart fires on a normal launch exactly when the console holds:

- `ios_wishlist` resolving to `false`, or
- `ios_store_services` resolving to `true`.

"First launch" is not special. Bootstrap reads local values on every launch, so the same comparison
is made each time the launch fetch completes without error.

`.storeServices` has no `isFeatureEnabled` reader besides `AppDelegate.swift:88`; its other uses
are a Debug Menu label and a `WebFeature` case. A restart triggered by it changes nothing a shopper
can see.

## 4. Versioned values

`ios_wishlist` is a plain boolean locally. A versioned value can only come from the console. Its
inputs (`ConfigurationService.swift:175-233`):

| Input | Source | Can change in a session |
|---|---|---|
| App version | `Bundle.main.appVersion` (`:34`) | No |
| Release type | `ReleaseConfigurator.appConfiguration == .appStore` (`:35`) | No |
| Country | hardcoded `"AU"` (`ServiceProvider.swift:46`, `:70`) | No: `updateDependencies` has no caller |
| Registered or guest | `AuthenticationService.isUserSignedIn` (`:181`) | No: a stored `false` nothing writes (`AlfieKit/Sources/Core/Services/Authentication/AuthenticationService.swift:5`). Sign-in state lives in `SessionService`, which this service does not read |

So a versioned value is evaluated as a guest in AU on the current version and release type, and
cannot flip mid-session. A versioned value whose versions all need a newer app returns `nil` and
falls back to the default (`:211-212`, `:135`). Like a boolean, it can differ from the bootstrap
value and trigger the restart when the provider becomes ready.

## 5. SDK behaviour the code relies on

- Throttling. "After a fetch request to the backend has succeeded, no additional fetch requests to
  the backend will be allowed until the minimum fetch interval expires"
  (`Public/FirebaseRemoteConfig/FIRRemoteConfig.h:173-180`). Implemented at
  `RCNConfigSettings.m:505-511` and `RCNConfigFetch.m:147-154`: inside the interval the fetch
  reports success with no error and no request. SDK default is 43200 seconds
  (`RCNConfigConstants.h:28`); the app overrides it.
- `fetchAndActivate`. "Fetches Remote Config data and if successful, activates fetched data"
  (`FIRRemoteConfig.h:315-316`). The completion gets a `nil` error whenever the fetch status is
  success, including the cached path and "already activated" (`FIRRemoteConfig.m:378-388`,
  `:427-437`). The app treats `nil` error as ready, so readiness means "the fetch call did not
  fail", not "new values arrived".
- One gap: a fetch started while another is in flight, with no earlier fetch on record, reports
  failure with a `nil` error (`RCNConfigFetch.m:165-171`), which `fetchAndActivate` passes on as
  status error with `nil` error (`FIRRemoteConfig.m:389-396`). The provider ignores the status
  (`FirebaseRemoteConfigurationProvider.swift:30`) and would mark itself ready. Harmless for
  values, since nothing is activated and the getters return `nil`.
- Real-time updates exist only through `addOnConfigUpdateListener`, which opens the connection
  (`FIRRemoteConfig.h:429-431`). Unused here.
- Backoff after failed fetches returns an error (`RCNConfigFetch.m:174-188`), so the provider
  stays not ready.

## Beyond the question: what the restart then does

Read from the code, not run.

- A loop. `rebootApp` calls `bootstrap` again (`AppDelegate.swift:53-61`). The new
  `ServiceProvider` gets a new Firebase provider that is not ready, so the stored flags are the
  local values again (`:87-88`). Its `fetchAndActivate` is inside the fetch interval, returns
  success with no error, and the provider becomes ready. The service emits the remote values, they
  differ from the stored ones again, and the sink calls `rebootApp` again. Nothing breaks the
  cycle while the console value differs, short of a fetch error.
- No visible effect on the tabs. `AlfieApp` keeps `AppFeatureViewModel` in `@State` and assigns it
  only when it is `nil` (`AlfieApp.swift:21`, `:31`, `:49`). `rebootApp` changes `sessionID`
  (`AppDelegate.swift:61`), which rebuilds the view (`AlfieApp.swift:44`) around the same view
  model, whose tabs and dependency containers were built from the first `ServiceProvider`
  (`AppFeatureViewModel.swift:62-66`). Only the deep-link handler picks up the new configuration
  service (`AlfieApp.swift:33-35`, `:63-70`).

If both hold, a console value that differs from the local one gives a shopper a repeatedly
rebuilt root view and no wishlist tab change. The supporting unit test covers only the service
side: a provider turning ready republishes the flags
(`AlfieKit/Tests/CoreTests/ServiceTests/ConfigurationServiceTests.swift:77-108`).

## Not determined

- The live Firebase console values for `ios_wishlist`, `ios_store_services` and `ios_app_update`,
  for either Firebase project, and whether any are conditional or versioned. No Firebase API was
  called. This is the fact the answer hinges on.
- Which Firebase project each build configuration uses: both `GoogleService-Info.plist` files are
  encrypted (`Alfie/Configuration/{Debug,Release}/GoogleService-Info.plist.secret`) and were not
  decrypted.
- Whether the restart loop and the stale view model happen on a device. Both are derived from
  reading the app and SDK source; the app was not run against a console value that differs.
- Whether the cached-path completion lands before or after the first render. Not measured.
- Whether a release build has ever shipped to shoppers with a differing console value.
