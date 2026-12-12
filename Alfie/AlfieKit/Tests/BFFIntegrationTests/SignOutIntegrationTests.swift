import Model
import TestSeed
import XCTest

/// Journey 4 of the customer sign-in spec (Mindera/Alfie-Home#6, Testing Decisions).
final class SignOutIntegrationTests: CustomerSessionIntegrationTestCase {
    func test_me_with_the_token_of_a_signed_out_customer_gets_a_401() async throws {
        let token = try await signInAsTheDefaultCustomer()
        try await session.signOut()

        do {
            _ = try await sut.me(authorizedBy: token)
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorStatus, 401)
        }
    }

    func test_sign_out_leaves_the_device_signed_out_with_no_token() async throws {
        _ = try await signInAsTheDefaultCustomer()

        try await session.signOut()

        XCTAssertEqual(session.state, .signedOut)
        XCTAssertNil(customerSessionStore.session)
    }

    func test_calls_after_sign_out_act_for_a_guest() async throws {
        _ = try await signInAsTheDefaultCustomer()
        try await session.signOut()

        do {
            _ = try await sut.me()
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_UNAUTHENTICATED")
        }
    }

    /// Returns the token the BFF issued, proven live by a `me` it answers, so a later 401 on it
    /// can only come from the sign-out.
    private func signInAsTheDefaultCustomer() async throws -> CustomerSessionToken {
        try await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password
        )
        let stored = try XCTUnwrap(customerSessionStore.session)
        let token = CustomerSessionToken(token: stored.token, expiresAt: stored.expiresAt)
        _ = try await sut.me(authorizedBy: token)
        return token
    }
}
