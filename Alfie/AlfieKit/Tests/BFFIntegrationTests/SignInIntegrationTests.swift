import Core
import Mocks
import Model
import TestSeed
import XCTest

/// The sign-in journeys of the customer sign-in spec (Mindera/Alfie-Home#6, Testing Decisions) that
/// #307 covers: the real `SessionService` on the real `BFFClientService` against the Mock BFF's
/// auth middleware and session store, with only the token store in memory.
final class SignInIntegrationTests: IntegrationTestCase {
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

    func test_journey_1_sign_in_method_is_password_sign_in() async throws {
        let method = try await session.signInMethod()

        XCTAssertEqual(method, .password)
    }

    func test_journey_2_password_sign_in_as_the_default_customer_signs_in_under_their_first_name() async throws {
        try await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password
        )

        XCTAssertEqual(session.state, .signedIn(displayName: SeedAnchors.Customers.Default.firstName))
    }

    /// `me` answers a guest with a 401, so reading the Customer back proves the BFF took the calls
    /// that follow sign-in as the Customer's.
    func test_journey_2_calls_after_sign_in_act_for_the_customer() async throws {
        try await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password
        )

        let customer = try await sut.me()

        XCTAssertEqual(customer.email, SeedAnchors.Customers.Default.email)
        XCTAssertEqual(customer.firstName, SeedAnchors.Customers.Default.firstName)
    }

    func test_journey_3_a_wrong_password_fails_as_invalid_credentials_and_stays_signed_out() async throws {
        do {
            try await session.signIn(
                email: SeedAnchors.Customers.Default.email,
                password: SeedAnchors.Customers.password + "-wrong"
            )
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.type, .customer(.invalidCredentials))
        }

        XCTAssertEqual(session.state, .signedOut)
    }

    func test_journey_3_a_guest_stays_a_guest_after_a_failed_sign_in() async throws {
        _ = try? await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password + "-wrong"
        )

        do {
            _ = try await sut.me()
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_UNAUTHENTICATED")
        }
    }
}
