import Combine
import Core
import Mocks
import XCTest

/// The real `SessionService` on the real `BFFClientService` against the Mock BFF's auth middleware
/// and session store, with only the token store in memory.
class CustomerSessionIntegrationTestCase: IntegrationTestCase {
    private(set) var session: SessionService!
    private(set) var signInExpiryCount = 0
    private var signInExpirySubscription: AnyCancellable?
    private let userDefaults = MockUserDefaults.storing()

    override func setUp() async throws {
        try await super.setUp()
        try skipUnlessBFFPlatform(isOneOf: ["mock"], "The seeded Customers exist on the Mock BFF only")
        try XCTSkipIf(Self.apiKey == nil, "Sign-in needs a BFF booted with BFF_API_KEYS and ALFIE_BFF_API_KEY set")

        launchSession()
    }

    func launchSession() {
        signInExpiryCount = 0
        session = SessionService(
            bffClient: sut,
            store: customerSessionStore,
            userDefaults: userDefaults,
            isProtectedDataAvailable: { true },
            analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker()
        )
        signInExpirySubscription = session.signInExpiryPublisher.sink { [unowned self] in signInExpiryCount += 1 }
    }

    override func tearDown() async throws {
        signInExpirySubscription = nil
        session = nil
        try await super.tearDown()
    }
}
