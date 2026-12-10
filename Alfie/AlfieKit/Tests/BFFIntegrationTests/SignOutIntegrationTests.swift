import Core
import Mocks
import Model
import TestSeed
import XCTest

/// Journey 4 of the customer sign-in spec (Mindera/Alfie-Home#6, Testing Decisions): the real
/// `SessionService` on the real `BFFClientService` against the Mock BFF's auth middleware and
/// session store, with only the token store in memory.
final class SignOutIntegrationTests: IntegrationTestCase {
    private var session: SessionService!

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

    func test_me_with_the_token_of_a_signed_out_customer_gets_a_401() async throws {
        let signedOutToken = try await signInThenSignOut()

        do {
            _ = try await sut.me(authorizedBy: signedOutToken)
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorStatus, 401)
        }
    }

    func test_sign_out_leaves_the_device_signed_out_with_no_token() async throws {
        _ = try await signInThenSignOut()

        XCTAssertEqual(session.state, .signedOut)
        XCTAssertNil(customerSessionStore.session)
    }

    func test_calls_after_sign_out_act_for_a_guest() async throws {
        _ = try await signInThenSignOut()

        do {
            _ = try await sut.me()
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_UNAUTHENTICATED")
        }
    }

    private func signInThenSignOut() async throws -> CustomerSessionToken {
        try await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password
        )
        let stored = try XCTUnwrap(customerSessionStore.session)
        _ = try await sut.me()

        try await session.signOut()

        return CustomerSessionToken(token: stored.token, expiresAt: stored.expiresAt)
    }
}
