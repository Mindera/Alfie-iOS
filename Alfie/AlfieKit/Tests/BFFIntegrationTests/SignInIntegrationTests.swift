import Model
import TestSeed
import XCTest

/// Journeys 1 to 3 of the customer sign-in spec (Mindera/Alfie-Home#6, Testing Decisions), in that
/// order.
final class SignInIntegrationTests: CustomerSessionIntegrationTestCase {
    func test_sign_in_method_on_the_mock_bff_is_password_sign_in() async throws {
        let method = try await session.signInMethod()

        XCTAssertEqual(method, .password)
    }

    func test_sign_in_as_the_default_customer_signs_in_under_their_first_name() async throws {
        try await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password
        )

        XCTAssertEqual(session.state, .signedIn(displayName: SeedAnchors.Customers.Default.firstName))
    }

    /// `me` answers a guest with a 401, so reading the Customer back proves the BFF took the calls
    /// that follow sign-in as the Customer's.
    func test_calls_after_sign_in_act_for_the_customer() async throws {
        try await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password
        )

        let customer = try await sut.me()

        XCTAssertEqual(customer.email, SeedAnchors.Customers.Default.email)
        XCTAssertEqual(customer.firstName, SeedAnchors.Customers.Default.firstName)
    }

    func test_sign_in_with_a_wrong_password_fails_as_invalid_credentials_and_stays_signed_out() async throws {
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

    func test_calls_after_a_failed_sign_in_still_act_for_a_guest() async throws {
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
