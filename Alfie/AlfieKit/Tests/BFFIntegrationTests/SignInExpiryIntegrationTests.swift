import Model
import TestSeed
import XCTest

/// Journeys 5 and 6 of the customer sign-in spec (Mindera/Alfie-Home#6, Testing Decisions).
final class SignInExpiryIntegrationTests: CustomerSessionIntegrationTestCase {
    private static let cartReadFaultPath = "mock/faults/cart-read"

    // MARK: - Journey 5

    /// Sign-in reads `me` before the device counts as signed in, so the expired Customer's dead
    /// token ends the sign-in attempt and never reaches the token store.
    func test_sign_in_as_the_expired_customer_fails_on_me_and_stays_signed_out() async throws {
        do {
            try await session.signIn(
                email: SeedAnchors.Customers.Expired.email,
                password: SeedAnchors.Customers.password
            )
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_SESSION_EXPIRED")
            XCTAssertEqual(error.graphqlErrorStatus, 401)
        }

        XCTAssertEqual(session.state, .signedOut)
        XCTAssertNil(customerSessionStore.session)
    }

    func test_the_first_me_of_a_device_signed_in_as_the_expired_customer_runs_sign_in_expiry() async throws {
        try await launchSignedInAsTheExpiredCustomer()
        XCTAssertEqual(session.state, .signedIn(displayName: SeedAnchors.Customers.Expired.firstName))

        do {
            _ = try await sut.me()
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_SESSION_EXPIRED")
        }

        XCTAssertEqual(session.state, .signedOut)
        XCTAssertNil(customerSessionStore.session)
        XCTAssertEqual(signInExpiryCount, 1)
    }

    func test_calls_after_sign_in_expiry_act_for_a_guest() async throws {
        try await launchSignedInAsTheExpiredCustomer()
        _ = try? await sut.me()

        do {
            _ = try await sut.me()
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_UNAUTHENTICATED")
        }

        XCTAssertEqual(signInExpiryCount, 1)
    }

    // MARK: - Journey 6

    func test_a_bag_read_failing_with_500_keeps_the_shopper_signed_in() async throws {
        try await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password
        )
        let cart = try await sut.createCart(lines: [try await twoAddableVariants().0])
        try await switchCartReadFault(on: true)
        addTeardownBlock { try await self.switchCartReadFault(on: false) }

        do {
            _ = try await sut.getCart(cartId: cart.id)
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorStatus, 500)
        }

        XCTAssertEqual(session.state, .signedIn(displayName: SeedAnchors.Customers.Default.firstName))
        XCTAssertEqual(signInExpiryCount, 0)
        let customer = try await sut.me()
        XCTAssertEqual(customer.email, SeedAnchors.Customers.Default.email)
    }

    // MARK: - Helpers

    /// The device as a launch finds it when the BFF ended the sign-in while the app was closed:
    /// the token is stored and unexpired by its date, but the BFF no longer honours it.
    private func launchSignedInAsTheExpiredCustomer() async throws {
        let token = try await sut.customerLoginWithPassword(
            email: SeedAnchors.Customers.Expired.email,
            password: SeedAnchors.Customers.password
        )
        customerSessionStore.save(
            StoredCustomerSession(
                token: token.token,
                expiresAt: token.expiresAt,
                displayName: SeedAnchors.Customers.Expired.firstName
            )
        )
        launchSession()
    }

    private func switchCartReadFault(on isOn: Bool) async throws {
        var request = graphQLRequest(timeout: 15)
        request.url = baseURL.appending(path: Self.cartReadFaultPath)
        request.httpMethod = isOn ? "PUT" : "DELETE"

        let (_, response) = try await URLSession.shared.data(for: request)

        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 204)
    }
}
