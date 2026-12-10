import Core
import Mocks
import XCTest

/// The real `SessionService` on the real `BFFClientService` against the Mock BFF's auth middleware
/// and session store, with only the token store in memory.
class CustomerSessionIntegrationTestCase: IntegrationTestCase {
    private(set) var session: SessionService!

    override func setUp() async throws {
        try await super.setUp()
        try skipUnlessBFFPlatform(isOneOf: ["mock"], "The seeded Customers exist on the Mock BFF only")
        try XCTSkipIf(Self.apiKey == nil, "Sign-in needs a BFF booted with BFF_API_KEYS and ALFIE_BFF_API_KEY set")

        session = SessionService(
            bffClient: sut,
            store: customerSessionStore,
            analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker()
        )
    }

    override func tearDown() async throws {
        session = nil
        try await super.tearDown()
    }
}
